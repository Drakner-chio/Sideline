local _, ns = ...

-- Quest data from the standalone QuestieDB addon through its public API
-- (global LibQuestieDB, docs/api.md). QuestieDB ships data only, so the
-- availability rules (Availability.lua) and the XP reduction (XPMath.lua) are
-- Sideline's own. Read-only: Sideline registers no Corrections.
local QuestSource = {}
ns.QuestSource = QuestSource

-- Contract 4: raceMaskById (3) and classKeys (4) are needed.
QuestSource.CONTRACT = 4
QuestSource.MAX_POINTS = 6 -- spawn points kept per quest giver list

local INDEX_FIELDS = { "startedBy", "preQuestSingle", "preQuestGroup", "zoneOrSort", "nextQuestInChain", "questLevel",
                       "objectives", "sourceItemId", "requiredSourceItems" }

local lib, xpDB, areaToMap, mapToArea
local index, byId, successors       -- index: entries with starter points; byId: every quest
local itemStarts                    -- [itemId] = quest it starts (from the quests' startedBy)
local itemNeeds                     -- [itemId] = { quests that need it } (objectives, given or required items)
local building                      -- state while the index is built
local givers = {}                    -- cache [id .. "s"/"f"] = points
local names                          -- lower-case names for the search

function QuestSource._Reset()
    lib, xpDB, areaToMap, mapToArea = nil, nil, nil, nil
    index, byId, successors, building, names, itemStarts, itemNeeds = nil, nil, nil, nil, nil, nil, nil
    givers = {}
    QuestSource.problem = nil
end

local function decode(str)
    if type(str) ~= "string" then return nil end
    local chunk = loadstring(str)
    local t = chunk and ns.Call(chunk)
    return type(t) == "table" and t or nil
end

-- Returns true when QuestieDB is usable; otherwise sets QuestSource.problem.
function QuestSource.Ready()
    if lib then return true end
    local L = _G.LibQuestieDB
    if type(L) ~= "table" or type(L.Quest) ~= "table" or type(L.Npc) ~= "table" then
        QuestSource.problem = "missing"
        return false
    end
    if type(L.RequireContract) ~= "function" or not ns.IsTrue(ns.Call(L.RequireContract, QuestSource.CONTRACT)) then
        QuestSource.problem = "contract"
        return false
    end
    local support = type(L.Support) == "table" and L.Support
    local zones = support and ns.Call(support.Get, "ZoneDB")
    local private = type(zones) == "table" and zones.private
    local map = private and decode(private.areaIdToUiMapId)
    if not map then
        QuestSource.problem = "zones"
        return false
    end
    for area, ui in pairs(decode(private.areaIdToUiMapIdOverride) or {}) do map[area] = ui end
    local back = decode(private.uiMapIdToAreaId) or {}
    for ui, area in pairs(decode(private.uiMapIdToAreaIdOverride) or {}) do back[ui] = area end
    local questXP = support and ns.Call(support.Get, "QuestXP")
    xpDB = type(questXP) == "table" and type(questXP.db) == "table" and questXP.db or {}
    areaToMap, mapToArea = map, back
    lib = L
    QuestSource.problem = nil
    return true
end

function QuestSource.UiMapFor(areaId) return areaToMap and areaToMap[areaId] end
function QuestSource.AreaFor(uiMap) return mapToArea and mapToArea[uiMap] end

-- spawnlist {[areaId] = {{x, y, phase?}, ...}} -> points with world positions
local function addPoints(points, spawns)
    if type(spawns) ~= "table" then return end
    for areaId, list in pairs(spawns) do
        local map = areaToMap[areaId]
        if map and type(list) == "table" then
            for _, s in ipairs(list) do
                if #points >= QuestSource.MAX_POINTS then return end
                local x, y = s[1], s[2]
                if type(x) == "number" and type(y) == "number" and x >= 0 and y >= 0 then
                    local instance, wx, wy = ns.Geo.World(map, x, y)
                    points[#points + 1] = { map = map, x = x, y = y, instance = instance, wx = wx, wy = wy }
                end
            end
        end
    end
end

-- givers = { [1] = npc ids, [2] = object ids, [3] = item ids }
local function giverPoints(list)
    local points = {}
    if type(list) ~= "table" then return points end
    for _, npc in ipairs(list[1] or {}) do addPoints(points, ns.Call(lib.Npc.spawns, npc)) end
    local objects = lib.Object
    if objects then
        for _, obj in ipairs(list[2] or {}) do addPoints(points, ns.Call(objects.spawns, obj)) end
    end
    return points
end

-- Start (which = "s") or turn-in (which = "f") points of a quest, cached.
function QuestSource.Givers(id, which)
    if not QuestSource.Ready() then return {} end
    local key = id .. (which or "s")
    if not givers[key] then
        local field = which == "f" and lib.Quest.finishedBy or lib.Quest.startedBy
        givers[key] = giverPoints(ns.Call(field, id))
    end
    return givers[key]
end

local function readAll(id, keys)
    local values = ns.Call(lib.Quest.GetAll, id, keys)
    if type(values) ~= "table" then return nil end
    local q = {}
    for i, key in ipairs(keys) do q[key] = values[i] end
    return q
end

-- Builds the quest index in slices (call until it returns true): every
-- quest's prerequisites, zone and quest givers, plus who follows whom.
function QuestSource.BuildIndex(budget)
    if index then return true end
    if not QuestSource.Ready() then return false end
    if not building then
        building = { ids = ns.Call(lib.Quest.GetAllIds) or {}, pos = 0, list = {}, byId = {}, succ = {}, items = {}, needs = {} }
    end
    local b = building
    local stop = math.min(#b.ids, b.pos + (budget or 250))
    for i = b.pos + 1, stop do
        local id = b.ids[i]
        local q = readAll(id, INDEX_FIELDS)
        if q then
            local entry = {
                id = id, zone = q.zoneOrSort, level = q.questLevel,
                single = q.preQuestSingle, group = q.preQuestGroup,
                next = (q.nextQuestInChain or 0) ~= 0 and q.nextQuestInChain or nil,
            }
            local points = giverPoints(q.startedBy)
            if type(q.startedBy) == "table" then
                for _, item in ipairs(q.startedBy[3] or {}) do b.items[item] = b.items[item] or id end
            end
            -- items the quest needs: to collect, handed over at the start, needed to start it
            local function need(item)
                if type(item) == "number" and item > 0 then
                    local list = b.needs[item]
                    if not list then list = {}; b.needs[item] = list end
                    if list[#list] ~= id then list[#list + 1] = id end
                end
            end
            local obj = q.objectives
            if type(obj) == "table" then
                for _, o in ipairs(type(obj[3]) == "table" and obj[3] or {}) do need(type(o) == "table" and o[1]) end
                for _, o in ipairs(type(obj[6]) == "table" and obj[6] or {}) do need(type(o) == "table" and o[3]) end
            end
            need(q.sourceItemId)
            for _, item in ipairs(type(q.requiredSourceItems) == "table" and q.requiredSourceItems or {}) do need(item) end
            givers[id .. "s"] = points
            entry.points = points
            b.byId[id] = entry
            if #points > 0 then b.list[#b.list + 1] = entry end
            for _, pre in ipairs(q.preQuestSingle or {}) do
                b.succ[pre] = b.succ[pre] or {}
                table.insert(b.succ[pre], id)
            end
            for _, pre in ipairs(q.preQuestGroup or {}) do
                b.succ[pre] = b.succ[pre] or {}
                table.insert(b.succ[pre], id)
            end
        end
    end
    b.pos = stop
    if b.pos >= #b.ids then
        index, byId, successors, itemStarts, itemNeeds = b.list, b.byId, b.succ, b.items, b.needs
        building = nil
        return true
    end
    return false
end

function QuestSource.IndexReady() return index ~= nil end
function QuestSource.Entry(id) return byId and byId[id] end
function QuestSource.Successors(id) return successors and successors[id] or {} end
function QuestSource.Entries() return byId or {} end

local function nearest(points, from)
    local best, bestD
    for _, pt in ipairs(points) do
        local d = ns.Geo.Distance(from, pt)
        if d and (not bestD or d < bestD) then best, bestD = pt, d end
    end
    return best, bestD
end
QuestSource.Nearest = nearest

-- What a quest wants done: its objective text, how many objectives (for
-- RestedXP's .complete lines), and where the targets are (nearest to `near`):
-- { text = "…", count = n, targets = { { name, point } } }
local function nameOf(db, id)
    local n = db and ns.Call(db.name, id)
    return type(n) == "string" and n or nil
end

local function spawnPoints(db, id)
    local pts = {}
    if db then addPoints(pts, ns.Call(db.spawns, id)) end
    return pts
end

function QuestSource.Objectives(id, near)
    if not QuestSource.Ready() then return nil end
    local q = readAll(id, { "objectives", "objectivesText" })
    if not q then return nil end
    local obj = type(q.objectives) == "table" and q.objectives or {}
    local function list(i) return type(obj[i]) == "table" and obj[i] or {} end
    -- parts: one per objective, for RestedXP-style lines ("Kill X. Loot them for Y")
    local targets, goals, parts = {}, {}, {}
    -- each part also gets its objective number (for .complete) and its spot,
    -- so far-apart objectives can become steps of their own
    local index = 0
    local function target(name, points, where)
        if not name then return nil end
        local pt = near and nearest(points, near) or points[1]
        targets[#targets + 1] = { name = where or name, point = pt }
        return pt
    end
    -- short goal: "9× Hauer der Bloodscalp"
    local function goal(name, n)
        if not name then return end
        n = ns.Num(n)
        goals[#goals + 1] = (n and n > 1) and (n .. "\195\151 " .. name) or name
    end
    local Npc, Obj, Item = lib.Npc, lib.Object, lib.Item
    for _, o in ipairs(list(1)) do
        if type(o) == "table" then
            index = index + 1
            local n = nameOf(Npc, o[1])
            local pt = target(n, spawnPoints(Npc, o[1]))
            goal(n, o[3])
            if n then parts[#parts + 1] = { kind = "kill", name = n, count = ns.Num(o[3]), mobs = { n }, index = index, point = pt } end
        end
    end
    for _, o in ipairs(list(2)) do
        if type(o) == "table" then
            index = index + 1
            local n = nameOf(Obj, o[1])
            local pt = target(n, spawnPoints(Obj, o[1]))
            goal(n, o[3])
            if n then parts[#parts + 1] = { kind = "click", name = n, count = ns.Num(o[3]), index = index, point = pt } end
        end
    end
    for _, o in ipairs(list(3)) do
        if type(o) == "table" then index = index + 1 end
        if type(o) == "table" and Item then
            -- where the item comes from: mobs that drop it, objects that hold it
            local pts, sources, mobs, objs = {}, {}, {}, {}
            for i, npc in ipairs(ns.Call(Item.npcDrops, o[1]) or {}) do
                if i > 4 then break end
                for _, p in ipairs(spawnPoints(Npc, npc)) do pts[#pts + 1] = p end
                local n = nameOf(Npc, npc)
                sources[#sources + 1] = n
                mobs[#mobs + 1] = n
            end
            for i, ob in ipairs(ns.Call(Item.objectDrops, o[1]) or {}) do
                if i > 4 then break end
                for _, p in ipairs(spawnPoints(Obj, ob)) do pts[#pts + 1] = p end
                local n = nameOf(Obj, ob)
                sources[#sources + 1] = n
                objs[#objs + 1] = n
            end
            local itemName = nameOf(Item, o[1])
            local where = #sources > 0 and table.concat(sources, ", ", 1, math.min(#sources, 2)) or nil
            local pt = target(itemName, pts, where)
            if itemName then
                parts[#parts + 1] = {
                    kind = #mobs > 0 and "loot" or #objs > 0 and "pick" or "collect",
                    name = itemName, count = ns.Num(o[3]), item = o[1],
                    sources = #mobs > 0 and mobs or objs, mobs = mobs,
                    index = index, point = pt,
                }
            end
            goal(itemName, o[3])
        end
    end
    if type(obj[4]) == "table" then index = index + 1 end
    for _, o in ipairs(list(5)) do
        if type(o) == "table" then
            index = index + 1
            local n = nameOf(Npc, o[2])
            local pt = target(n, spawnPoints(Npc, o[2]))
            goal(n)
            if n then parts[#parts + 1] = { kind = "kill", name = n, mobs = { n }, index = index, point = pt } end
        end
    end
    local count = #list(1) + #list(2) + #list(3) + (type(obj[4]) == "table" and 1 or 0) + #list(5) + #list(6)
    local text = type(q.objectivesText) == "table" and table.concat(q.objectivesText, " ") or nil
    return { text = text, count = count, targets = targets, goals = goals, parts = parts }
end

-- where an NPC stands: { {map, x, y, instance, wx, wy} }
function QuestSource.NpcPoints(id)
    if not QuestSource.Ready() then return {} end
    return spawnPoints(lib.Npc, id)
end

-- Who starts (which = "s") or ends ("f") a quest, as one spot to go to:
-- { map, x, y, …, kind = "npc"|"object"|"item", id, name }. deterministic:
-- the same giver on every client (lowest id; for group guides), otherwise
-- the nearest one to `from`.
local KIND_ORDER = { npc = 1, object = 2, item = 3 }
function QuestSource.PickGiver(id, which, from, deterministic)
    if not QuestSource.Ready() then return nil end
    local field = which == "f" and lib.Quest.finishedBy or lib.Quest.startedBy
    local list = ns.Call(field, id)
    if type(list) ~= "table" then return nil end
    local cands = {}
    local function add(kind, db, eid)
        if type(eid) ~= "number" then return end
        local pts = kind ~= "item" and spawnPoints(db, eid) or {}
        cands[#cands + 1] = { kind = kind, id = eid, name = nameOf(db, eid), points = pts }
    end
    for _, n in ipairs(list[1] or {}) do add("npc", lib.Npc, n) end
    for _, o in ipairs(list[2] or {}) do add("object", lib.Object, o) end
    if which ~= "f" then for _, it in ipairs(list[3] or {}) do add("item", lib.Item, it) end end
    if #cands == 0 then return nil end
    table.sort(cands, function(a, b)
        if a.kind ~= b.kind then return KIND_ORDER[a.kind] < KIND_ORDER[b.kind] end
        return a.id < b.id
    end)
    local best, bestPt, bestD
    for _, c in ipairs(cands) do
        if #c.points > 0 then
            local pt, d = nil, nil
            if from then pt, d = nearest(c.points, from) end
            pt = pt or c.points[1]
            if deterministic then best, bestPt = c, pt; break end
            if not best or (d and (not bestD or d < bestD)) then best, bestPt, bestD = c, pt, d end
        end
    end
    if not best then
        -- only an item (or nothing with a place): no spot, but who it is
        local c = cands[1]
        return { kind = c.kind, id = c.id, name = c.name }
    end
    local out = { kind = best.kind, id = best.id, name = best.name }
    for k, v in pairs(bestPt) do out[k] = v end
    return out
end

-- Fields for Availability.Check
function QuestSource.Fields(id)
    if not QuestSource.Ready() then return nil end
    return readAll(id, ns.Availability.FIELDS)
end

function QuestSource.QuestLevel(id)
    if not QuestSource.Ready() then return nil end
    local level = ns.Num(ns.Call(lib.Quest.questLevel, id))
    if level and level > 0 then return level end
    return nil
end

function QuestSource.Exists(id)
    return QuestSource.Ready() and ns.IsTrue(ns.Call(lib.Quest.Exists, id))
end

function QuestSource.Name(id)
    local cql = _G.C_QuestLog
    local title = ns.Plain(cql and ns.Call(cql.GetTitleForQuestID, id))
    if type(title) == "string" and title ~= "" then return title end
    local name = lib and ns.Call(lib.Quest.name, id)
    return type(name) == "string" and name or ("#" .. id)
end

-- XP at the player's level (0 when unknown)
function QuestSource.XP(id, level, maxLevel)
    local base = xpDB and xpDB[id]
    if type(base) ~= "table" then return 0 end
    return ns.XP.QuestReward(base[2], base[1], level, maxLevel)
end

-- Player facts for Availability.Check, using QuestieDB's own mask tables.
function QuestSource.PlayerInfo(level)
    local enum = lib and lib.Enum or {}
    local _, _, raceId = ns.Call(_G.UnitRace, "player")
    local _, classFile = ns.Call(_G.UnitClass, "player")
    raceId, classFile = ns.Num(raceId), ns.Plain(classFile)
    local cql = _G.C_QuestLog
    return {
        level = level,
        raceMask = raceId and enum.raceMaskById and enum.raceMaskById[raceId],
        classMask = classFile and enum.classKeys and enum.classKeys[classFile],
        maxLevelAbove = ns.Opt("maxLevelAbove"),
        done = function(qid) return ns.IsTrue(cql and ns.Call(cql.IsQuestFlaggedCompleted, qid)) end,
        active = function(qid)
            local idx = ns.Num(cql and ns.Call(cql.GetLogIndexForQuestID, qid))
            return idx ~= nil and idx > 0
        end,
    }
end

-- Candidates for the Planner near the player.
function QuestSource.Candidates(guideQuestIds, player, level, maxLevel, who)
    if not (index and player and level) then return {} end
    who = who or QuestSource.PlayerInfo(level)
    if not (who.raceMask and who.classMask) then return {} end
    local maxDistance = ns.Opt("maxDistance")
    local list = {}
    for _, entry in ipairs(index) do
        local id = entry.id
        if not (guideQuestIds and guideQuestIds[id]) then
            local starter, dist = nearest(entry.points, player)
            if starter and dist <= maxDistance then
                local q = QuestSource.Fields(id)
                if q and ns.Availability.Check(id, q, who) then
                    local xp = QuestSource.XP(id, level, maxLevel)
                    if xp > 0 then
                        local finisher = nearest(QuestSource.Givers(id, "f"), starter)
                        list[#list + 1] = {
                            questId = id,
                            name = QuestSource.Name(id),
                            level = q.questLevel,
                            xp = xp,
                            starter = starter,
                            finisher = finisher or starter,
                            dist = dist,
                        }
                    end
                end
            end
        end
    end
    return list
end

-- Search by id or part of the name (case-insensitive). Names are read once.
function QuestSource.Search(text, limit)
    if not (QuestSource.Ready() and type(text) == "string") then return {} end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return {} end
    limit = limit or 30
    local id = tonumber(text)
    local out = {}
    if id and QuestSource.Exists(id) then out[1] = id end
    if id then return out end
    if not names then
        names = {}
        for _, qid in ipairs(ns.Call(lib.Quest.GetAllIds) or {}) do
            local name = ns.Call(lib.Quest.name, qid)
            if type(name) == "string" then names[#names + 1] = { id = qid, low = name:lower() } end
        end
    end
    local needle = text:lower()
    for _, n in ipairs(names) do
        if n.low:find(needle, 1, true) then
            out[#out + 1] = n.id
            if #out >= limit then break end
        end
    end
    return out
end

-- What QuestieDB knows about an item: quests that need it or that it starts.
-- An item can be a starter only on the quest's side (startedBy), so both count.
function QuestSource.Item(itemId)
    if not QuestSource.Ready() then return nil end
    local related, start, class
    if lib.Item then
        related = ns.Call(lib.Item.relatedQuests, itemId)
        start = ns.Num(ns.Call(lib.Item.startQuest, itemId))
        class = ns.Num(ns.Call(lib.Item.class, itemId))
    end
    if (not start or start == 0) and itemStarts then start = itemStarts[itemId] end
    -- quests that need it, from both sides: the item's list and the quests' objectives
    local all, seen = {}, {}
    for _, q in ipairs(type(related) == "table" and related or {}) do
        if not seen[q] then seen[q] = true; all[#all + 1] = q end
    end
    for _, q in ipairs(itemNeeds and itemNeeds[itemId] or {}) do
        if not seen[q] then seen[q] = true; all[#all + 1] = q end
    end
    if #all == 0 and (not start or start == 0) and class ~= 12 then return nil end
    return {
        related = all,
        start = (start and start ~= 0) and start or nil,
        questItem = class == 12,
    }
end
