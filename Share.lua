local _, ns = ...

-- Who has to walk to a quest giver? A quest marked shareable in QuestieDB
-- can be taken by one player and shared with the others – if they may take
-- it (level, prerequisite, race/class, not done yet). Every client checks the
-- coming quests of its guide for itself and tells the group (Group.lua "e").
local Share = {}
ns.Share = Share

Share.AHEAD = 12          -- guide steps from the current one
Share.MAX = 10            -- quests at most

-- QuestieDB's quest flag bit SHARABLE (8)
local SHARABLE = 8

function Share.Shareable(id)
    local QS = ns.QuestSource
    if not (QS and QS.Ready()) then return nil end
    local lib = _G.LibQuestieDB
    local flags = lib and lib.Quest and ns.Num(ns.Call(lib.Quest.questFlags, id))
    if not flags then return nil end
    local bit = lib.Enum and lib.Enum.questFlags and lib.Enum.questFlags.SHARABLE or SHARABLE
    return ns.Availability.HasBit(flags, bit)
end

-- My status for a quest, one letter (sent to the group):
--   o = I can take it (or get it shared)   d = done      h = already have it
--   l = level too low/high                 p = a prerequisite is missing
--   n = not for me (race, class, profession …)
--   b = needs an item to take it, it's in the bank   i = … and it's gone
local REASON = {
    done = "d", active = "h",
    minlevel = "l", maxlevel = "l",
    prequest = "p", exclusive = "p", notyet = "p", expired = "p", disabled = "p",
    race = "n", class = "n", requirement = "n", special = "n",
}
function Share.Status(id, level)
    local QS = ns.QuestSource
    if not (QS and QS.Ready()) then return nil end
    local q = QS.Fields(id)
    if not q then return nil end
    local who = QS.PlayerInfo(level or ns.Num(ns.Call(_G.UnitLevel, "player")) or 1)
    -- planning limits (how far above my level) don't matter for taking a quest
    who.maxLevelAbove = 99
    if not (who.raceMask and who.classMask) then return nil end
    local ok, why = ns.Availability.Check(id, q, who)
    if not ok and REASON[why] then return REASON[why] end
    -- needs an item to take it: in the bank (b) or gone (i)
    for _, n in ipairs(ns.Needs and ns.Needs.ForQuest(id) or {}) do
        if n.kind == "start" then
            local bags, bank = ns.Needs.Where(n.item)
            if bags < n.count then return bank > 0 and "b" or "i" end
        end
    end
    return "o"
end

-- the quests my guide will have me take next
function Share.Upcoming()
    local RXPA = ns.RXPAdapter
    local guide = RXPA and RXPA.CurrentGuide()
    local index = guide and RXPA.CurrentStepIndex()
    local out, seen = {}, {}
    for _, a in ipairs(guide and index and RXPA.UpcomingAccepts(guide, index, Share.AHEAD) or {}) do
        if not seen[a.questId] and #out < Share.MAX then
            seen[a.questId] = true
            out[#out + 1] = a.questId
        end
    end
    return out
end

-- "e" payload body: "582:o,583:p"
function Share.Encode(ids)
    local parts = {}
    for _, id in ipairs(ids) do
        local s = Share.Status(id)
        if s then parts[#parts + 1] = id .. ":" .. s end
    end
    return table.concat(parts, ",")
end

function Share.Decode(text)
    local out = {}
    for id, s in tostring(text or ""):gmatch("(%d+):(%a)") do out[tonumber(id)] = s end
    return out
end

--[[ What it means for the group, for one quest:
  statuses: { [name] = letter } for everyone (me included)
Returns { shareable = bool|nil, need = {names who can still take it},
          blocked = { {name, letter} } (want it but can't), kind = ... }
  kind: "one"   – shareable: one of `need` takes it and shares it
        "all"   – not shareable: everyone in `need` has to go there
        "have"  – shareable and someone already has it: they share it
        "none"  – nobody needs it any more ]]
function Share.Judge(id, statuses)
    local need, blocked, unknown, have = {}, {}, {}, {}
    local names = {}
    for name in pairs(statuses) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local s = statuses[name]
        if s == "o" then need[#need + 1] = name
        elseif s == "l" or s == "p" or s == "b" or s == "i" then blocked[#blocked + 1] = { name, s }
        elseif s == "?" then unknown[#unknown + 1] = name
        elseif s == "h" then have[#have + 1] = name end
    end
    local shareable = Share.Shareable(id)
    local kind
    if #need == 0 then kind = "none"
    elseif shareable and #have > 0 then kind = "have"     -- someone has it: share it, nobody walks
    elseif shareable and #need > 1 then kind = "one"
    else kind = "all" end
    return { shareable = shareable, need = need, have = have, blocked = blocked, unknown = unknown, kind = kind }
end

return Share
