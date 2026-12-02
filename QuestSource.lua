local _, ns = ...

-- Quest data from the standalone QuestieDB addon through its public API
-- (global LibQuestieDB, docs/api.md). QuestieDB ships data only, so the
-- availability rules (Availability.lua) and the XP reduction (XPMath.lua) are
-- Sideline's own. Read-only: Sideline registers no Corrections.
local QuestSource = {}
ns.QuestSource = QuestSource

-- Contract 4: raceMaskById (3) and classKeys (4) are needed.
QuestSource.CONTRACT = 4
QuestSource.MAX_POINTS = 6 -- starter spawn points kept per quest

local lib, xpDB, areaToMap
local index, indexIds, indexPos

function QuestSource._Reset()
    lib, xpDB, areaToMap = nil, nil, nil
    index, indexIds, indexPos = nil, nil, nil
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
    local override = decode(private.areaIdToUiMapIdOverride)
    if override then
        for area, ui in pairs(override) do map[area] = ui end
    end
    local questXP = support and ns.Call(support.Get, "QuestXP")
    xpDB = type(questXP) == "table" and type(questXP.db) == "table" and questXP.db or {}
    areaToMap = map
    lib = L
    QuestSource.problem = nil
    return true
end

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
                    if instance then
                        points[#points + 1] = { map = map, x = x, y = y, instance = instance, wx = wx, wy = wy }
                    end
                end
            end
        end
    end
end

local function giverPoints(givers)
    local points = {}
    if type(givers) ~= "table" then return points end
    for _, npc in ipairs(givers[1] or {}) do addPoints(points, ns.Call(lib.Npc.spawns, npc)) end
    local objects = lib.Object
    if objects then
        for _, obj in ipairs(givers[2] or {}) do addPoints(points, ns.Call(objects.spawns, obj)) end
    end
    return points
end

-- Builds the static quest-giver index in slices (call until it returns true).
-- Quests started by items or without known spawns are left out.
function QuestSource.BuildIndex(budget)
    if index then return true end
    if not QuestSource.Ready() then return false end
    if not indexIds then
        indexIds = ns.Call(lib.Quest.GetAllIds) or {}
        indexPos, QuestSource.partial = 0, {}
    end
    local stop = math.min(#indexIds, indexPos + (budget or 250))
    for i = indexPos + 1, stop do
        local id = indexIds[i]
        local points = giverPoints(ns.Call(lib.Quest.startedBy, id))
        if #points > 0 then
            QuestSource.partial[#QuestSource.partial + 1] = { id = id, points = points }
        end
    end
    indexPos = stop
    if indexPos >= #indexIds then
        index, QuestSource.partial = QuestSource.partial, nil
        return true
    end
    return false
end

function QuestSource.IndexReady() return index ~= nil end

local function nearest(points, from)
    local best, bestD
    for _, pt in ipairs(points) do
        local d = ns.Geo.Distance(from, pt)
        if d and (not bestD or d < bestD) then best, bestD = pt, d end
    end
    return best, bestD
end

local function readFields(id)
    local fields = ns.Availability.FIELDS
    local values = ns.Call(lib.Quest.GetAll, id, fields)
    if type(values) ~= "table" then return nil end
    local q = {}
    for i, key in ipairs(fields) do q[key] = values[i] end
    return q
end

function QuestSource.QuestLevel(id)
    if not QuestSource.Ready() then return nil end
    local level = ns.Num(ns.Call(lib.Quest.questLevel, id))
    if level and level > 0 then return level end
    return nil
end

local function questName(id)
    local cql = _G.C_QuestLog
    local title = ns.Plain(cql and ns.Call(cql.GetTitleForQuestID, id))
    if type(title) == "string" and title ~= "" then return title end
    local name = ns.Call(lib.Quest.name, id)
    return type(name) == "string" and name or ("#" .. id)
end

-- Player facts for Availability.Check, using QuestieDB's own mask tables.
function QuestSource.PlayerInfo(level)
    local enum = lib.Enum or {}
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
function QuestSource.Candidates(guideQuestIds, player, level, maxLevel)
    if not (index and player and level) then return {} end
    local who = QuestSource.PlayerInfo(level)
    if not (who.raceMask and who.classMask) then return {} end
    local maxDistance = ns.Opt("maxDistance")
    local list = {}
    for _, entry in ipairs(index) do
        local id = entry.id
        if not (guideQuestIds and guideQuestIds[id]) then
            local starter, dist = nearest(entry.points, player)
            if starter and dist <= maxDistance then
                local q = readFields(id)
                if q and ns.Availability.Check(id, q, who) then
                    local base = xpDB[id]
                    local xp = type(base) == "table"
                        and ns.XP.QuestReward(base[2], base[1], level, maxLevel) or 0
                    if xp > 0 then
                        local finisher = nearest(giverPoints(ns.Call(lib.Quest.finishedBy, id)), starter)
                        list[#list + 1] = {
                            questId = id,
                            name = questName(id),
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
