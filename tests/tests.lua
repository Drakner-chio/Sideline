local failures, passed = 0, 0

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
    else
        failures = failures + 1
        print("FAIL " .. name .. ": " .. tostring(err))
    end
end

local function eq(a, b, msg)
    if a ~= b then error((msg or "") .. " expected " .. tostring(b) .. ", got " .. tostring(a), 2) end
end

local function has(text, part)
    if not text:find(part, 1, true) then error("missing '" .. part .. "' in:\n" .. text, 2) end
end

-- Fresh addon instance with optional extra globals (fake RXP/Questie).
local function boot(extra)
    local env, writes, store = MakeEnv()
    for k, v in pairs(extra or {}) do rawset(env, k, v) end
    local ns = {}
    LoadAddon(ReadToc(), env, ns)
    -- the event frame is the last frame created by Main.lua
    local eventFrame = STUB.frames[#STUB.frames]
    eventFrame.scripts.OnEvent(eventFrame, "ADDON_LOADED", "Sideline")
    return ns, env, writes, store, eventFrame
end

local function maxFor(l) return ({ [3] = 1400, [4] = 2100, [5] = 2800, [6] = 3600, [7] = 4500 })[l] end

-- ---------------------------------------------------------------------------
test("only own globals are written (taint)", function()
    local ns, env, writes = boot()
    local allowed = { SidelineDB = true, SidelineCharDB = true, SLASH_SIDELINE1 = true, SLASH_SIDELINE2 = true,
        Sideline_OnCompartmentClick = true, Sideline_OnCompartmentEnter = true, Sideline_OnCompartmentLeave = true,
        SidelineAPI = true }
    for _, name in ipairs(writes) do
        if not allowed[name] then error("wrote global " .. name) end
    end
end)

test("XP targets for all .xp forms", function()
    local ns = boot()
    local XP = ns.XP
    local l, x = XP.TargetFromElement(7, 0, maxFor); eq(l, 7); eq(x, 0)
    l, x = XP.TargetFromElement(4, -610, maxFor); eq(l, 3); eq(x, 790)
    l, x = XP.TargetFromElement(7, 3520, maxFor); eq(l, 7); eq(x, 3520)
    l, x = XP.TargetFromElement(6, 0.5, maxFor); eq(l, 6); eq(x, 1800)
end)

test("missing XP over several levels", function()
    local ns = boot()
    local XP = ns.XP
    eq(XP.Missing(5, 1000, 2800, 5, 2000, maxFor), 1000)
    eq(XP.Missing(5, 1000, 2800, 7, 0, maxFor), 1800 + 3600)
    eq(XP.Missing(5, 1000, 2800, 7, 500, maxFor), 1800 + 3600 + 500)
    eq(XP.Missing(8, 0, 5400, 7, 500, maxFor), 0)
end)

test("learned xpMax wins over the table", function()
    local ns = boot()
    eq(ns.XP.MaxFor(5, { [5] = 3000 }), 3000)
    eq(ns.XP.MaxFor(5, {}), 2800)
end)

test("grind gap; reverse and skip conditions are ignored", function()
    local ns = boot()
    local g = ns.Gap.Detect({ level = 5, xp = 1000, xpMax = 2800, maxFor = maxFor,
        xpElements = { { level = 6, xp = 0, reverse = true }, { level = 6, xp = 0, skipstep = 1 } } })
    eq(g, nil)
    g = ns.Gap.Detect({ level = 5, xp = 1000, xpMax = 2800, maxFor = maxFor,
        xpElements = { { level = 6, xp = 0 } } })
    eq(g.kind, "grind"); eq(g.missing, 1800); eq(g.targetLevel, 6)
end)

test("underlevel gap for orange/red quests", function()
    local ns = boot()
    local g = ns.Gap.Detect({ level = 5, xp = 1000, xpMax = 2800, maxFor = maxFor,
        upcoming = { { questId = 1, questLevel = 7 }, { questId = 2, questLevel = 9 } } })
    eq(g.kind, "underlevel"); eq(g.questId, 2); eq(g.targetLevel, 7); eq(g.missing, 1800 + 3600)
end)

local o = { speed = 7, overheadMinutes = 3, unknownTravelSeconds = 240, maxDistance = 700, maxQuests = 3 }
local function cand(id, xp, dist, extra)
    local c = { questId = id, name = "Q" .. id, xp = xp, dist = dist, starter = { map = 1, x = id, y = 0 } }
    for k, v in pairs(extra or {}) do c[k] = v end
    return c
end

test("planner filters and ranks by XP per minute", function()
    local ns = boot()
    local list = ns.Planner.Rank({
        cand(1, 400, 100), cand(2, 400, 600), cand(3, 900, 800), cand(4, 500, 50, { inGuide = true }),
        cand(5, 0, 10), cand(6, 300, nil),
    }, o)
    eq(#list, 3)
    eq(list[1].questId, 1); eq(list[2].questId, 2); eq(list[3].questId, 6)
end)

test("planner stops when missing XP is covered", function()
    local ns = boot()
    local picks, total = ns.Planner.Pick({ cand(1, 500, 50), cand(2, 500, 60), cand(3, 500, 70) }, 900, o)
    eq(#picks, 2); eq(total, 1000)
    picks = ns.Planner.Pick({ cand(1, 500, 50), cand(2, 500, 60), cand(3, 500, 70), cand(4, 500, 80) }, nil, o)
    eq(#picks, 3)
end)

test("visiting order is nearest first", function()
    local ns = boot()
    local a = cand(1, 1, 1); a.starter = { map = 1, x = 50, y = 50 }
    local b = cand(2, 1, 1); b.starter = { map = 1, x = 10, y = 10 }
    local c = cand(3, 1, 1); c.starter = { map = 1, x = 12, y = 10 }
    local out = ns.Planner.Order({ a, b, c }, { map = 1, x = 0, y = 0 })
    eq(out[1].questId, 2); eq(out[2].questId, 3); eq(out[3].questId, 1)
end)

test("guide text", function()
    local ns = boot()
    local picks = {
        { questId = 11, name = "Wolf >> [[Pelze]]", starter = { map = 1412, x = 46.05, y = 75.3 },
          finisher = { map = 1412, x = 47, y = 76 } },
        { questId = 12, name = "Brief", starter = { map = 1412, x = 40, y = 70 } },
    }
    local text = ns.GuideBuilder.Build(picks, { group = "RestedXP Forever Guide (H)", name = "6-12 Mulgore" }, "Sideline F-abc123", ns.L,
        { display = "Sideline: Nebenquests (2)" })
    has(text, "#name Sideline F-abc123\n")
    has(text, "#displayname Sideline: Nebenquests (2)\n")
    has(text, "#group Sideline\n")
    has(text, "#next RestedXP Forever Guide (H)\\6-12 Mulgore\n")
    has(text, ".goto 1412,46.05,75.30\n    .accept 11 >>Akzeptiert die Quest Wolf > [Pelze]")
    has(text, ">>Erledigt Wolf > [Pelze]\n    .isQuestNotComplete 11")
    has(text, ".goto 1412,47.00,76.00\n    .turnin 11")
    has(text, ".turnin 12 >>Gebt die Quest Brief ab")
end)

test("secret values never pass", function()
    local SECRET = {}
    local ns = boot({ issecretvalue = function(v) return v == SECRET end })
    eq(ns.Num(SECRET), nil)
    eq(ns.Num(5), 5)
    eq(ns.IsTrue(SECRET), false)
    eq(ns.IsTrue(1), false)
    eq(ns.IsTrue(true), true)
end)

test("english fallback for unknown locales", function()
    STUB.locale = "frFR"
    local ns = boot()
    STUB.locale = "deDE"
    eq(ns.L.START, "Start mini guide")
    eq(ns.L.NOT_A_KEY, "NOT_A_KEY")
end)

-- ---------------------------------------------------------------------------
test("availability rules", function()
    local ns = boot()
    local A = ns.Availability
    local done = { [1] = true }
    local active = { [2] = true }
    local p = { level = 10, raceMask = 2, classMask = 1, maxLevelAbove = 2,
        done = function(id) return done[id] == true end, active = function(id) return active[id] == true end }
    local function q(extra)
        local t = { questLevel = 10, requiredLevel = 8, requiredRaces = 0, requiredClasses = 0, specialFlags = 0 }
        for k, v in pairs(extra or {}) do t[k] = v end
        return t
    end
    eq(A.Check(50, q(), p), true)
    eq(select(2, A.Check(1, q(), p)), "done")
    eq(select(2, A.Check(2, q(), p)), "active")
    eq(select(2, A.Check(50, q({ requiredLevel = 11 }), p)), "minlevel")
    eq(select(2, A.Check(50, q({ questLevel = 13 }), p)), "toohigh")
    eq(select(2, A.Check(50, q({ questLevel = 0 }), p)), "nolevel")
    eq(select(2, A.Check(50, q({ requiredRaces = 1 + 4 }), p)), "race")
    eq(A.Check(50, q({ requiredRaces = 2 + 8 }), p), true)
    eq(select(2, A.Check(50, q({ requiredClasses = 2 }), p)), "class")
    eq(select(2, A.Check(50, q({ specialFlags = 1 }), p)), "special")
    eq(select(2, A.Check(50, q({ requiredSkill = { 186, 50 } }), p)), "requirement")
    eq(select(2, A.Check(50, q({ preQuestSingle = { 7, 8 } }), p)), "prequest")
    eq(A.Check(50, q({ preQuestSingle = { 7, 1 } }), p), true)
    eq(select(2, A.Check(50, q({ preQuestGroup = { 1, 7 } }), p)), "prequest")
    eq(select(2, A.Check(50, q({ exclusiveTo = { 2 } }), p)), "exclusive")
    eq(select(2, A.Check(50, q({ nextQuestInChain = 1 }), p)), "later")
    eq(select(2, A.Check(50, q({ parentQuest = 9 }), p)), "child")
    eq(select(2, A.Check(50, q({ breadcrumbForQuestId = 9 }), p)), "breadcrumb")
    eq(select(2, A.Check(50, q({ availableStartingWith = 9 }), p)), "notyet")
    -- masks above 32 bits (Skyborne)
    eq(A.HasBit(8589934592 + 2, 8589934592), true)
    eq(A.HasBit(4294967296, 8589934592), false)
end)

test("quest XP reduction (Forever: 100/80/60/50 % from 6 levels below)", function()
    local ns = boot()
    local R = ns.XP.QuestReward
    eq(R(1000, 10, 10, 60), 1000)
    eq(R(1000, 10, 15, 60), 1000)   -- full XP up to 5 levels below
    eq(R(1000, 10, 16, 60), 800)
    eq(R(1000, 10, 17, 60), 600)
    eq(R(1000, 10, 18, 60), 500)
    eq(R(1000, 10, 30, 60), 500)
    eq(R(1000, 12, 10, 60), 1000)
    eq(R(335, 5, 5, 60), 340)
    eq(R(1000, 10, 60, 60), 0)
end)

-- ---------------------------------------------------------------------------
-- Integration with fake RestedXP and LibQuestieDB
local function fakeWorld(cfg)
    cfg = cfg or {}
    local registered, loaded
    local extraDungeons = {}
    local guide = {
        group = "RestedXP Forever Guide (H)", name = "6-12 Mulgore",
        steps = {
            { elements = { { tag = "accept", questId = 100 } } },
            { elements = { { tag = "xp", level = 6, xp = 0 } } },
            { elements = { { tag = "accept", questId = 101 } } },
        },
    }
    local RXP = {
        currentGuide = guide,
        GetGuideProgress = function() return 2 end,
        GetGuideTable = function(group, name)
            if group == "Sideline Guides" then
                if extraDungeons[name] then return { group = group, name = name } end
                return nil
            end
            if registered then return { group = group, name = name } end
        end,
        LoadGuide = function(self, g) loaded = g end,
    }
    local function q(level, npc, extra)
        local t = { questLevel = level, requiredLevel = 1, requiredRaces = 0, requiredClasses = 0, specialFlags = 0,
            startedBy = { { npc } }, finishedBy = { { npc } }, name = "Q" .. npc }
        for k, v in pairs(extra or {}) do t[k] = v end
        return t
    end
    local quests = {
        [100] = q(5, 1),                          -- in the guide
        [101] = q(6, 1),
        [200] = q(5, 2, { name = "Near" }),
        [201] = q(6, 3, { name = "Far" }),
        [202] = q(5, 2, { specialFlags = 1 }),    -- repeatable
        [203] = q(5, 4, { name = "Too far" }),
        [204] = q(5, 2, { requiredRaces = 1 }),   -- other race
        [205] = q(5, 5, { startedBy = { nil, nil, { 999 } } }), -- item start
    }
    for id, extra in pairs(cfg.quests or {}) do quests[id] = q(extra.level or 5, extra.npc or 2, extra) end
    if cfg.steps then guide.steps = cfg.steps end
    local done, active = cfg.done or {}, cfg.active or {}
    local npcs = {
        [1] = { [215] = { { 50, 50 } } },
        [2] = { [215] = { { 51, 50 } } },
        [3] = { [215] = { { 90, 90 } } },
        [4] = { [215] = { { 0, 0 } }, [9999] = { { 50, 50 } } },  -- 9999: unknown area
    }
    local fields = {}
    local Quest = {
        GetAllIds = function() local ids = {} for id in pairs(quests) do ids[#ids + 1] = id end table.sort(ids) return ids end,
        GetAll = function(id, keys)
            local out = { n = #keys }
            for i, k in ipairs(keys) do out[i] = quests[id][k] end
            return out
        end,
    }
    for _, key in ipairs({ "startedBy", "finishedBy", "name", "questLevel" }) do
        Quest[key] = function(id) return quests[id] and quests[id][key] end
    end
    Quest.Exists = function(id) return quests[id] ~= nil end
    local items = cfg.items or {}
    local lib = {
        Quest = Quest,
        Npc = { spawns = function(id) return npcs[id] end, name = function(id) return "Npc" .. id end },
        Object = { spawns = function() return nil end },
        Item = {
            name = function(id) return "Item" .. id end,
            npcDrops = function(id) return items[id] and items[id].drops end,
            objectDrops = function() return nil end,
            relatedQuests = function(id) return items[id] and items[id].related end,
            startQuest = function(id) return items[id] and items[id].start or 0 end,
            class = function(id) return items[id] and items[id].class or 0 end,
        },
        RequireContract = function(v) return v <= 5, "too old" end,
        Enum = { raceMaskById = { [2] = 2 }, classKeys = { WARRIOR = 1 } },
        Support = { Get = function(name)
            if name == "ZoneDB" then
                return { private = { areaIdToUiMapId = "return {[215] = 1412}", areaIdToUiMapIdOverride = "return {}",
                    uiMapIdToAreaId = "return {[1412] = 215}" } }
            elseif name == "QuestXP" then
                return { db = { [100] = { 5, 300 }, [200] = { 5, 450 }, [201] = { 6, 2000 }, [202] = { 5, 300 },
                    [203] = { 5, 900 }, [204] = { 5, 900 }, [205] = { 5, 900 } } }
            end
        end },
    }
    local vec = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
    local extra = {
        RXP = RXP,
        RXPGuides = { RegisterGuide = function(text)
            -- Sideline's dungeon guides (registered at load) apart from the mini guides
            local dn = text:match("#group Sideline Guides") and text:match("#name ([^\n]+)")
            if dn then extraDungeons[dn] = text else registered = text end
        end },
        LibQuestieDB = lib,
        UnitRace = function() return "Orc", "Orc", 2 end,
        UnitClass = function() return "Krieger", "WARRIOR", 1 end,
        GetMaxPlayerLevel = function() return 60 end,
        CreateVector2D = vec,
        -- 1 % of map 1412 = 10 yards
        C_Map = {
            GetBestMapForUnit = function() return 1412 end,
            GetPlayerMapPosition = function() return vec(0.5, 0.5) end,
            GetWorldPosFromMapPos = function(map, pos) return 1, vec((pos.x - 0.5) * 1000, (pos.y - 0.5) * 1000) end,
        },
        C_QuestLog = {
            IsQuestFlaggedCompleted = function(id) return done[id] == true end,
            GetLogIndexForQuestID = function(id) return active[id] and 1 or nil end,
            GetTitleForQuestID = function() return nil end,
            GetNumQuestLogEntries = function() local n = 0 for _ in pairs(active) do n = n + 1 end return n end,
            GetInfo = function(i)
                local ids = {} for id in pairs(active) do ids[#ids + 1] = id end table.sort(ids)
                return ids[i] and { questID = ids[i], isHeader = false }
            end,
        },
        C_Container = {
            GetContainerNumSlots = function(bag) return bag == 0 and #(cfg.bag or {}) or 0 end,
            GetContainerItemInfo = function(bag, slot) local it = (cfg.bag or {})[slot]; return it and { itemID = it[1], stackCount = it[2] } end,
        },
        C_Item = { GetItemNameByID = function(id) return "Item" .. id end },
    }
    for k, v in pairs(cfg.globals or {}) do extra[k] = v end
    return extra, function() return registered, loaded end, { quests = quests, done = done, active = active, guide = guide, dungeons = extraDungeons }
end

test("integration: grind gap -> picks -> mini guide", function()
    local extra, result = fakeWorld()
    STUB.level, STUB.xp, STUB.xpMax = 5, 1000, 2800
    local ns = boot(extra)
    ns.Refresh(true)
    local s = ns.state
    eq(s.gap.kind, "grind")
    eq(s.gap.missing, 1800)
    -- 100 in guide, 202 repeatable, 203 has no usable spawn near, 204 other race,
    -- 205 starts from an item. 201 (2000 XP, 566 yd) beats 200 on XP per minute.
    eq(#s.picks, 1)
    eq(s.picks[1].questId, 201)
    eq(s.picks[1].name, "Far")
    eq(math.floor(s.picks[1].dist), 565)
    ns.StartPlan()
    local text, loaded = result()
    has(text, ".accept 201")
    has(text, ".turnin 201")
    has(text, ".goto 1412,90.00,90.00")
    has(text, "#next RestedXP Forever Guide (H)\\6-12 Mulgore")
    eq(loaded.group, "Sideline")
    has(loaded.name, "Sideline F-")
    has(text, "#name " .. loaded.name .. "\n")
end)

test("without a gap the best nearby quests are listed", function()
    local extra = fakeWorld()
    STUB.level, STUB.xp = 6, 100
    local ns = boot(extra)
    ns.Refresh(true)
    STUB.level, STUB.xp = 5, 1000
    eq(ns.state.gap, nil)
    eq(#ns.state.picks, 2)
end)

test("no actions in combat", function()
    local extra, result = fakeWorld()
    local ns = boot(extra)
    ns.Refresh(true)
    STUB.combat = true
    ns.StartPlan()
    STUB.combat = false
    local text = result()
    eq(text, nil)
end)

test("missing RestedXP / QuestieDB / old QuestieDB are reported, not errors", function()
    local ns = boot()
    ns.Refresh(true)
    eq(ns.state.message, ns.L.NO_RXP)
    local extra = fakeWorld()
    extra.LibQuestieDB = nil
    ns = boot(extra)
    ns.Refresh(true)
    eq(ns.state.message, ns.L.NO_QUESTIEDB)
    extra = fakeWorld()
    extra.LibQuestieDB.RequireContract = function() return false, "too old" end
    ns = boot(extra)
    ns.Refresh(true)
    eq(ns.state.message, ns.L.OLD_QUESTIEDB)
end)


-- ---------------------------------------------------------------------------
-- Chains, guide check, catch-up, bags, search, diagram, group
local function chainData(pre, ok)
    return {
        pre = function(id) local p = pre[id] or {} return p.single, p.group end,
        succ = function(id)
            local out = {}
            for q, p in pairs(pre) do
                for _, x in ipairs(p.single or {}) do if x == id then out[#out + 1] = q end end
                for _, x in ipairs(p.group or {}) do if x == id then out[#out + 1] = q end end
            end
            table.sort(out)
            return out
        end,
        ok = function(id) return ok[id] == true end,
        done = function(id) return ok[id] == true end,
        active = function() return false end,
    }
end

test("missing prerequisites in a working order", function()
    local ns = boot()
    -- 4 needs 3 and 2 (group); 3 needs 1; 2 needs one of 5 (deep) or 6 (done)
    local pre = { [4] = { group = { 3, 2 } }, [3] = { single = { 1 } }, [2] = { single = { 5, 7 } },
                  [5] = { single = { 8 } }, [7] = {} }
    local m, sound = ns.Chains.Missing(4, chainData(pre, {}))
    eq(sound, true)
    eq(table.concat(m, ","), "1,3,7,2")   -- 7 is cheaper than 5 (needs 8)
    m = ns.Chains.Missing(4, chainData(pre, { [1] = true, [5] = true }))
    eq(table.concat(m, ","), "3,2")
    eq(#ns.Chains.Missing(1, chainData(pre, {})), 0)
    -- a loop does not hang
    local _, ok = ns.Chains.Missing(10, chainData({ [10] = { single = { 11 } }, [11] = { single = { 10 } } }, {}))
    eq(ok, false)
end)

test("chain component, position and state", function()
    local ns = boot()
    local pre = { [2] = { single = { 1 } }, [3] = { single = { 2 } }, [4] = { single = { 2 } } }
    local data = chainData(pre, { [1] = true })
    local depth = ns.Chains.Component(3, data)
    eq(depth[1], 1); eq(depth[2], 2); eq(depth[3], 3); eq(depth[4], 3)
    local step, len = ns.Chains.Position(2, data)
    eq(step, 2); eq(len, 3)
    eq(ns.Chains.State(1, data, data.done, data.active), "done")
    eq(ns.Chains.State(2, data, data.done, data.active), "open")
    eq(ns.Chains.State(3, data, data.done, data.active), "locked")
end)

test("guide check: blocked ahead, skipped behind", function()
    local ns = boot()
    local pre = { [20] = { single = { 10 } }, [21] = { single = { 11 } }, [22] = { single = { 12 } } }
    local data = chainData(pre, {})
    data.done = function() return false end
    local steps = {
        { accepts = { 12 } },                       -- 1: passed, 12 never picked up
        { accepts = { 30 } },                       -- 2: passed, 30 not used later -> ignored
        { accepts = { 11 } },                       -- 3: active step
        { turnins = { 11 }, accepts = { 21 } },     -- 21 fine: 11 turned in before
        { accepts = { 20 } },                       -- 20 blocked: 10 missing
        { turnins = { 12 } },                       -- 12 still needed
    }
    local r = ns.GuideCheck.Run(steps, 3, data)
    eq(#r.blocked, 1); eq(r.blocked[1].questId, 20); eq(r.blocked[1].step, 5); eq(r.blocked[1].missing[1], 10)
    eq(#r.skipped, 1); eq(r.skipped[1].questId, 12)
    eq(table.concat(ns.GuideCheck.CatchUpList(r), ","), "10,12")
end)

test("bag check", function()
    local ns = boot()
    local items = { [1] = { related = { 50 } }, [2] = { related = { 51 } }, [3] = { related = { 52 } },
                    [4] = { start = 53 }, [5] = { related = { 54 } }, [6] = { related = { 55 } } }
    local list = ns.Bags.Classify({
        { itemId = 1, count = 1 }, { itemId = 2, count = 3 }, { itemId = 3, count = 1 }, { itemId = 4, count = 1 },
        { itemId = 5, count = 1 }, { itemId = 6, count = 1 }, { itemId = 99, count = 1 },
    }, {
        item = function(id) return items[id] end,
        done = function(q) return q == 51 end,
        active = function(q) return q == 50 end,
        upcoming = { [52] = "12-17 Barrens" },
        guideItems = {},
        groupWants = function(q) if q == 55 then return { "Bob" } end end,
    })
    local by = {}
    for _, b in ipairs(list) do by[b.itemId] = b end
    eq(by[99], nil, "no quest item")
    eq(by[1].status, "keep"); eq(by[1].reasons[1].kind, "active")
    eq(by[2].status, "safe"); eq(by[2].reasons[1].kind, "done")
    eq(by[3].status, "keep"); eq(by[3].reasons[1].where, "12-17 Barrens")
    eq(by[4].status, "starts")
    eq(by[5].status, "optional"); eq(by[5].reasons[1].kind, "open"); eq(by[5].reasons[1].quest, 54)
    eq(by[6].status, "keep"); eq(by[6].reasons[1].kind, "group")
    eq(list[1].status, "keep", "keep first")
end)

test("catch-up guide text goes quest by quest", function()
    local ns = boot()
    local text = ns.GuideBuilder.Build({
        { questId = 10, name = "Erste", starter = { map = 1412, x = 10, y = 10 } },
        { questId = 11, name = "Zweite" },
    }, { group = "G", name = "N" }, "Sideline C-000001", ns.L, { sequential = true })
    local a10, c10, t10 = text:find(".accept 10", 1, true), text:find(".isQuestNotComplete 10", 1, true), text:find(".turnin 10", 1, true)
    local a11 = text:find(".accept 11", 1, true)
    if not (a10 < c10 and c10 < t10 and t10 < a11) then error("order:\n" .. text) end
    has(text, "Akzeptiert die Quest Zweite (startet über einen Gegenstand")
end)

test("eligible ignores prerequisites but not race/class", function()
    local ns = boot()
    local p = { raceMask = 2, classMask = 1 }
    eq(ns.Availability.Eligible({ questLevel = 5, preQuestSingle = { 9 } }, p), true)
    eq(select(2, ns.Availability.Eligible({ questLevel = 5, requiredRaces = 4 }, p)), "race")
    eq(select(2, ns.Availability.Eligible({ questLevel = 5, specialFlags = 1 }, p)), "special")
end)

local function chainWorld(cfg)
    cfg = cfg or {}
    cfg.quests = cfg.quests or {
        [300] = { name = "Kette 1", npc = 2, level = 4, zoneOrSort = 215 },
        [301] = { name = "Kette 2", npc = 2, level = 5, preQuestSingle = { 300 }, zoneOrSort = 215 },
        [302] = { name = "Kette 3", npc = 3, level = 6, preQuestSingle = { 301 }, zoneOrSort = 215 },
    }
    cfg.steps = cfg.steps or {
        { elements = { { tag = "accept", questId = 100 } } },
        { elements = { { tag = "xp", level = 6, xp = 0 } } },
        { elements = { { tag = "accept", questId = 302 } } },
        { elements = { { tag = "turnin", questId = 302 } } },
    }
    return fakeWorld(cfg)
end

test("integration: guide check and catch-up guide", function()
    local extra, result = chainWorld()
    STUB.level, STUB.xp = 6, 100
    local ns = boot(extra)
    ns.Refresh(true)
    STUB.level, STUB.xp = 5, 1000
    local c = ns.check
    eq(c.label, "6-12 Mulgore")
    eq(#c.result.blocked, 1)
    eq(c.result.blocked[1].questId, 302)
    eq(table.concat(c.list, ","), "300,301")
    has(STUB.lastPrint or "", "Guide-Check")
    ns.StartCatchUp()
    local text = result()
    has(text, ".accept 300")
    if text:find(".accept 301", 1, true) < text:find(".turnin 300", 1, true) then error("301 before 300 is done:\n" .. text) end
    has(text, "#next RestedXP Forever Guide (H)\\6-12 Mulgore")
end)

test("every tab renders", function()
    local extra = chainWorld({ bag = { { 700, 2 } }, items = { [700] = { related = { 301 } } }, active = { [301] = true } })
    local ns = boot(extra)
    ns.Refresh(true)
    for _, tab in ipairs(ns.UI.TABS) do
        ns.UI.Show(tab)
        local m = ns.UI.lastModel
        if type(m) ~= "table" or not m.rows then error("no model for " .. tab) end
    end
    ns.UI.Show("bags")
    eq(#ns.UI.lastModel.rows, 1)
    has(ns.UI.lastModel.rows[1].text, "Behalten")
    ns.UI.Show("chains")
    eq(#ns.UI.lastModel.rows >= 1, true, "a chain in Mulgore")
    ns.UI.SetSearch("kette")
    eq(#ns.UI.lastModel.rows, 3)
    ns.UI.SetSearch("301")
    eq(#ns.UI.lastModel.rows, 1)
    has(ns.UI.lastModel.rows[1].info, "Schritt 2 von 3")
end)

test("diagram layout and pin", function()
    local pinned
    local extra = chainWorld({ done = { [300] = true }, globals = {
        UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { map = map, x = x, y = y } end },
        TomTom = { AddWaypoint = function(self, map, x, y, o) pinned = { map, x, y, o.title } end },
    } })
    local ns = boot(extra)
    ns.Refresh()
    ns.Diagram.Open(302)
    local lay = ns.Diagram.layout
    eq(#lay.nodes, 3); eq(lay.cols, 3); eq(#lay.edges, 2)
    local states = {}
    for _, n in ipairs(lay.nodes) do states[n.id] = n.state end
    eq(states[300], "done"); eq(states[301], "open"); eq(states[302], "locked")
    -- quest giver in the box, requirements in the tooltip
    local box
    for i, n in ipairs(lay.nodes) do if n.id == 302 then box = ns.Diagram.frame.nodes[i] end end
    has(box.sub:GetText(), "Npc3")
    local tip = table.concat(box.tip, "\n")
    has(tip, "Questgeber: Npc3")
    has(tip, "Anforderungen:")
    has(tip, "vorher: Kette 2|r")
    has(tip, "|cffff6b6b", "the missing earlier quest in red")
    -- too high for me: shown in the box
    local fields = ns.QuestSource.Fields
    ns.QuestSource.Fields = function(id) local q = fields(id) or {}; if id == 301 then q.requiredLevel = 60 end; return q end
    local info = ns.Requirements.Info(301)
    eq(info.hurdle, "ab Stufe 60")
    eq(ns.Requirements.Info(302).hurdle, nil, "a missing earlier quest isn't repeated in the box")
    ns.QuestSource.Fields = fields
    -- the button builds a guide up to the quest (301 and 302 still missing)
    local g = ns.Diagram.frame.guide
    eq(g.questId, 302); eq(g.enabled, true)
    has(g.tip, "2 Quests")
    has(tip, "Umschalt-Klick: Guide bis zu dieser Quest")
    local plan = ns.ItemGuide.PlanQuest(302)
    eq(table.concat(plan.chain, ","), "301,302")
    eq(ns.ItemGuide.PlanQuest(300).done, true)
    eq(ns.ItemGuide.StartQuest(302) ~= false, true)
    has(STUB.lastPrint, "Mini-Guide gestartet")
    eq(ns.Diagram.Pin(301), true)
    eq(pinned[1], 1412); eq(pinned[4], "Kette 2")
end)

-- a fake Syncline: records what Sideline registers and sends
local function fakeSyncline(isLeader, members)
    local s = { sent = {}, changed = 0 }
    s.api = {
        VERSION = 1,
        Register = function(name, def) s.name, s.def = name, def; return true end,
        Send = function(name, payload, slot) s.sent[#s.sent + 1] = { slot = slot, payload = payload }; return true end,
        InGroup = function() return true end,
        IsLeader = function() return isLeader end,
        Members = function() return members end,
        MaxPayload = function() return 220 end,
        Changed = function() s.changed = s.changed + 1 end,
    }
    function s.last(slot)
        for i = #s.sent, 1, -1 do if s.sent[i].slot == slot then return s.sent[i].payload end end
    end
    return s
end

test("group: status out, peers in, card rows", function()
    local sl = fakeSyncline(true, { { name = "Me", me = true, lead = true }, { name = "Bob-Realm" } })
    local extra = fakeWorld({ globals = { SynclineAPI = sl.api } })
    STUB.level, STUB.xp, STUB.xpMax = 5, 1000, 2800
    local ns = boot(extra)
    eq(sl.name, "Sideline")
    ns.Refresh()
    has(sl.last("s"), "s^11^grind^1800^6")
    has(sl.last("n"), "n^11^")
    sl.def.onMessage("Bob-Realm", "s^11^underlevel^2400^11^2^1")
    sl.def.onMessage("Bob-Realm", "n^11^200,201")
    sl.def.onMessage("Bob-Realm", "c^11^300,301")
    sl.def.onMessage("Bob-Realm", "w^11^301")
    sl.def.onMessage("Bob-Realm", "x^11^nonsense")
    eq(ns.Group.Peers().Bob.missing, 2400)
    eq(ns.Group.Missing(), 2400, "largest gap")
    eq(ns.Group.Wants(301)[1], "Bob")
    local rows = sl.def.rows({ isLeader = true, members = { { name = "Me", me = true }, { name = "Bob-Realm" } } })
    local texts = {}
    for _, r in ipairs(rows) do texts[#texts + 1] = r.text end
    local all = table.concat(texts, "\n")
    has(all, "Bob: 2.400 EP Lücke · 3 Quests nachzuholen")
    has(all, "Lücke für alle füllen")
    has(all, "Nachholen für alle")
    eq(#sl.def.dock({}) >= 1, true)
end)

test("group: the leader's mini guide is ready for everyone under the same name", function()
    -- leader
    local sl = fakeSyncline(true, { { name = "Me", me = true, lead = true }, { name = "Bob" } })
    local extra, result = fakeWorld({ globals = { SynclineAPI = sl.api } })
    STUB.level, STUB.xp, STUB.xpMax = 5, 1000, 2800
    local ns = boot(extra)
    ns.Refresh()
    sl.def.onMessage("Bob", "n^11^200")          -- Bob only has 200 nearby
    ns.Group.StartFillers()
    local name = ns.GuideBuilder.NameFor("fill", { 200 })
    local plan = sl.last("p")
    has(plan, "p^11^f^Sideline F-")
    has(plan, "^200^@1412:50.00:50.00", "the plan with the leader's start")
    name = plan:match("^p%^11%^f%^([^%^]+)%^")
    local text, loaded = result()
    has(text, ".accept 200")
    eq(loaded.name, name)
    -- member: same guide, same name, registered but not loaded (Syncline loads it)
    local sl2 = fakeSyncline(false, { { name = "Leader", lead = true }, { name = "Me", me = true } })
    local extra2, result2 = fakeWorld({ globals = { SynclineAPI = sl2.api } })
    local ns2, env2 = boot(extra2)
    ns2.Refresh()
    sl2.def.onMessage("Leader-Realm", "p^11^f^Bad name^200")
    eq(result2(), nil, "only Sideline names")
    sl2.def.onMessage("Leader-Realm", plan)
    local text2, loaded2 = result2()
    has(text2, "#name " .. name .. "\n")
    has(text2, ".accept 200")
    eq(loaded2, nil, "not loaded by Sideline")
    has(STUB.lastPrint, "Syncline lädt ihn")
    -- quests already turned in here: say that RestedXP skips their steps
    local cql = env2.C_QuestLog or {}
    env2.C_QuestLog = cql
    cql.IsQuestFlaggedCompleted = function(id) return id == 200 end
    sl2.def.onMessage("Leader-Realm", plan)
    has(STUB.lastPrint, "1 der 1 Quests darin hast du schon abgegeben")
    -- kept for a reload: a fresh start registers it again
    local extra3, result3 = fakeWorld({ globals = { SidelineCharDB = ns2.char } })
    boot(extra3)
    has(result3(), "#name " .. name .. "\n")
end)

test("group: the plan again for someone who asks, while the guide is loaded", function()
    local sl = fakeSyncline(true, { { name = "Me", me = true, lead = true } })
    local extra, _, world = fakeWorld({ globals = { SynclineAPI = sl.api } })
    STUB.level, STUB.xp, STUB.xpMax = 5, 1000, 2800
    local ns = boot(extra)
    ns.Refresh()
    ns.Group.StartFillers()
    local plan = sl.last("p")
    sl.sent = {}
    -- RestedXP now has the mini guide loaded
    extra.RXP.currentGuide = { group = "Sideline", name = plan:match("%^(Sideline [^%^]+)%^"), steps = {} }
    sl.def.onRequest()
    eq(sl.last("p"), plan)
end)

test("solo mini guide in a group fits into one message", function()
    local sl = fakeSyncline(true, { { name = "Me", me = true, lead = true } })
    sl.api.MaxPayload = function() return 64 end   -- 24 of it for the route start
    local extra = fakeWorld({ globals = { SynclineAPI = sl.api } })
    local ns = boot(extra)
    local picks = {}
    for i = 1, 20 do picks[i] = { questId = 1000 + i, name = "Q" .. i } end
    eq(#ns.Group.Fit(picks), 2)
end)

test("group: no Syncline, no group code runs", function()
    local extra = fakeWorld()
    local ns = boot(extra)
    ns.Refresh(true)
    eq(ns.Group.Api(), nil)
    eq(ns.Group.Active(), false)
end)


-- ---------------------------------------------------------------------------
-- 0.3.1
test("same-named quests are labelled as parts", function()
    local ns = boot()
    local pre = { [11] = { single = { 10 } }, [12] = { single = { 11 } }, [13] = { single = { 12 } } }
    local data = chainData(pre, {})
    local nameOf = function(q) return q == 13 and "Ende" or "Verzauberung" end
    eq(ns.Chains.Part(10, data, nameOf), 1)
    eq(select(1, ns.Chains.Part(12, data, nameOf)), 3)
    eq(select(2, ns.Chains.Part(12, data, nameOf)), 3)
    eq(ns.Chains.Part(13, data, nameOf), nil)
end)

test("labels in the guide check and the catch-up guide", function()
    local extra, result = chainWorld({ quests = {
        [300] = { name = "Verzauberung", npc = 2, level = 30, zoneOrSort = 215 },
        [301] = { name = "Verzauberung", npc = 2, level = 32, preQuestSingle = { 300 }, zoneOrSort = 215 },
        [302] = { name = "Verzauberung", npc = 3, level = 34, preQuestSingle = { 301 }, zoneOrSort = 215 },
    } })
    STUB.level, STUB.xp = 6, 100
    local ns = boot(extra)
    ns.Refresh(true)
    STUB.level, STUB.xp = 5, 1000
    ns.UI.Show("check")
    local m = ns.UI.lastModel
    has(m.rows[1].text, "Verzauberung (Teil 3)")
    has(m.rows[1].info, "Verzauberung (Teil 1), Verzauberung (Teil 2)")
    has(m.summary, "2 Quests (Stufe 30–32")
    ns.StartCatchUp()
    has(result(), "Akzeptiert die Quest Verzauberung (Teil 1)")
end)

test("long chains wrap into bands", function()
    local ns = boot()
    local pre = {}
    for i = 2, 11 do pre[i] = { single = { i - 1 } } end
    local data = chainData(pre, {})
    local lay = ns.Diagram.Layout(1, data, 5)
    eq(lay.cols, 11); eq(lay.bands, 3); eq(lay.gridCols, 5); eq(lay.gridRows, 3)
    local at = {}
    for _, n in ipairs(lay.nodes) do at[n.id] = n end
    eq(at[5].gx, 5); eq(at[5].gy, 1)
    eq(at[6].gx, 1); eq(at[6].gy, 2); eq(at[6].band, 1)
    eq(at[11].gx, 1); eq(at[11].gy, 3)
    local wraps = 0
    for _, e in ipairs(lay.edges) do if e.wraps then wraps = wraps + 1 end end
    eq(wraps, 2)
end)

test("bags: item that only the quest names as starter; counts in the header", function()
    local extra = fakeWorld({
        quests = { [400] = { name = "Gordunni-Rolle", level = 44, startedBy = { nil, nil, { 800 } } } },
        bag = { { 800, 1 }, { 801, 1 } },
        items = { [801] = { related = { 101 } } },
        done = { [101] = true },
    })
    local ns = boot(extra)
    ns.Refresh()
    ns.UI.Show("bags")
    local m = ns.UI.lastModel
    eq(#m.rows, 2)
    has(m.rows[1].text, "Startet Quest")
    has(m.rows[1].info, "startet Gordunni-Rolle")
    has(m.rows[2].text, "Kann weg")
    eq(m.message, "2 Questgegenstände: 1 startet eine Quest, 1 kann weg")
end)

test("singular texts", function()
    local extra = chainWorld()
    local ns = boot(extra)
    ns.Refresh()
    ns.UI.SetSearch("Kette 1")
    eq(ns.UI.lastModel.message, "1 Quest gefunden:")
end)

-- ---------------------------------------------------------------------------
-- look, minimap button, settings
test("look: EllesmereUI, ElvUI, RestedXP theme, own", function()
    local ns = boot({ EllesmereUI = { ELLESMERE_GREEN = { r = 0.1, g = 0.8, b = 0.6 } },
                      EUIRestedxPCache = { rxpFlCardA = 90 } })
    eq(ns.Theme.Style().kind, "eui")
    ns.Theme.Apply()
    eq(ns.Theme.C.accent[1], 0.1)
    eq(ns.Theme.C.win[4], 0.9)
    ns.db.look = "own"
    eq(ns.Theme.Style().kind, "own")
    local elv = { { media = { rgbvaluecolor = { r = 1, g = 0.5, b = 0 }, bordercolor = { 0, 0, 0 } } } }
    ns = boot({ ElvUI = elv })
    eq(ns.Theme.Style().kind, "elvui")
    ns = boot({ RXP = { activeTheme = { background = { 0.1, 0.1, 0.1 }, mapPins = { 0.9, 0.2, 0.2 } } } })
    eq(ns.Theme.Style().kind, "rxp")
    eq(ns.Theme.Style().accent[1], 0.9)
    ns = boot()
    eq(ns.Theme.Style().kind, "own")
end)

test("window in the look: tabs as buttons, open tab marked", function()
    local extra = chainWorld()
    local ns = boot(extra)
    ns.Refresh()
    ns.UI.Show("check")
    for _, b in ipairs(ns.UI.frame.tabs) do
        eq(b.primary, b.key == "check", "tab " .. b.key)
    end
    ns.UI.Show("search")
    eq(ns.UI.frame.box.shown, true)
end)

test("minimap button, clicks, compartment, settings page", function()
    local registered
    local extra = chainWorld({ globals = {
        Minimap = { GetWidth = function() return 140 end },
        Settings = {
            RegisterCanvasLayoutCategory = function(panel, name) return { ID = 7, panel = panel, name = name } end,
            RegisterAddOnCategory = function(cat) registered = cat end,
            OpenToCategory = function(id) registered.opened = id end,
        },
    } })
    local ns, env = boot(extra)
    local b = ns.Options.MinimapButton()
    eq(b ~= nil, true, "button built")
    eq(b.globalName, "SidelineMinimapButton", "named, so collectors find it")
    eq(b.shown, true)
    env.SlashCmdList.SIDELINE("minimap")
    eq(b.shown, false); eq(ns.db.minimapButton, false)
    env.SlashCmdList.SIDELINE("minimap")
    eq(b.shown, true)
    ns.HandleClick("RightButton")
    eq(ns.UI.tab, "check")
    env.Sideline_OnCompartmentClick(nil, "LeftButton")
    eq(ns.UI.IsShown(), false, "left click toggles")
    eq(registered.name, "Sideline")
    registered.panel.scripts.OnShow(registered.panel)
    eq(#ns.Options.switches, 8)
    ns.Options.switches[8].scripts.OnClick()
    eq(ns.db.look, "own")
    env.SlashCmdList.SIDELINE("optionen")
    eq(registered.opened, 7)
end)

test("empty tab: message and hint in the middle", function()
    local ns = boot()
    ns.Refresh(true)
    local f = ns.UI.frame
    eq(f.empty.shown, true)
    eq(f.empty.title.text, ns.L.NO_RXP)
    eq(f.empty.hint.text, ns.L.HINT_NO_RXP)
    eq(f.status.shown, false)
end)

test("light accent: dark text without outline on the open tab", function()
    local fontsSet = {}
    local ns = boot({ EllesmereUI = { ELLESMERE_GREEN = { r = 1, g = 0.82, b = 0.65 } } })
    ns.Refresh(true)
    local tab = ns.UI.frame.tabs[1]
    eq(tab.primary, true)
    local flags = tab.label.lastFlags
    eq(flags, "", "no outline")
    eq(ns.UI.frame.tabs[2].label.lastFlags, "OUTLINE", "others keep EUI's outline")
end)

test("bags: items known only from the quests' objectives", function()
    local extra = fakeWorld({
        quests = {
            [500] = { name = "Gnollmähnen", level = 44, objectives = { nil, nil, { { 900, nil, 10 } } } },
            [501] = { name = "Flügel", level = 44, objectives = { nil, nil, { { 901, nil, 2 } } } },
            [502] = { name = "Kopf", level = 44, sourceItemId = 902 },
        },
        steps = {
            { elements = { { tag = "accept", questId = 100 } } },
            { elements = { { tag = "accept", questId = 501 } } },
        },
        bag = { { 900, 10 }, { 901, 2 }, { 902, 1 } },
        items = { [900] = { class = 12 }, [901] = { class = 12 }, [902] = { class = 12 } },
        active = { [500] = true },
        done = { [502] = true },
    })
    local ns = boot(extra)
    ns.Refresh()
    ns.UI.Show("bags")
    local m = ns.UI.lastModel
    local by = {}
    for _, r in ipairs(m.rows) do by[r.text:match("Item(%d+)")] = r end
    has(by["900"].text, "Behalten"); has(by["900"].info, "Gnollmähnen (im Questlog)")
    has(by["901"].text, "Behalten"); has(by["901"].info, "Flügel (Guide")
    has(by["902"].text, "Kann weg")
end)

test("guide check: a quest the guide needs but accepts in an earlier guide", function()
    local ns = boot()
    local data = chainData({}, {})
    data.done = function() return false end
    data.active = function(id) return id == 41 end
    local steps = {
        { accepts = { 40 } },
        { completes = { 3520 } },            -- active step: needs 3520, accepted nowhere in this guide
        { completes = { 41 }, turnins = { 40 } },
        { accepts = { 42 } }, { turnins = { 42 } },
    }
    local r = ns.GuideCheck.Run(steps, 2, data)
    eq(#r.skipped, 2)
    eq(r.skipped[1].questId, 3520); eq(r.skipped[1].step, nil); eq(r.skipped[1].useStep, 2)
    eq(r.skipped[2].questId, 40); eq(r.skipped[2].step, 1)
    eq(table.concat(ns.GuideCheck.CatchUpList(r), ","), "3520,40")
end)

test("guide check view: not in the log", function()
    local extra = chainWorld({ steps = {
        { elements = { { tag = "accept", questId = 100 } } },
        { elements = { { tag = "xp", level = 6, xp = 0 } } },
        { elements = { { tag = "complete", questId = 300 } } },
    } })
    local ns = boot(extra)
    ns.Refresh()
    ns.UI.Show("check")
    local m = ns.UI.lastModel
    has(m.message, "1 fehlen im Questlog")
    has(m.rows[1].text, "Kette 1")
    has(m.rows[1].text, "Schritt 3")
    has(m.rows[1].info, "nicht im Questlog")
end)

-- ---------------------------------------------------------------------------
-- travel
local function P(instance, wx, wy, map, x, y) return { instance = instance, wx = wx, wy = wy, map = map or 1, x = x or 0, y = y or 0 } end

local function travelCtx()
    return {
        speed = 10,
        fps = {
            { id = 1, name = "Crossroads, The Barrens", known = true, instance = 1, wx = 100, wy = 0, map = 1413, x = 50, y = 30 },
            { id = 2, name = "Freewind Post, Thousand Needles", known = true, instance = 1, wx = 4000, wy = 0, map = 1441, x = 45, y = 50 },
            { id = 3, name = "Camp Taurajo, The Barrens", known = false, instance = 1, wx = 2000, wy = 0, map = 1413, x = 44, y = 59 },
            { id = 4, name = "Grom'gol, Stranglethorn", known = true, instance = 0, wx = 0, wy = 4000, map = 1434, x = 32, y = 29 },
        },
        flightTime = function(a, b) if (a == 1 and b == 2) or (a == 2 and b == 1) then return 120 end end,
        transports = {
            [3] = { kind = "zeppelin", from = P(1, 0, 50, 1411, 50, 13), to = P(0, 0, 3950, 1434, 31, 30), toZone = 1434, toZoneName = "Schlingendorntal" },
        },
    }
end

test("travel: walk when close, fly when it saves time, skip unknown flight masters", function()
    local ns = boot()
    local ctx = travelCtx()
    local legs, t = ns.Travel.Leg(P(1, 0, 0), P(1, 600, 0), ctx)
    eq(#legs, 0); eq(t, 60)
    legs, t = ns.Travel.Leg(P(1, 0, 0), P(1, 4100, 0), ctx)
    eq(#legs, 1); eq(legs[1].kind, "fly"); eq(legs[1].from.id, 1); eq(legs[1].to.id, 2)
    eq(t, 10 + 120 + 25 + 10)
    -- the only flight master near the goal is unknown: walk
    legs = ns.Travel.Leg(P(1, 0, 0), P(1, 2050, 0), ctx)
    eq(#legs, 0)
end)

test("travel: another continent by zeppelin", function()
    local ns = boot()
    local ctx = travelCtx()
    local legs = ns.Travel.Plan(P(1, 0, 0), P(0, 0, 4100), ctx)
    eq(#legs, 1); eq(legs[1].kind, "ship"); eq(legs[1].n, 3)
    eq(ns.Travel.Plan(P(1, 0, 0), P(2, 0, 0), ctx), nil, "no way")
    local code = ns.Travel.Encode({ { kind = "fly", from = ctx.fps[1], to = ctx.fps[2] }, legs[1] })
    eq(code, "F1-2,T3")
    local back = ns.Travel.Decode(code, ctx)
    eq(#back, 2); eq(back[1].to.id, 2); eq(back[2].transport.toZone, 1434)
end)

test("travel steps in the guide text", function()
    local ns = boot()
    local ctx = travelCtx()
    local text = ns.GuideBuilder.Build({
        { questId = 10, name = "Erste", starter = { map = 1434, x = 30, y = 30 },
          travel = { { kind = "fly", from = ctx.fps[1], to = ctx.fps[2] }, { kind = "ship", n = 3, transport = ctx.transports[3] } } },
    }, { group = "G", name = "N" }, "Sideline C-000002", ns.L, { sequential = true })
    has(text, "step\n    .goto 1413,50.00,30.00\n    .fly Freewind Post >>Fliegt nach Freewind Post\n")
    has(text, "step\n    .goto 1411,50.00,13.00\n    .zone 1434 >>Nehmt den Zeppelin nach Schlingendorntal\n")
    if text:find(".accept 10", 1, true) < text:find(".zone 1434", 1, true) then error("travel after accept") end
end)

local function travelWorld(cfg)
    cfg = cfg or {}
    cfg.quests = cfg.quests or { [600] = { name = "Ferne Quest", level = 44, npc = 7, zoneOrSort = 33 } }
    cfg.steps = cfg.steps or {
        { elements = { { tag = "accept", questId = 100 } } },
        { elements = { { tag = "turnin", questId = 600 } } },
    }
    local vec = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
    cfg.globals = cfg.globals or {}
    cfg.globals.UnitFactionGroup = function() return "Horde" end
    cfg.globals.RXPCData = { flightPaths = { [10] = "Crossroads" } }
    cfg.globals.C_TaxiMap = { GetTaxiNodesForMap = function(continent)
        if continent == 1414 then return { { nodeID = 10, position = vec(0.6, 0.5) } } end
        return {}
    end }
    local extra, result, world = fakeWorld(cfg)
    extra.RXP.FPDB = { Horde = { [10] = { name = "Crossroads, The Barrens" } } }
    -- npc 7 (quest giver) in Stranglethorn (area 33 -> map 1434, other continent);
    -- zeppelin masters 12136 (Durotar tower, Kalimdor) and 3149 (Grom'gol)
    local lib = extra.LibQuestieDB
    local oldSpawns = lib.Npc.spawns
    lib.Npc.spawns = function(id)
        if id == 7 then return { [33] = { { 32, 30 } } } end
        if id == 12136 then return { [215] = { { 52, 50 } } } end
        if id == 3149 then return { [33] = { { 31, 29 } } } end
        return oldSpawns(id)
    end
    lib.Support.Get = (function(orig) return function(name)
        if name == "ZoneDB" then
            return { private = { areaIdToUiMapId = "return {[215] = 1412, [33] = 1434}", areaIdToUiMapIdOverride = "return {}",
                uiMapIdToAreaId = "return {[1412] = 215, [1434] = 33}" } }
        end
        return orig(name)
    end end)(lib.Support.Get)
    -- map 1434 is on instance 0, everything else on 1
    extra.C_Map.GetWorldPosFromMapPos = function(map, pos)
        return (map == 1434 or map == 1415) and 0 or 1, vec((pos.x - 0.5) * 1000, (pos.y - 0.5) * 1000)
    end
    extra.C_Map.GetMapInfo = function(map) return { name = map == 1434 and "Schlingendorntal" or "Durotar" } end
    return extra, result, world
end

test("integration: catch-up guide takes the zeppelin to the other continent", function()
    local extra, result = travelWorld()
    local ns = boot(extra)
    ns.Refresh()
    eq(table.concat(ns.check.list, ","), "600")
    ns.StartCatchUp()
    local text = result()
    has(text, ".zone 1434 >>Nehmt den Zeppelin nach Schlingendorntal")
    if text:find(".accept 600", 1, true) < text:find(".zone 1434", 1, true) then error("zeppelin after accept:\n" .. text) end
    -- switched off: no travel steps
    local extra2, result2 = travelWorld()
    local ns2 = boot(extra2)
    ns2.db.travel = false
    ns2.Refresh()
    ns2.StartCatchUp()
    local off = result2()
    if off:find("Zeppelin", 1, true) then error("travel although switched off") end
    -- but it still says where to go: into the other zone, shown with the next step
    has(off, "step\n    #completewith next\n    .zone 1434 >>Reist nach |cFFfa9602Schlingendorntal|r\n    .zoneskip 1434\n")
    -- with the zeppelin you land in the zone: no extra step
    if text:find("Reist nach", 1, true) then error("walk step after the zeppelin:\n" .. text) end
end)

test("group: the leader's travel steps reach the member unchanged", function()
    local sl = fakeSyncline(true, { { name = "Me", me = true, lead = true }, { name = "Bob" } })
    local extra, result = travelWorld({ globals = { SynclineAPI = sl.api } })
    local ns = boot(extra)
    ns.Refresh()
    ns.StartCatchUp()
    local plan = sl.last("p")
    has(plan, ";1>T3")
    local text = result()
    local sl2 = fakeSyncline(false, { { name = "Leader", lead = true }, { name = "Me", me = true } })
    local extra2, result2 = travelWorld({ globals = { SynclineAPI = sl2.api } })
    local ns2 = boot(extra2)
    ns2.Refresh()
    sl2.def.onMessage("Leader", plan)
    local text2, loaded2 = result2()
    eq(loaded2, nil)
    local steps = function(t) local n = 0 for _ in t:gmatch("\nstep") do n = n + 1 end return n end
    eq(steps(text2), steps(text), "same steps for everyone")
    has(text2, ".zone 1434")
end)

-- ---------------------------------------------------------------------------
-- what to do in the "complete" step
test("complete step: objective text, where, progress lines", function()
    local ns = boot()
    local text = ns.GuideBuilder.Build({
        { questId = 582, name = "Kopfjägerei", starter = { map = 1434, x = 30, y = 30 },
          obj = { text = "Bringt 30 Halsketten der Bloodscalp zu Nimboya.", count = 1,
                  targets = { { name = "Bloodscalp-Kopfjäger", point = { map = 1434, x = 25.5, y = 22.25 } } } } },
        { questId = 583, name = "Viele", obj = { count = 9 } },
    }, nil, "Sideline C-000003", ns.L, { sequential = true })
    has(text, "step\n    .goto 1434,25.50,22.25\n    >>Kopfjägerei: Bringt 30 Halsketten der Bloodscalp zu Nimboya.\n    .complete 582,1\n    .isQuestNotComplete 582\n")
    has(text, ".complete 583,6\n    .isQuestNotComplete 583")
    if text:find(".complete 583,7", 1, true) then error("capped at 6") end
end)

test("integration: objectives from QuestieDB in the catch-up guide", function()
    local extra, result = chainWorld({
        quests = {
            [300] = { name = "Kette 1", npc = 2, level = 30, zoneOrSort = 215,
                      objectives = { { { 3, nil, 5 } }, nil, { { 950, nil, 10 } } },
                      objectivesText = { "Tötet 5 Npc3 und bringt 10 Item950." } },
            [301] = { name = "Kette 2", npc = 2, level = 32, preQuestSingle = { 300 }, zoneOrSort = 215 },
            [302] = { name = "Kette 3", npc = 3, level = 34, preQuestSingle = { 301 }, zoneOrSort = 215 },
        },
        items = { [950] = { drops = { 2 } } },
    })
    STUB.level, STUB.xp = 6, 100
    local ns = boot(extra)
    ns.Refresh()
    STUB.level, STUB.xp = 5, 1000
    ns.StartCatchUp()
    local text = result()
    -- as RestedXP writes it: kill, loot, progress, mobs marked – the two
    -- objectives are far apart, so each gets its own step and arrow
    has(text, "step\n    .goto 1412,90.00,90.00\n    >>Tötet |cRXP_ENEMY_Npc3|r\n    .complete 300,1\n    .mob Npc3\n    .isQuestNotComplete 300\n")
    has(text, "step\n    .goto 1412,51.00,50.00\n    >>Tötet |cRXP_ENEMY_Npc2|r. Plündert sie für |cRXP_LOOT_Item950|r\n    .complete 300,2\n    .mob Npc2\n    .isQuestNotComplete 300\n")
    -- talk to the giver: chat bubble, target; turn in and accept the next part in one step
    has(text, "|Tinterface/worldmap/chatbubble_64grey.blp:20|tSprecht mit |cRXP_FRIENDLY_Npc2|r\n    .accept 300 >>Akzeptiert die Quest Kette 1\n    .target Npc2\n")
    has(text, "    .turnin 300 >>Gebt die Quest Kette 1 ab\n    .accept 301 >>Akzeptiert die Quest Kette 2\n    .target Npc2\n")
end)

test("complete step without data: the quest text, cut on a character", function()
    local ns = boot()
    local text = ns.GuideBuilder.Build({
        { questId = 584, name = "Die Suche nach Yenniku",
          obj = { text = "Bringt 9 Hauer der Bloodscalp zu Nimboya in das Basislager von Grom'gol.", count = 1,
                  goals = { "9\195\151 Hauer der Bloodscalp" },
                  targets = { { name = "Bloodscalp-Krieger, Bloodscalp-Jäger" } } } },
        { questId = 585, name = string.rep("ä", 60), obj = { text = "x" } },
    }, nil, "Sideline C-000004", ns.L, { sequential = true })
    -- no structured objectives: the quest's own words, cut short
    has(text, ">>Die Suche nach Yenniku: Bringt 9 Hauer der Bloodscalp zu Nimboya in...\n")
    local long = text:match(">>(\195\164[^\n]*)")
    if not long or #long > 70 or not long:find("%.%.%.$") then error("not cut: " .. tostring(long)) end
    if not long:sub(1, -4):match("^[\195\164]*$") then error("cut inside a character") end
    if (#long - 3) % 2 ~= 0 then error("odd byte count") end
end)

test("/sdl version: Sideline and the addons it works with", function()
    local extra = { C_AddOns = {
        IsAddOnLoaded = function(n) return n == "QuestieDB" or n == "RXPGuides" or n == "Sideline" end,
        GetAddOnMetadata = function(n, key)
            if key ~= "Version" then return nil end
            return ({ Sideline = "0.4.2", QuestieDB = "1.2.3", RXPGuides = "@project-version@" })[n]
        end,
    } }
    local ns, env = boot(extra)
    eq(ns.version, "0.4.2")
    env.SlashCmdList.SIDELINE("version")
    has(STUB.lastPrint, "Sideline 0.4.2 · QuestieDB 1.2.3 · RestedXP ? · Syncline |cff9aa0aanicht geladen|r")
end)

test("guide lines: every step starts at the same line on every client", function()
    local ns = boot()
    local function starts(text)
        local out, n = {}, 0
        for line in text:gmatch("[^\n\r]+") do
            n = n + 1
            if line:match("^%s*step") then out[#out + 1] = n end
        end
        return out
    end
    local B = ns.GuideBuilder
    -- leader: all data, a main guide to return to; member: little data, no main guide
    local full = B.Build({
        { questId = 1, name = "A", starter = { map = 1412, x = 1, y = 1 }, finisher = { map = 1412, x = 2, y = 2 },
          obj = { count = 9, goals = { "x" }, targets = { { name = "Mob", point = { map = 1412, x = 3, y = 3 } } } } },
        { questId = 2, name = "B", starter = { map = 1412, x = 1, y = 1 }, obj = { count = 1 } },
    }, { group = "RestedXP", name = "Main" }, "Sideline C-000005", ns.L, { sequential = true, display = "D" })
    local thin = B.Build({
        { questId = 1, name = "A" },
        { questId = 2, name = "B" },
    }, nil, "Sideline C-000005", ns.L, { sequential = true })
    eq(table.concat(starts(full), ","), table.concat(starts(thin), ","))
    eq(starts(full)[1], B.HEADER_LINES + 1)
    eq(starts(full)[2] - starts(full)[1], B.STEP_LINES)
    -- no step is longer than STEP_LINES
    local s = starts(full)
    for i = 2, #s do if s[i] - s[i - 1] ~= B.STEP_LINES then error("step " .. (i - 1) .. " too long") end end
    -- the format is part of the name
    has(B.NameFor("catchup", { 1 }), "Sideline C-")
    if B.NameFor("catchup", { 1 }) == "Sideline C-" .. "000000" then error("no hash") end
end)

test("group: someone with another Sideline version gets a warning, once", function()
    local sl = fakeSyncline(false, { { name = "Me", me = true }, { name = "Bob" } })
    local extra = fakeWorld({ globals = { SynclineAPI = sl.api } })
    local ns = boot(extra)
    STUB.lastPrint = nil
    sl.def.onMessage("Bob-Realm", "s^2^grind^100^11^0^0")
    has(STUB.lastPrint, "Bob hat eine ältere Sideline-Version")
    STUB.lastPrint = nil
    sl.def.onMessage("Bob-Realm", "p^2^c^Sideline C-123456^1,2^")
    eq(STUB.lastPrint, nil, "only once, and no guide from it")
    eq(ns.Group.Peers().Bob, nil)
    sl.def.onMessage("Bob-Realm", "s^11^grind^100^11^0^0^0.4.2")
    eq(ns.Group.Peers().Bob.version, "0.4.2")
end)

test("guide steps like RestedXP: givers, merged talks, item and object starts", function()
    local ns = boot()
    local npc = function(id, name) return { kind = "npc", id = id, name = name, map = 1412, x = 10, y = 10 } end
    local B = ns.GuideBuilder
    -- fillers: accepts at the same giver in one step, even if not next to each other
    local text = B.Build({
        { questId = 1, name = "A", starter = npc(5, "Gorn"), finisher = npc(6, "Tara") },
        { questId = 2, name = "B", starter = npc(7, "Ulf"), finisher = npc(6, "Tara") },
        { questId = 3, name = "C", starter = npc(5, "Gorn"), finisher = npc(6, "Tara") },
        { questId = 4, name = "D", starter = { kind = "item", id = 777, name = "Alte Karte" } },
        { questId = 5, name = "E", starter = { kind = "object", id = 88, name = "Steckbrief", map = 1412, x = 1, y = 1 },
          finisher = npc(6, "Tara") },
    }, nil, "Sideline F-000009", ns.L, {})
    has(text, "Sprecht mit |cRXP_FRIENDLY_Gorn|r\n    .accept 1 >>Akzeptiert die Quest A\n    .accept 3 >>Akzeptiert die Quest C\n    .target Gorn\n")
    has(text, "    .use 777 >>Benutzt |cRXP_LOOT_Alte Karte|r, um die Quest zu starten\n    .accept 4 >>Akzeptiert die Quest D\n")
    has(text, "    >>Klickt auf |cRXP_PICK_Steckbrief|r\n    .accept 5 >>Akzeptiert die Quest E\n")
    has(text, "Sprecht mit |cRXP_FRIENDLY_Tara|r\n    .turnin 1 >>Gebt die Quest A ab\n    .turnin 2 >>Gebt die Quest B ab\n    .turnin 3 >>Gebt die Quest C ab\n    .turnin 5 >>Gebt die Quest E ab\n    .target Tara\n")
    if text:find(".target Steckbrief", 1, true) then error("no .target for objects") end
    -- a full step stays within STEP_LINES
    local many = {}
    for i = 1, 12 do many[i] = { questId = 100 + i, name = "Q" .. i, starter = npc(5, "Gorn"), finisher = npc(5, "Gorn"),
        obj = { count = 9, parts = {
            { kind = "kill", name = "Eber", mobs = { "Eber" } },
            { kind = "loot", name = "Hauer", sources = { "Eber", "Keiler, alt" }, mobs = { "Eber", "Keiler, alt" } },
            { kind = "pick", name = "Kiste", sources = { "Truhe" } },
            { kind = "click", name = "Fass" } },
          targets = { { name = "Eber", point = { map = 1412, x = 2, y = 2 } } } } } end
    local big = B.Build(many, { name = "Main" }, "Sideline F-00000a", ns.L, { display = "x" })
    local n, size, max = 0, 0, 0
    for line in big:gmatch("[^\n]+") do
        if line:match("^step") then max = math.max(max, size); size = 0 end
        size = size + 1
    end
    max = math.max(max, size)
    eq(max, B.STEP_LINES, "every step padded to, never above, STEP_LINES")
    has(big, ".mob Eber;Keiler, alt\n")
    has(big, ">>Plündert |cRXP_PICK_Truhe|r für |cRXP_LOOT_Kiste|r")
    if big:find("Fass", 1, true) then error("only 3 objective lines") end
end)

-- ---------------------------------------------------------------------------
-- the route through a mini guide
local function rpt(x, y) return { map = 1412, x = x, y = y, instance = 1, wx = x * 10, wy = y * 10 } end
local function rgiver(id, x, y) local p = rpt(x, y); p.kind = "npc"; p.id = id; p.name = "N" .. id; return p end
local function rquest(id, gx, gy, ox, oy, fid, fx, fy)
    return { questId = id, name = "Q" .. id, starter = rgiver(id * 10, gx, gy),
             finisher = fid and rgiver(fid, fx, fy) or rgiver(id * 10, gx, gy),
             obj = { count = 1, parts = { { kind = "kill", name = "M" .. id, mobs = { "M" .. id } } },
                     targets = { { name = "M" .. id, point = rpt(ox, oy) } } } }
end
local function order(route)
    local out = {}
    for _, st in ipairs(route) do out[#out + 1] = st.kind:sub(1, 1) .. st.quest.questId end
    return table.concat(out, " ")
end

test("route: nearby quests are taken together, far ones later", function()
    local ns = boot()
    ns.QuestSource.Entry = function() return nil end
    local picks = { rquest(1, 10, 10, 12, 12), rquest(2, 80, 80, 82, 82), rquest(3, 11, 10, 12, 13) }
    local route = ns.Route.Build(picks, rpt(9, 10))
    eq(order(route), "a1 a3 d1 d3 t1 t3 a2 d2 t2")
    -- same input, same route (everyone in the group builds the same)
    eq(order(ns.Route.Build({ rquest(1, 10, 10, 12, 12), rquest(2, 80, 80, 82, 82), rquest(3, 11, 10, 12, 13) }, rpt(9, 10))), order(route))
end)

test("route: a quest comes after the turn-in of its prerequisite", function()
    local ns = boot()
    ns.QuestSource.Entry = function(id) if id == 2 then return { single = { 1 } } end end
    -- 2's giver is right here, 1 is further away: still 1 first
    local picks = { rquest(1, 50, 50, 52, 52), rquest(2, 10, 10, 11, 11) }
    local route = ns.Route.Build(picks, rpt(10, 10))
    eq(order(route), "a1 d1 t1 a2 d2 t2")
end)

test("route: guide text, objectives side by side, start in the plan code", function()
    local ns = boot()
    ns.QuestSource.Entry = function() return nil end
    local picks = { rquest(1, 10, 10, 12, 12), rquest(3, 11, 10, 12, 13) }
    local route = ns.Route.Build(picks, rpt(9, 10))
    local text = ns.GuideBuilder.Build(picks, nil, "Sideline C-00000b", ns.L, { route = route })
    -- two givers, both accepts before going out; both objectives in one step
    has(text, ".accept 1 >>Akzeptiert die Quest Q1\n    .target N10\n")
    has(text, ">>Tötet |cRXP_ENEMY_M1|r\n    >>Tötet |cRXP_ENEMY_M3|r\n    .complete 1,1\n    .complete 3,1\n    .mob M1;M3\n    .isQuestNotComplete 1\n    .isQuestNotComplete 3\n")
    local code = ns.Route.Encode(rpt(9.5, 10.25), route)
    eq(code, "@1412:9.50:10.25")
    local st = ns.Route.DecodeStart(code)
    eq(st.map, 1412); eq(st.x, 9.5); eq(st.y, 10.25)
end)

test("group: who has to go to the quest giver (shareable quests)", function()
    local sl = fakeSyncline(true, { { name = "Me", me = true, lead = true }, { name = "Bob" } })
    local extra = fakeWorld({ globals = { SynclineAPI = sl.api } })
    local flags = { [101] = 8 }
    extra.LibQuestieDB.Quest.questFlags = function(id) return flags[id] or 0 end
    local ns = boot(extra)
    ns.Refresh()
    -- my next quest (guide step 3) and what I tell the group
    eq(table.concat(ns.Share.Upcoming(), ","), "101")
    has(sl.last("e"), "e^11^101:o")
    local snap = { members = { { name = "Me", me = true }, { name = "Bob" } } }
    local function row() local r = ns.Group.ShareRows(snap)[1]; return r and r.text end
    -- Bob hasn't said anything yet: unknown, still listed
    sl.def.onMessage("Bob-Realm", "e^11^101:o")
    has(row(), "teilbar – einer holt sie und teilt sie")
    sl.def.onMessage("Bob-Realm", "e^11^101:h")
    has(row(), "Bob hat sie schon – einfach teilen")
    flags[101] = 0
    sl.def.onMessage("Bob-Realm", "e^11^101:o")
    has(row(), "nicht teilbar – zum Questgeber: Bob, Me")
    sl.def.onMessage("Bob-Realm", "e^11^101:p")
    has(row(), "nicht teilbar – zum Questgeber: Me")
    has(row(), "Bob: Vorquest fehlt")
    sl.def.onMessage("Bob-Realm", "e^11^101:d")
    flags[101] = 8
    has(row(), "zum Questgeber: Me")
    -- in the guide: "(teilbar)" on the accept
    local text = ns.GuideBuilder.Build({ { questId = 101, name = "X", starter = { kind = "npc", id = 1, name = "N", map = 1412, x = 1, y = 1 } } },
        nil, "Sideline F-00000c", ns.L, {})
    has(text, ".accept 101 >>Akzeptiert die Quest X (teilbar)")
    -- alone: no rows
    eq(#ns.Group.ShareRows({ members = { { name = "Me", me = true } } }), 0)
end)

test("needed items: in the bank, gone, with you – view, chat, group", function()
    local sl = fakeSyncline(true, { { name = "Me", me = true, lead = true }, { name = "Bob" } })
    local extra = fakeWorld({ globals = { SynclineAPI = sl.api } })
    local Q = extra.LibQuestieDB.Quest
    Q.requiredSourceItems = function(id) if id == 101 then return { 5000 } end end
    Q.objectives = function(id)
        if id == 101 then return { nil, nil, { { 6000, "Amulett", 2 }, { 7000, "Zahn", 5 } } } end
    end
    Q.sourceItemId = function() return 0 end
    extra.LibQuestieDB.Item.npcDrops = function(id) if id == 7000 then return { 3 } end end
    -- bags / with bank
    local counts = { [5000] = { 0, 1 }, [6000] = { 0, 0 } }
    extra.C_Item = { GetItemCount = function(id, bank)
        local c = counts[id] or { 0, 0 }
        return bank and c[2] or c[1]
    end, GetItemNameByID = function(id) return "Item" .. id end }
    local ns = boot(extra)
    -- the item to take it, and the one to bring; the dropped tooth isn't "brought"
    local f = ns.Needs.ForQuest(101)
    eq(#f, 2)
    eq(f[1].item, 5000); eq(f[1].kind, "start")
    eq(f[2].item, 6000); eq(f[2].kind, "bring"); eq(f[2].count, 2)
    local list = ns.Needs.List()
    eq(list[1].status, "missing"); eq(list[1].item, 6000)
    eq(list[2].status, "bank"); eq(list[2].item, 5000)
    eq(list[1].soon, true)
    -- chat, once
    STUB.lastPrint = nil
    ns.Needs.WarnSoon()
    has(STUB.lastPrint, "braucht |cffffffff[Item")
    STUB.lastPrint = nil
    ns.Needs.WarnSoon()
    eq(STUB.lastPrint, nil, "only once")
    -- at the bank
    ns.Needs.AtBank()
    has(STUB.lastPrint, "Für kommende Quests aus der Bank holen: |cffffffff[Item5000]|r")
    -- remembered from the bank, even when the game can't count it later
    counts[5000] = { 0, 0 }
    local _, bank = ns.Needs.Where(5000)
    eq(bank, 1)
    -- bags view lists them first
    local v = ns.Views.bags()
    has(v.rows[1].text, "Für kommende Quests mitbringen")
    has(v.rows[2].text, "fehlt")
    -- group: I need the start item, it's in the bank
    eq(ns.Share.Status(101), "b")
    counts[5000] = { 1, 1 }
    eq(ns.Share.Status(101), "o")
    sl.def.onMessage("Bob-Realm", "e^11^101:b")
    has(ns.Group.ShareRows({ members = { { name = "Me", me = true }, { name = "Bob" } } })[1].text, "Bob: Gegenstand auf der Bank")
end)

test("route guide: a step for walking into another zone, none after flying there", function()
    local extra = fakeWorld()
    extra.C_Map.GetMapInfo = function(map) return { name = map == 1446 and "Tanaris" or "Feralas" } end
    extra.C_Map.GetMapInfoAtPosition = function(cont, x, y) return { mapID = x > 0.5 and 1446 or 1444 } end
    local ns = boot(extra)
    local function at(map) return { kind = "npc", id = map, name = "N" .. map, map = map, x = 50, y = 50 } end
    local q1 = { questId = 1, name = "A", starter = at(1444), finisher = at(1444) }
    local q2 = { questId = 2, name = "B", starter = at(1446), finisher = at(1446) }
    local route = {
        { kind = "accept", quest = q1, point = q1.starter }, { kind = "turnin", quest = q1, point = q1.finisher },
        { kind = "accept", quest = q2, point = q2.starter }, { kind = "turnin", quest = q2, point = q2.finisher },
    }
    local text = ns.GuideBuilder.Build({ q1, q2 }, nil, "Sideline C-00000d", ns.L, { route = route, start = { map = 1444 } })
    has(text, "#completewith next\n    .zone 1446 >>Reist nach |cFFfa9602Tanaris|r\n    .zoneskip 1446\n")
    local _, n = text:gsub("Reist nach", "")
    eq(n, 1, "only into Tanaris")
    -- flying to a flight path in Tanaris: no walking step
    route[3].travel = { { kind = "fly", from = { map = 1414, x = 30, y = 50, instance = 1, name = "Camp Mojache" },
                          to = { map = 1414, x = 60, y = 50, instance = 1, name = "Gadgetzan" } } }
    local flown = ns.GuideBuilder.Build({ q1, q2 }, nil, "Sideline C-00000e", ns.L, { route = route, start = { map = 1444 } })
    has(flown, ".fly Gadgetzan >>Fliegt nach Gadgetzan")
    if flown:find("Reist nach", 1, true) then error("walk step after flying:\n" .. flown) end
end)

test("guide check: the whole missing chain, even if the guide turns parts of it in later", function()
    local ns = boot()
    -- 1 -> 2 -> 3, and 5 needs 3 and 4 (group). The guide (from step 1) turns in
    -- 3, 4 and 5 – I have none of them, nothing done.
    local pre = { [2] = { { 1 } }, [3] = { { 2 } }, [5] = { nil, { 3, 4 } } }
    local q = {
        done = function() return false end, active = function() return false end,
        pre = function(id) local p = pre[id]; if p then return p[1], p[2] end end,
    }
    local steps = { { turnins = { 3 } }, { turnins = { 4 } }, { turnins = { 5 } } }
    local r = ns.GuideCheck.Run(steps, 1, q)
    local list = ns.GuideCheck.CatchUpList(r)
    eq(table.concat(list, ","), "1,2,3,4,5")
    -- a quest I have in the log does count as done once the guide turns it in
    q.active = function(id) return id == 3 end
    r = ns.GuideCheck.Run({ { turnins = { 3 } }, { accepts = { 6 } } }, 1,
        { done = q.done, active = q.active, pre = function(id) if id == 6 then return { 3 } end end })
    eq(#r.blocked, 0)
end)

test("turn-in run: finished quests, bank first for quests that need items from it", function()
    local extra, result = fakeWorld()
    local lib = extra.LibQuestieDB
    -- quest log: 200 finished, 201 only misses 3x item 800 which is in the bank, 203 unfinished
    local log = { 200, 201, 203 }
    extra.C_QuestLog = extra.C_QuestLog or {}
    local QL = extra.C_QuestLog
    QL.GetNumQuestLogEntries = function() return #log + 1 end
    QL.GetInfo = function(i)
        if i == 1 then return { isHeader = true } end
        return { questID = log[i - 1] }
    end
    QL.IsComplete = function(id) return id == 200 end
    QL.GetQuestObjectives = function(id)
        if id == 201 then return { { type = "item", finished = false } } end
        return { { type = "monster", finished = false } }
    end
    lib.Quest.objectives = function(id)
        if id == 201 then return { nil, nil, { { 800, "Fell", 3 } } } end
        if id == 203 then return { nil, nil, { { 801, "Zahn", 2 } } } end
    end
    extra.C_Item = { GetItemCount = function(id, bank)
        if id == 800 then return bank and 3 or 0 end
        if id == 801 then return bank and 5 or 0 end
        return 0
    end, GetItemNameByID = function(id) return "Item" .. id end }
    -- a banker (npc 7), friendly to the Horde
    lib.Enum.npcFlags = { BANKER = 131072 }
    lib.Npc.GetAllIds = function() return { 1, 2, 3, 7 } end
    lib.Npc.npcFlags = function(id) return id == 7 and 131072 + 1 or 0 end
    lib.Npc.friendlyToFaction = function(id) return id == 7 and "AH" or nil end
    local oldSpawns = lib.Npc.spawns
    lib.Npc.spawns = function(id) if id == 7 then return { [215] = { { 52, 52 } } } end return oldSpawns(id) end
    extra.UnitFactionGroup = function() return "Horde" end
    local ns = boot(extra)
    ns.Refresh()
    local r = ns.TurnIn.Collect()
    eq(table.concat(r.list, ","), "200,201", "203 needs a monster too: not with the bank alone")
    eq(r.bank[201][1].item, 800)
    eq(ns.StartTurnIns(), true)
    local text = result()
    has(text, "#displayname Sideline: Abgaberunde (2)")
    has(text, "#name Sideline T-")
    -- the bank: talk to the banker, take out, done when it's in the bags
    has(text, "Sprecht mit |cRXP_FRIENDLY_Npc7|r – holt aus der Bank: |cRXP_LOOT_Item800|r\n    .collect 800,3\n    .target Npc7\n")
    has(text, ".turnin 200 >>Gebt die Quest")
    has(text, ".turnin 201 >>Gebt die Quest")
    if text:find(".accept", 1, true) then error("no accepts on a turn-in run:\n" .. text) end
    if text:find(".turnin 201", 1, true) < text:find(".collect 800", 1, true) then error("bank after turn-in:\n" .. text) end
    -- nothing to turn in
    log = { 203 }
    STUB.lastPrint = nil
    ns.StartTurnIns()
    has(STUB.lastPrint, "Nichts abzugeben")
end)

test("group: extra steps only some of us have (class/race steps)", function()
    local sl = fakeSyncline(true, { { name = "Me", me = true, lead = true }, { name = "Bob" } })
    local steps = {
        { stepId = 1005, elements = { { tag = "accept", questId = 100 } } },
        { stepId = 1010, elements = { { tag = "accept", questId = 101, text = "Akzeptiert A" } } },
        { stepId = 1012, elements = { { text = "|Tinterface/x.blp:20|tSprecht mit |cRXP_FRIENDLY_Krom'zar|r" } } },
        { stepId = 1014, elements = { { text = "Tötet Eber, 8 Stück" } } },
        { stepId = 1016, elements = {} },
    }
    local extra = fakeWorld({ steps = steps, globals = { SynclineAPI = sl.api } })
    extra.RXP.currentGuide.guideId = 1000
    extra.UnitClass = function(name) if name == "Bob" or name == "Bob-Realm" then return "Krieger", "WARRIOR", 1 end return "Krieger", "WARRIOR", 1 end
    local ns = boot(extra)
    ns.Refresh()
    local mine = ns.Extra.Mine()
    eq(table.concat(mine.lines, ","), "10,12,14,16")
    eq(mine.byLine[12].label, "Sprecht mit Krom'zar")
    eq(mine.byLine[14].label, "Tötet Eber 8 Stück", "no separators of our messages")
    has(sl.last("l"), "l^11^" .. mine.key .. "^10,12,14,16")
    -- Bob looks at the same stretch but has no line 12: that one is only mine
    STUB.lastPrint = nil
    sl.def.onMessage("Bob-Realm", "l^11^" .. mine.key .. "^10,14,16")
    has(STUB.lastPrint, "Nur für dich: Schritt 3 – Sprecht mit Krom'zar (nicht für Bob)")
    has(sl.last("x"), "x^11^3:Sprecht mit Krom'zar")
    -- other guide: nothing
    sl.def.onMessage("Bob-Realm", "l^11^ffffff^10,14,16")
    eq(#ns.Group.MyExtras(), 0)
    -- Bob names his: a chat line once, and a row on the card
    STUB.lastPrint = nil
    sl.def.onMessage("Bob-Realm", "x^11^7:Sprecht mit dem Kriegerlehrer")
    has(STUB.lastPrint, "Bob (Krieger) hat einen Schritt, den du nicht hast: Sprecht mit dem Kriegerlehrer")
    STUB.lastPrint = nil
    sl.def.onMessage("Bob-Realm", "x^11^7:Sprecht mit dem Kriegerlehrer")
    eq(STUB.lastPrint, nil, "only once")
    local rows = ns.Group.ExtraRows({ members = { { name = "Me", me = true }, { name = "Bob" } } })
    has(rows[1].text, "Bob (Krieger)")
    has(rows[1].text, "hat einen Extra-Schritt: Sprecht mit dem Kriegerlehrer")
end)

test("dungeon guide: Dire Maul tribute – registered, same lines in German and English, checklist", function()
    local extra, result, world = fakeWorld()
    extra.C_Item = { GetItemCount = function(id, bank)
        if id == 18249 then return 1 end              -- Crescent Key with me
        if id == 3829 then return bank and 1 or 0 end -- Frost Oil in the bank
        return 0
    end, GetItemNameByID = function(id) return "Item" .. id end }
    local ns, env = boot(extra)
    -- registered at load, in its own group
    local text = world.dungeons["Dire Maul North - Tribute"]
    has(text, "#group Sideline Guides\n")
    has(text, "#displayname Düsterbruch Nord – Tribut-Run\n")
    has(text, ".collect 18266,1 >>")
    has(text, ".accept 5518 >>Akzeptiert die Quest Der Ogeranzug der Gordok")
    has(text, ".turnin 1193 >>")
    has(text, ".goto 1444,62.50,24.90,25 >>")
    has(text, ".aura 1 >>|cRXP_ENEMY_König Gordok|r töten – nur ihn")
    -- English client: other words, the very same lines
    local function starts(t)
        local out, n = {}, 0
        for line in t:gmatch("[^\n]+") do n = n + 1; if line == "step" then out[#out + 1] = n end end
        return table.concat(out, ","), n
    end
    env.GetLocale = function() return "enUS" end
    local en = ns.Dungeons.Text(ns.Dungeons.Get("dmn-tribute"))
    has(en, ".aura 1 >>|cRXP_ENEMY_King Gordok|r – kill him, and only him")
    eq(select(1, starts(en)), select(1, starts(text)))
    eq(select(2, starts(en)), select(2, starts(text)))
    local qsEn = ns.Dungeons.Text(ns.Dungeons.Get("quel-shalla"))
    has(qsEn, "Lorekeeper Lydros")
    env.GetLocale = function() return "deDE" end
    local qsDe = ns.Dungeons.Text(ns.Dungeons.Get("quel-shalla"))
    eq(select(1, starts(qsEn)), select(1, starts(qsDe)))
    -- the guide is not a main guide: no gap, no guide check in it
    eq(ns.RXPAdapter.IsSidelineGuide({ group = "Sideline Guides" }), true)
    -- tab: checklist with what I have
    local v = ns.Views.dungeons()
    has(v.rows[1].text, "Düsterbruch Nord – Tribut-Run")
    eq(v.search, true)
    -- filter and search
    ns.UI.guideFilter = "gear"
    v = ns.Views.dungeons()
    eq(#v.rows, 3); has(v.rows[1].text, "Brustplatte"); has(v.rows[2].text, "Geister-Katana"); has(v.rows[3].text, "Quel'Shalla")
    eq(v.buttons[4].primary, true)
    ns.UI.guideFilter = "all"; ns.UI.guideText = "gordok"
    v = ns.Views.dungeons()
    eq(#v.rows, 1); has(v.rows[1].text, "Düsterbruch")
    ns.UI.guideText = "nichtda"
    v = ns.Views.dungeons()
    eq(#v.rows, 0); has(v.message, "Kein Guide passt")
    ns.UI.guideText = ""
    -- a click opens the detail with the checklist
    ns.Views.dungeons().rows[1].onClick()
    eq(ns.UI.guideSel, "dmn-tribute")
    v = ns.Views.dungeons()
    eq(v.buttons[2].label, "Zurück")
    local all = {}
    for _, r in ipairs(v.rows) do all[#all + 1] = r.text end
    all = table.concat(all, "\n")
    has(all, "dabei|r  Item18249")
    has(all, "auf der Bank|r  Item3829")
    has(all, "fehlt|r  Item14048 x4")
    -- back to the list
    v.buttons[2].onClick()
    eq(ns.UI.guideSel, nil)
    -- load it
    eq(ns.Dungeons.Start("dmn-tribute"), true)
    local _, loaded = result()
    eq(loaded.group, "Sideline Guides"); eq(loaded.name, "Dire Maul North - Tribute")
end)

test("scripted guide: order by hand, quest givers and objectives from QuestieDB", function()
    local extra, result = chainWorld()
    local ns = boot(extra)
    ns.Refresh()
    eq(ns.QuestSource.Ready(), true)
    local d = { key = "test", name = "Test - Script", title = function() return "Test" end,
        script = function()
            return { { "A", 300 }, { "D", 300 }, { "T", 300 }, { "A", 301 },
                     { "N", lines = { "    .aura 1 >>Hand-written" }, point = { map = 1412, x = 41, y = 45 } },
                     { "T", 301 } }
        end }
    local text = ns.Dungeons.Text(d)
    has(text, "#group Sideline Guides\n")
    has(text, "#displayname Test\n")
    -- turn in 300 and take 301 at the same giver: one step
    has(text, "    .turnin 300 >>Gebt die Quest Kette 1 ab\n    .accept 301 >>Akzeptiert die Quest Kette 2\n")
    has(text, ">>Erledigt Kette 1\n    .isQuestNotComplete 300\n")
    has(text, "step\n    .goto 1412,41.00,45.00\n    .aura 1 >>Hand-written\n")
    -- the Hyjal quest line builds, and is registered once QuestieDB is ready
    local hy = ns.Dungeons.Text(ns.Dungeons.Get("hyjal-staff"))
    has(hy, "#name Mount Hyjal - The Staff of the Mountain\n")
    has(hy, ".accept 96321 >>")
    has(hy, ".goto 2482,41.00,45.00\n    >>Rechtsklick auf das |cRXP_PICK_Krähenbildnis|r")
    has(hy, ".turnin 93848 >>")
    -- 96321 … 93773 one after the other: each turned in before the next is taken
    local a2, t1 = hy:find(".accept 96131", 1, true), hy:find(".turnin 96321", 1, true)
    if not (t1 and a2 and t1 < a2) then error("chain out of order") end
    local cb = ns.Dungeons.Text(ns.Dungeons.Get("chromatic-breastplate"))
    has(cb, "#name Breastplate of the Chromatic Flight\n")
    for _, id in ipairs({ 5160, 5161, 5162, 5164, 5166 }) do has(cb, ".accept " .. id .. " >>") end
    has(cb, ".turnin 5166 >>")
    has(cb, "Awbee|r auf dem Vorsprung hinter der Arena")
    if cb:find(".turnin 5166", 1, true) < cb:find(".accept 5166", 1, true) then error("turn-in before accept") end
    local dg = ns.Dungeons.Text(ns.Dungeons.Get("dawns-gambit"))
    has(dg, "#name Dawn's Gambit\n")
    has(dg, "#displayname Dämmerungstrickfalle\n")
    local last = 0
    for _, id in ipairs({ 4726, 4808, 4809, 4810, 4734, 4735, 5522, 5531, 4771 }) do
        local at = dg:find(".accept " .. id .. " >>", 1, true)
        local tn = dg:find(".turnin " .. id .. " >>", 1, true)
        if not (at and tn and at > last and tn > at) then error("chain out of order at " .. id) end
        last = tn
    end
    has(dg, "Vorführraum")
    local gk = ns.Dungeons.Text(ns.Dungeons.Get("ghost-katana"))
    has(gk, "#name Ghost Katana - Shen'dralas\n")
    last = 0
    for _, id in ipairs({ 92914, 96010, 96018, 93016, 93394, 93450, 93546, 96060 }) do
        local at = gk:find(".accept " .. id .. " >>", 1, true)
        local tn = gk:find(".turnin " .. id .. " >>", 1, true)
        if not (at and tn and at > last and tn > at) then error("katana chain out of order at " .. id) end
        last = tn
    end
    has(gk, "Stirb mit dem Schwert in der Tasche")
    has(gk, ".goto 2652,43.56,34.29\n    .complete 92914,1 >>")
    has(gk, ".goto 2652,73.33,23.09\n    .complete 92914,2 >>")
    has(gk, ".goto 2652,47.38,77.31\n    .complete 92914,3 >>")
    local qs = ns.Dungeons.Text(ns.Dungeons.Get("quel-shalla"))
    has(qs, "#name Quel'Shalla - The Darkened Glaive\n")
    has(qs, ".goto 2482,63.41,26.10 >>")
    has(qs, "Umbrinoth")
    local sb = ns.Dungeons.Text(ns.Dungeons.Get("scarlet-banner"))
    has(sb, ".goto 1417,62.2,54.4\n    .collect 215427,1 >>")
    has(sb, ".goto 1435,16.8,53.8\n    .collect 215425,1 >>")
    if not (sb:find("Krieger", 1, true) < sb:find("am Magier", 1, true) and sb:find("am Magier", 1, true) < sb:find("am Paladin", 1, true)
            and sb:find("am Paladin", 1, true) < sb:find("am Priester", 1, true)) then error("bust order") end
    eq(ns.Dungeons.Start("hyjal-staff"), true)
    local _, loaded = result()
    eq(loaded.group, "Sideline Guides")
end)

test("item guide: the quest that rewards it and its missing chain", function()
    local extra, result = chainWorld()
    -- item 999 is the reward of 302; item 950 is only an objective of 301
    extra.LibQuestieDB.Item.relatedQuests = function(id)
        if id == 999 then return { 302 } end
        if id == 950 then return { 301 } end
    end
    extra.LibQuestieDB.Item.GetAllIds = function() return { 950, 999, 5 } end
    local objectives = extra.LibQuestieDB.Quest.objectives
    extra.LibQuestieDB.Quest.objectives = function(id)
        if id == 301 then return { nil, nil, { { 950, "x", 3 } } } end
        return objectives and objectives(id)
    end
    STUB.level = 6
    local ns = boot(extra)
    ns.Refresh(true)
    eq(table.concat(ns.ItemGuide.Rewards(999), ","), "302")
    eq(#ns.ItemGuide.Rewards(950), 0, "an objective isn't a reward")
    local plan = ns.ItemGuide.Plan(999)
    eq(plan.quest, 302)
    eq(table.concat(plan.chain, ","), "300,301,302")
    -- found by ID, link or name
    eq(ns.ItemGuide.Find("999")[1], 999)
    eq(ns.ItemGuide.Find("|cffa335ee|Hitem:999::::::::60:::::|h[Item999]|h|r")[1], 999)
    eq(ns.ItemGuide.Find("item99")[1], 999)
    eq(#ns.ItemGuide.Find("item95"), 0, "no quest gives it")
    -- in the Guides search
    ns.UI.guideSel, ns.UI.guideFilter, ns.UI.guideText = nil, "all", "item999"
    local v = ns.Views.dungeons()
    local row = v.rows[#v.rows]
    has(row.text, "Guide für Item999 bauen")
    has(row.info, "Belohnung von Kette 3 – 3 Quests")
    ns.UI.guideText = ""
    -- start it
    eq(ns.ItemGuide.Start(999), true)
    local text = result()
    has(text, "#displayname Sideline: Item999\n")
    has(text, "#name Sideline I-")
    has(text, ".accept 300"); has(text, ".turnin 302")
    if text:find(".accept 301", 1, true) < text:find(".turnin 300", 1, true) then error("chain out of order") end
    -- not a quest reward
    STUB.lastPrint = nil
    eq(ns.ItemGuide.Start(950), false)
    has(STUB.lastPrint, "keine Quest gibt ihn")
end)

test("guides: items the client doesn't know yet show QuestieDB's name, and get asked for", function()
    local extra = fakeWorld()
    local asked = {}
    extra.C_Item = {
        GetItemNameByID = function() return nil end,
        GetItemCount = function() return 0 end,
        RequestLoadItemDataByID = function(id) asked[id] = true end,
        GetItemQualityByID = function(id) return id == 12871 and 4 or nil end,
        GetItemIconByID = function() return 134400 end,
    }
    extra.LibQuestieDB.Item.name = function(id) return id == 12871 and "Chromatischer Knochenpanzer" or nil end
    local ns = boot(extra)
    ns.UI.guideSel = "chromatic-breastplate"
    local v = ns.Views.dungeons()
    local all = {}
    for _, r in ipairs(v.rows) do all[#all + 1] = r.text end
    all = table.concat(all, "\n")
    has(all, "|T134400:14:14|t |cffa335eeChromatischer Knochenpanzer|r")
    eq(asked[12871], true)
    ns.UI.guideSel = nil
end)

test("wish list: add, have, where from, group, tooltip, Craftline", function()
    local extra = chainWorld()
    extra.LibQuestieDB.Item.relatedQuests = function(id) if id == 999 then return { 302 } end end
    extra.LibQuestieDB.Item.GetAllIds = function() return { 999, 777, 555, 444 } end
    extra.LibQuestieDB.Item.npcDrops = function(id) if id == 555 then return { 7 } end end
    local counts = { [777] = { 1, 1 }, [555] = { 0, 2 } }
    extra.C_Item = {
        GetItemNameByID = function(id) return "Item" .. id end,
        GetItemCount = function(id, bank) local c = counts[id] or { 0, 0 }; return bank and c[2] or c[1] end,
        IsEquippedItem = function(id) return id == 444 end,
    }
    local sl = fakeSyncline(true, { { name = "Me", me = true, lead = true }, { name = "Bob-Realm" } })
    extra.SynclineAPI = sl.api
    local setCalls = {}
    extra.CraftlineAPI = { version = 1, Ready = function() return true end,
        Crafters = function(id) if id == 777 then return { { char = "Elara-Forever", prof = "tailoring" } } end return {} end,
        SetList = function(name, items, opts) setCalls[#setCalls + 1] = { name = name, items = items, opts = opts }; return "L1", #items end,
        ShowList = function() return true end }
    STUB.level = 6
    local ns = boot(extra)
    ns.Refresh(true)
    -- finding: ID, link, name
    eq(ns.Wish.Find("555")[1], 555)
    eq(ns.Wish.Find("|Hitem:444::|h[x]|h")[1], 444)
    eq(ns.Wish.Find("item77")[1], 777)
    -- adding (twice is once), via the slash command too
    eq(ns.Wish.Add(999), true); eq(ns.Wish.Add(999), false)
    ns.Wish.Add(777); ns.Wish.Add(555)
    eq(ns.Wish.Count(), 3)
    -- have: bags / bank / worn
    eq(ns.Wish.Have(777).done, true)
    eq(ns.Wish.Have(555).bank, 2); eq(ns.Wish.Have(555).done, true)
    eq(ns.Wish.Have(999).done, false)
    ns.Wish.Add(444); eq(ns.Wish.Have(444).worn, true); eq(ns.Wish.Have(444).done, true)
    -- where from
    local q = ns.Wish.Sources(999)[1]
    eq(q.kind, "quest"); has(q.text, "Kette 3 – 3 Quests")
    eq(ns.Wish.Sources(777)[1].kind, "craft"); has(ns.Wish.Sources(777)[1].text, "Elara")
    local s555 = ns.Wish.Sources(555)[1]
    eq(s555.kind, "drop"); has(s555.text, "Npc7")
    eq(ns.Wish.Sources(444)[1].kind, "unknown")
    -- the group gets what I still miss, and I see theirs
    ns.Refresh()
    eq(sl.last("m"), "m^11^999")
    sl.def.onMessage("Bob-Realm", "m^11^555,999")
    eq(table.concat(ns.Wish.WantedBy(999), ","), "du,Bob")
    eq(ns.Wish.TipLine(555), "Merkliste: Bob")
    eq(ns.Wish.TipLine(1), nil)
    -- the tab
    ns.UI.tab, ns.UI.wishText = "wish", "item44"
    local v = ns.Views.wish()
    local texts = {}
    for _, r in ipairs(v.rows) do texts[#texts + 1] = r.text .. " | " .. r.info end
    local all = table.concat(texts, "\n")
    has(all, "gemerkt"); has(all, "Item999"); has(all, "Deine Gruppe braucht noch")
    has(all, "Bob")
    has(v.summary, "4 Teile auf der Liste · 1 fehlen noch")
    -- to Craftline: only what's missing, with the amount
    v.buttons[1].onClick()
    has(setCalls[1].name, "Sideline: "); eq(#setCalls[1].items, 1)
    eq(setCalls[1].items[1].id, 999); eq(setCalls[1].items[1].qty, 1); eq(setCalls[1].opts.replace, true)
    -- detail: guide button, remove
    ns.UI.wishText = ""
    ns.UI.wishSel = 999
    local d = ns.Views.wish()
    eq(d.buttons[1].enabled, true)
    d.buttons[2].onClick()
    eq(ns.Wish.Has(999), false)
    eq(ns.UI.wishSel, nil)
    -- a guide's bring list to Craftline
    ns.UI.tab, ns.UI.guideSel = "dungeons", "chromatic-breastplate"
    local g = ns.Views.dungeons()
    eq(g.buttons[3].enabled, true)
    g.buttons[3].onClick()
    has(setCalls[#setCalls].name, "Sideline: ")
    eq(#setCalls[#setCalls].items, 4)
    ns.UI.guideSel = nil
end)

test("wish list: slash command and shift-click into the box", function()
    local extra = fakeWorld()
    local ns, env = boot(extra)
    env.SlashCmdList.SIDELINE("merk 12345")
    eq(ns.Wish.Has(12345), true)
    eq(ns.UI.tab, "wish")
    has(STUB.lastPrint, "Merkliste")
    ns.UI.Show("wish")
    local box = ns.UI.frame.box
    box.HasFocus = function() return true end
    eq(ns.UI.InsertLink("|Hitem:4711::|h[x]|h"), true)
    eq(ns.UI.wishText, "|Hitem:4711::|h[x]|h")
    local v = ns.Views.wish()
    has(v.rows[1].text, "Merken")
    v.rows[1].onClick()
    eq(ns.Wish.Has(4711), true)
end)

test("do step: objectives close together stay one step", function()
    local ns = boot()
    local text = ns.GuideBuilder.Build({
        { questId = 590, name = "Nah", obj = { count = 2, parts = {
            { kind = "kill", name = "A", mobs = { "A" }, index = 1, point = { map = 1412, x = 50, y = 50 } },
            { kind = "click", name = "B", index = 2, point = { map = 1412, x = 50.2, y = 50.2 } },
        } } },
    }, nil, "Sideline C-000009", ns.L, { sequential = true })
    has(text, "    .complete 590,1\n    .complete 590,2\n")
    local n = 0
    for _ in text:gmatch(".isQuestNotComplete 590") do n = n + 1 end
    eq(n, 1)
end)

test("travel steps: aim at the zone, any smaller map in it counts", function()
    local extra = fakeWorld()
    -- 1446 zone with a cave 9001 in it; 1444 zone with a building 9002
    local maps = {
        [1446] = { name = "Tanaris", mapType = 3, parentMapID = 12 },
        [9001] = { name = "Höhle", mapType = 5, parentMapID = 1446 },
        [1444] = { name = "Feralas", mapType = 3, parentMapID = 12 },
        [9002] = { name = "Turm", mapType = 4, parentMapID = 9003 },
        [9003] = { name = "Ort", mapType = 5, parentMapID = 1444 },
    }
    extra.C_Map = extra.C_Map or {}
    extra.C_Map.GetMapInfo = function(m) return maps[m] end
    extra.C_Map.GetMapChildrenInfo = function(m)
        if m == 1444 then return { { mapID = 9003, mapType = 5 }, { mapID = 9002, mapType = 4 }, { mapID = 1446, mapType = 3 } } end
        return {}
    end
    local ns = boot(extra)
    local GB = ns.GuideBuilder
    eq(GB.ZoneLevel(9002), 1444); eq(GB.ZoneLevel(9001), 1446); eq(GB.ZoneLevel(1446), 1446)
    eq(GB.ZoneFamily(1444), "1444/9003/9002")
    local function q(id, map) return { questId = id, name = "Q" .. id, starter = { map = map, x = 50, y = 50 } } end
    local route = {
        { kind = "accept", quest = q(701, 1446), point = { map = 1446, x = 50, y = 50 } },
        -- into the cave of the same zone: no travel step
        { kind = "accept", quest = q(702, 9001), point = { map = 9001, x = 50, y = 50 } },
        -- into a building in another zone: travel to that zone
        { kind = "accept", quest = q(703, 9002), point = { map = 9002, x = 50, y = 50 } },
    }
    local text = GB.Build({ q(701, 1446), q(702, 9001), q(703, 9002) }, nil, "Sideline C-00000a", ns.L,
                          { route = route, start = { map = 1446, x = 1, y = 1 } })
    local _, walks = text:gsub("Reist nach", "")
    eq(walks, 1)
    has(text, "    .zone 1444 >>Reist nach |cFFfa9602Feralas|r\n    .zoneskip 1444/9003/9002\n")
end)

test("farm guide: vendor, mob drop, dungeon boss, world drop", function()
    local extra, result = fakeWorld()
    local lib = extra.LibQuestieDB
    -- 801 sold by Npc1 (Horde), 802 dropped by Npc3, 803 by Npc4 in a dungeon, 804 world drop, 805 nothing
    local drops = { [802] = { 3 }, [803] = { 5 }, [804] = {} }
    for i = 1, 20 do drops[804][i] = 100 + i end
    lib.Item.vendors = function(id) if id == 801 then return { 1, 2 } end end
    lib.Item.npcDrops = function(id) return drops[id] end
    lib.Item.questRewards = function() return nil end
    lib.Npc.friendlyToFaction = function(id) return id == 2 and "A" or "AH" end
    local spawns = lib.Npc.spawns
    lib.Npc.spawns = function(id) if id == 5 then return { [215] = { { 20, 20 } } } end return spawns(id) end
    extra.UnitFactionGroup = function() return "Horde" end
    -- Npc5's spot is on a dungeon map
    extra.C_Map.GetMapInfo = function(m) return { name = "Kloster", mapType = 4 } end
    local ns, env = boot(extra)
    ns.Refresh(true)
    -- the wish list knows vendors now
    local kind, text = ns.Farm.Summary(801)
    eq(kind, "vendor"); has(text, "Npc1")
    local s = ns.Farm.Sources(801)
    eq(#s.vendors, 1, "the Alliance vendor is left out")
    eq(ns.Farm.Sources(804).world, 20)
    eq(ns.Farm.Stop(805), nil)
    -- a boss in a dungeon: a note without an arrow
    local farmDungeon = ns.Farm.Stop(803)
    eq(farmDungeon.point, nil)
    has(farmDungeon.lines[1], ".collect 803,1 >>Kloster: Tötet |cRXP_ENEMY_Npc5|r und plündert |cRXP_LOOT_Item803|r")
    -- the rest in an open zone
    extra.C_Map.GetMapInfo = function(m) return { name = "Brachland", mapType = 3 } end
    local ok = ns.Farm.Start({ { id = 801, count = 2 }, { id = 802 }, { id = 804 }, { id = 805 } }, "Test")
    eq(ok, true)
    local text = result()
    has(text, "#name Sideline R-")
    has(text, ".collect 801,2 >>Kauft |cRXP_LOOT_Item801|r bei |cRXP_FRIENDLY_Npc1|r\n    .target Npc1")
    has(text, ".collect 802,1 >>Tötet |cRXP_ENEMY_Npc3|r. Plündert sie für |cRXP_LOOT_Item802|r\n    .mob Npc3")
    has(text, ".goto 1412,90.00,90.00")
    has(text, ".collect 804,1 >>|cRXP_LOOT_Item804|r ist ein Weltdrop")
    has(STUB.lastPrint, "Farm-Guide gestartet: 3 Stationen")
    eq(env.SidelineAPI.version, 1)
    eq(env.SidelineAPI.Ready(), true)
end)

print(string.format("%d passed, %d failed", passed, failures))
return failures
