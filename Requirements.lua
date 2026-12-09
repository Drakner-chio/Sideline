local _, ns = ...

-- Who gives a quest, who takes it back, and what it asks of you: level,
-- class, race, earlier quests, reputation, profession, items. For the chain
-- diagram (second line in the box, everything in the tooltip).
local Req = {}
ns.Requirements = Req

local function lib() return _G.LibQuestieDB end

local function zoneName(map)
    local info = map and _G.C_Map and ns.Call(_G.C_Map.GetMapInfo, map)
    local name = type(info) == "table" and ns.Plain(info.name)
    return type(name) == "string" and name ~= "" and name or nil
end

-- "Kommandant Gor'shak (Schwarzfelstiefen)"
local function who(g)
    if not (g and g.name) then return nil end
    local zone = zoneName(g.map)
    if g.kind == "item" then
        return string.format(ns.L.REQ_FROM_ITEM, tostring(g.name))
    end
    return zone and (tostring(g.name) .. " (" .. zone .. ")") or tostring(g.name)
end

-- names for the bits of a class or race mask (only if it doesn't mean "everyone")
local function maskNames(mask, kind)
    local m = ns.Num(mask)
    if not m or m <= 0 then return nil end
    local out, total = {}, 0
    for id = 1, (kind == "class" and 11 or 11) do
        local name
        if kind == "class" then
            name = ns.Plain(ns.Call(_G.GetClassInfo, id))
        else
            local info = _G.C_CreatureInfo and ns.Call(_G.C_CreatureInfo.GetRaceInfo, id)
            name = type(info) == "table" and ns.Plain(info.raceName) or nil
        end
        if type(name) == "string" and name ~= "" then
            total = total + 1
            if ns.Availability.HasBit(m, 2 ^ (id - 1)) then out[#out + 1] = name end
        end
    end
    -- all of them (or a whole faction for races, which the quest giver decides anyway)
    if #out == 0 or #out == total or (kind == "race" and #out >= 4) then return nil end
    return table.concat(out, ", ")
end

local function factionName(id)
    local R = _G.C_Reputation
    local data = R and R.GetFactionDataByID and ns.Call(R.GetFactionDataByID, id)
    local name = type(data) == "table" and ns.Plain(data.name)
    if not name then name = ns.Plain(ns.Call(_G.GetFactionInfoByID, id)) end
    return type(name) == "string" and name ~= "" and name or ("#" .. id)
end

local function skillName(id)
    local E = lib() and lib().Enum
    for key, v in pairs(E and E.professionKeys or {}) do
        if v == id and type(key) == "string" then
            return (key:sub(1, 1) .. key:sub(2):lower():gsub("_", " "))
        end
    end
    return "#" .. tostring(id)
end

local function pair(v)
    if type(v) ~= "table" then return nil end
    return ns.Num(v[1]), ns.Num(v[2])
end

--[[ Everything about a quest for the diagram:
{ giver = "Name (Zone)", finisher = "Name (Zone)" or nil (same as giver),
  lines = { "Stufe 54", "Nur Krieger", "Vorher: …", … },
  hurdle = short text of the first requirement I don't meet, or nil } ]]
function Req.Info(id)
    local QS, L = ns.QuestSource, ns.L
    local out = { lines = {} }
    if not (QS and QS.Ready()) then return out end
    local me = ns.Geo.Player()
    local g = QS.PickGiver(id, "s", me, false)
    local f = QS.PickGiver(id, "f", me, false)
    out.giver = who(g)
    local fin = who(f)
    if fin and fin ~= out.giver then out.finisher = fin end

    local q = QS.Fields(id) or {}
    local p = QS.PlayerInfo(ns.Num(ns.Call(_G.UnitLevel, "player")) or 1)
    -- short = false: red in the tooltip, but not in the box (a missing earlier
    -- quest is what "locked" already says)
    local function add(text, unmet, short)
        out.lines[#out.lines + 1] = unmet and ("|cffff6b6b" .. text .. "|r") or text
        if unmet and not out.hurdle and short ~= false then out.hurdle = short or text end
    end

    local need = ns.Num(q.requiredLevel)
    if need and need > 0 then
        add(string.format(L.REQ_LEVEL, need), p.level and p.level < need, string.format(L.REQ_FROM_LEVEL, need))
    end
    local maxL = ns.Num(q.requiredMaxLevel)
    if maxL and maxL > 0 then add(string.format(L.REQ_MAX_LEVEL, maxL), p.level and p.level > maxL) end
    local classes = maskNames(q.requiredClasses, "class")
    if classes then
        add(string.format(L.REQ_ONLY, classes),
            p.classMask and not ns.Availability.HasBit(ns.Num(q.requiredClasses), p.classMask))
    end
    local races = maskNames(q.requiredRaces, "race")
    if races then
        add(string.format(L.REQ_ONLY, races),
            p.raceMask and not ns.Availability.HasBit(ns.Num(q.requiredRaces), p.raceMask))
    end

    -- earlier quests: all of the group, one of the single list
    local function names(list)
        local n = {}
        for _, pid in ipairs(list) do n[#n + 1] = ns.QuestLabel(pid) end
        return table.concat(n, ", ")
    end
    local function missing(list, all)
        local miss = 0
        for _, pid in ipairs(list) do if not p.done(pid) then miss = miss + 1 end end
        return all and miss > 0 or (not all and miss == #list)
    end
    if type(q.preQuestGroup) == "table" and #q.preQuestGroup > 0 then
        add(string.format(L.REQ_PRE_ALL, names(q.preQuestGroup)), missing(q.preQuestGroup, true), false)
    end
    if type(q.preQuestSingle) == "table" and #q.preQuestSingle > 0 then
        local key = #q.preQuestSingle > 1 and L.REQ_PRE_ONE or L.REQ_PRE_ALL
        add(string.format(key, names(q.preQuestSingle)), missing(q.preQuestSingle, false), false)
    end

    local skill, value = pair(q.requiredSkill)
    if skill then
        local text = string.format(L.REQ_SKILL, skillName(skill), value or 1)
        add(text, false)
    end
    local fac, rep = pair(q.requiredMinRep)
    if fac then add(string.format(L.REQ_REP, factionName(fac)), false) end

    for _, it in ipairs(type(q.requiredSourceItems) == "table" and q.requiredSourceItems or {}) do
        local name = ns.Needs and ns.Needs.ItemPlainName(it) or ("#" .. it)
        local bags = ns.Needs and select(1, ns.Needs.Where(it)) or 0
        add(string.format(L.REQ_ITEM, name or ("#" .. it)), bags < 1, string.format(L.REQ_ITEM, name or ("#" .. it)))
    end

    if ns.Share and ns.Share.Shareable(id) then out.lines[#out.lines + 1] = L.REQ_SHAREABLE end
    return out
end

return Req
