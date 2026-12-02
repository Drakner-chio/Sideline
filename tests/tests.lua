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
    local allowed = { SidelineDB = true, SidelineCharDB = true, SLASH_SIDELINE1 = true }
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
    local text = ns.GuideBuilder.Build(picks, { group = "RestedXP Forever Guide (H)", name = "6-12 Mulgore" }, 3, ns.L)
    has(text, "#name Sideline 3\n")
    has(text, "#version 3\n")
    has(text, "#group Sideline\n")
    has(text, "#next RestedXP Forever Guide (H)\\6-12 Mulgore\n")
    has(text, ".goto 1412,46.05,75.30\n    .accept 11 >>Nimm Wolf > [Pelze] an")
    has(text, ">>Erledige Wolf > [Pelze]\n    .isQuestComplete 11")
    has(text, ".goto 1412,47.00,76.00\n    .turnin 11")
    has(text, ".turnin 12 >>Gib Brief ab")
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
local function fakeWorld()
    local registered, loaded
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
        [200] = q(5, 2, { name = "Near" }),
        [201] = q(6, 3, { name = "Far" }),
        [202] = q(5, 2, { specialFlags = 1 }),    -- repeatable
        [203] = q(5, 4, { name = "Too far" }),
        [204] = q(5, 2, { requiredRaces = 1 }),   -- other race
        [205] = q(5, 5, { startedBy = { nil, nil, { 999 } } }), -- item start
    }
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
    local lib = {
        Quest = Quest,
        Npc = { spawns = function(id) return npcs[id] end },
        Object = { spawns = function() return nil end },
        RequireContract = function(v) return v <= 5, "too old" end,
        Enum = { raceMaskById = { [2] = 2 }, classKeys = { WARRIOR = 1 } },
        Support = { Get = function(name)
            if name == "ZoneDB" then
                return { private = { areaIdToUiMapId = "return {[215] = 1412}", areaIdToUiMapIdOverride = "return {}" } }
            elseif name == "QuestXP" then
                return { db = { [100] = { 5, 300 }, [200] = { 5, 450 }, [201] = { 6, 2000 }, [202] = { 5, 300 },
                    [203] = { 5, 900 }, [204] = { 5, 900 }, [205] = { 5, 900 } } }
            end
        end },
    }
    local vec = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
    local extra = {
        RXP = RXP,
        RXPGuides = { RegisterGuide = function(text) registered = text end },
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
            IsQuestFlaggedCompleted = function() return false end,
            GetLogIndexForQuestID = function() return nil end,
            GetTitleForQuestID = function() return nil end,
        },
    }
    return extra, function() return registered, loaded end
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
    has(text, ".isQuestComplete 201")
    has(text, ".goto 1412,90.00,90.00")
    has(text, "#next RestedXP Forever Guide (H)\\6-12 Mulgore")
    eq(loaded.group, "Sideline")
    eq(loaded.name, "Sideline 1")
    has(text, "#name Sideline 1\n")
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

print(string.format("%d passed, %d failed", passed, failures))
return failures
