local _, ns = ...

-- Turn-in run: every finished quest in the log, in a route, with travel.
-- Quests that are only missing items that lie in the bank count too – the
-- route then goes to a banker first (".collect" until they're in the bags).
local TurnIn = {}
ns.TurnIn = TurnIn

TurnIn.MAX_COLLECT = 8     -- items per bank step (lines in the step)

local function lib() return _G.LibQuestieDB end

-- quest ids in the log (no headers, no hidden ones)
function TurnIn.LogQuests()
    local q = _G.C_QuestLog
    local out = {}
    if not q then return out end
    local n = ns.Num(ns.Call(q.GetNumQuestLogEntries)) or 0
    for i = 1, n do
        local info = ns.Call(q.GetInfo, i)
        if type(info) == "table" and not ns.IsTrue(info.isHeader) and not ns.IsTrue(info.isHidden) then
            local id = ns.Num(info.questID)
            if id and id > 0 then out[#out + 1] = id end
        end
    end
    return out
end

local function isComplete(id)
    local q = _G.C_QuestLog
    if q and ns.IsTrue(ns.Call(q.IsFailed, id)) then return false end
    return q and ns.IsTrue(ns.Call(q.IsComplete, id)) or false
end

-- the game's objectives that aren't items are all done?
local function othersDone(id)
    local q = _G.C_QuestLog
    local objs = q and ns.Call(q.GetQuestObjectives, id)
    if type(objs) ~= "table" then return false end
    for _, o in ipairs(objs) do
        if type(o) == "table" and o.type ~= "item" and not ns.IsTrue(o.finished) then return false end
    end
    return true
end

-- items still missing in the bags that the bank has: { {item, count} } or nil
local function fromBank(id)
    local L = lib()
    local obj = L and ns.Call(L.Quest.objectives, id)
    local items = type(obj) == "table" and obj[3]
    if type(items) ~= "table" or #items == 0 or not othersDone(id) then return nil end
    local take = {}
    for _, o in ipairs(items) do
        local item, need = type(o) == "table" and ns.Num(o[1]), type(o) == "table" and (ns.Num(o[3]) or 1)
        if item then
            local bags, bank = ns.Needs.Where(item)
            if bags < need then
                if bags + bank < need then return nil end   -- not even with the bank
                take[#take + 1] = { item = item, count = need }
            end
        end
    end
    return #take > 0 and take or nil
end

--[[ What can be turned in:
{ ready = {ids}, bank = { [id] = { {item, count} } }, list = {ids: ready, then from the bank} } ]]
function TurnIn.Collect()
    local r = { ready = {}, bank = {}, list = {}, bankCount = 0 }
    for _, id in ipairs(TurnIn.LogQuests()) do
        if isComplete(id) then
            r.ready[#r.ready + 1] = id
            r.list[#r.list + 1] = id
        else
            local take = fromBank(id)
            if take then
                r.bank[id] = take
                r.bankCount = r.bankCount + 1
                r.list[#r.list + 1] = id
            end
        end
    end
    return r
end

---------------------------------------------------------------------------
-- bankers friendly to me (QuestieDB: NPC flag BANKER), found once
---------------------------------------------------------------------------
local bankers

function TurnIn.Bankers()
    if bankers then return bankers end
    local L = lib()
    if not (L and L.Npc and ns.QuestSource.Ready()) then return {} end
    local flag = L.Enum and L.Enum.npcFlags and L.Enum.npcFlags.BANKER or 131072
    local mine = ns.Plain(ns.Call(_G.UnitFactionGroup, "player")) == "Alliance" and "A" or "H"
    local out = {}
    for _, id in ipairs(ns.Call(L.Npc.GetAllIds) or {}) do
        local flags = ns.Num(ns.Call(L.Npc.npcFlags, id))
        if flags and ns.Availability.HasBit(flags, flag) then
            local friend = tostring(ns.Call(L.Npc.friendlyToFaction, id) or "")
            if friend:find(mine, 1, true) then
                local name = ns.Call(L.Npc.name, id)
                for _, pt in ipairs(ns.QuestSource.NpcPoints(id)) do
                    local p = { kind = "npc", id = id, name = name }
                    for k, v in pairs(pt) do p[k] = v end
                    out[#out + 1] = p
                end
            end
        end
    end
    bankers = out
    return out
end

function TurnIn.NearestBanker(from)
    local best, bestD
    for _, b in ipairs(TurnIn.Bankers()) do
        local d = from and ns.Geo.Distance(from, b)
        if d and (not bestD or d < bestD) then best, bestD = b, d end
    end
    -- other continent: any banker, the route plans the way
    return best or TurnIn.Bankers()[1]
end

function TurnIn._Reset() bankers = nil end

return TurnIn
