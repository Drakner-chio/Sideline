local _, ns = ...

-- Items a coming quest wants you to bring: to take it (QuestieDB
-- requiredSourceItems) or as an objective nobody drops – something you got
-- earlier (a reward, a quest's own item) and have to bring back. Those tend
-- to end up in the bank. Where is it: bags, bank, or gone?
local Needs = {}
ns.Needs = Needs

Needs.SOON = 12           -- guide steps: "soon" for the chat warning

local function lib() return _G.LibQuestieDB end

-- { {item, count, kind = "start"|"bring"} } for a quest
function Needs.ForQuest(id)
    local QS, L = ns.QuestSource, lib()
    if not (QS and QS.Ready() and L) then return {} end
    local out, seen = {}, {}
    local function add(item, count, kind)
        item = ns.Num(item)
        if not item or item <= 0 or seen[item] then return end
        seen[item] = true
        out[#out + 1] = { item = item, count = math.max(1, ns.Num(count) or 1), kind = kind }
    end
    for _, it in ipairs(ns.Call(L.Quest.requiredSourceItems, id) or {}) do add(it, 1, "start") end
    -- the quest hands this one out itself: nothing to bring
    local own = ns.Num(ns.Call(L.Quest.sourceItemId, id))
    local obj = ns.Call(L.Quest.objectives, id)
    local items = type(obj) == "table" and obj[3]
    if type(items) == "table" and L.Item then
        for _, o in ipairs(items) do
            local it = type(o) == "table" and ns.Num(o[1])
            if it and it ~= own then
                local drops = ns.Call(L.Item.npcDrops, it)
                local objs = ns.Call(L.Item.objectDrops, it)
                local dropped = (type(drops) == "table" and #drops > 0) or (type(objs) == "table" and #objs > 0)
                if not dropped then add(it, o[3], "bring") end
            end
        end
    end
    return out
end

---------------------------------------------------------------------------
-- where an item is: bags, bank (counted by the game, or remembered from
-- the last bank visit), nowhere
---------------------------------------------------------------------------
local function count(item, bank)
    local C = _G.C_Item
    local fn = (C and C.GetItemCount) or _G.GetItemCount
    return ns.Num(ns.Call(fn, item, bank)) or 0
end

function Needs.Where(item)
    local bags = count(item, false)
    local bank = math.max(0, count(item, true) - bags)
    local seen = ns.char and ns.char.bank and ns.char.bank[item]
    if bank == 0 and seen then bank = seen end
    return bags, bank
end

-- bank open: remember what's in it (for later, when the game can't tell)
function Needs.RememberBank()
    if not ns.char then return end
    ns.char.bank = ns.char.bank or {}
    local items = {}
    for _, n in ipairs(Needs.List(true)) do items[#items + 1] = n.item end
    -- and the wish list (Wish.lua)
    for _, id in ipairs(ns.Wish and ns.Wish.List() or {}) do items[#items + 1] = id end
    for _, item in ipairs(items) do
        local bags = count(item, false)
        ns.char.bank[item] = math.max(0, count(item, true) - bags)
        if ns.char.bank[item] == 0 then ns.char.bank[item] = nil end
    end
end

---------------------------------------------------------------------------
-- what the coming quests need
---------------------------------------------------------------------------
local function upcomingQuests()
    local RXPA = ns.RXPAdapter
    local guide = RXPA and RXPA.CurrentGuide()
    local index = guide and RXPA.CurrentStepIndex() or 1
    local order, soon = {}, {}
    if not guide then return order, soon end
    -- the next steps first: those are "soon"
    for _, id in ipairs(RXPA.QuestsInSteps(guide, index, Needs.SOON)) do
        soon[id] = true; order[#order + 1] = id
    end
    local main = RXPA.IsSidelineGuide(guide) and nil or guide
    local up = RXPA.Upcoming(main, index, ns.Opt("guidesAhead"))
    local rest = {}
    for id in pairs(up.quests) do if not soon[id] then rest[#rest + 1] = id end end
    table.sort(rest)
    for _, id in ipairs(rest) do order[#order + 1] = id end
    return order, soon
end

local RANK = { missing = 1, bank = 2, short = 3, ok = 4 }

-- every needed item for the coming quests:
-- { item, count, kind, questId, soon, bags, bank, status = ok|short|bank|missing }
-- raw: without looking where the items are (for RememberBank)
function Needs.List(raw)
    local who = ns.QuestSource.Ready() and ns.QuestSource.PlayerInfo(1)
    local quests, soon = upcomingQuests()
    local out, seen = {}, {}
    for _, qid in ipairs(quests) do
        if not (who and who.done(qid)) then
            for _, n in ipairs(Needs.ForQuest(qid)) do
                local key = n.item .. ":" .. qid
                if not seen[key] then
                    seen[key] = true
                    n.questId, n.soon = qid, soon[qid] or false
                    if not raw then
                        n.bags, n.bank = Needs.Where(n.item)
                        if n.bags >= n.count then n.status = "ok"
                        elseif n.bags + n.bank >= n.count and n.bank > 0 then n.status = "bank"
                        elseif n.bags > 0 then n.status = "short"
                        else n.status = "missing" end
                    end
                    out[#out + 1] = n
                end
            end
        end
    end
    if not raw then
        table.sort(out, function(a, b)
            if RANK[a.status] ~= RANK[b.status] then return RANK[a.status] < RANK[b.status] end
            if a.soon ~= b.soon then return a.soon end
            return a.questId < b.questId
        end)
    end
    return out
end

---------------------------------------------------------------------------
-- chat: once per item and session
--   * a quest in the next steps needs something that's in the bank / gone
--   * at the bank: everything the coming quests need from it
---------------------------------------------------------------------------
local told = {}

local function itemLink(item)
    local C = _G.C_Item
    local name = C and ns.Plain(ns.Call(C.GetItemNameByID, item))
    if not name then name = ns.Call(lib() and lib().Item and lib().Item.name, item) end
    return "|cffffffff[" .. tostring(name or ("#" .. item)) .. "]|r"
end
Needs.ItemName = itemLink
function Needs.ItemPlainName(item)
    local C = _G.C_Item
    local name = C and ns.Plain(ns.Call(C.GetItemNameByID, item))
    if not name then name = ns.Call(lib() and lib().Item and lib().Item.name, item) end
    return type(name) == "string" and name or nil
end

function Needs.WarnSoon()
    local L = ns.L
    for _, n in ipairs(Needs.List()) do
        if n.soon and (n.status == "bank" or n.status == "missing") and not told[n.item] then
            told[n.item] = true
            ns.Print(string.format(n.status == "bank" and L.NEED_IN_BANK or L.NEED_MISSING,
                ns.QuestLabel(n.questId), itemLink(n.item)))
        end
    end
end

function Needs.AtBank()
    local L = ns.L
    Needs.RememberBank()
    local take = {}
    for _, n in ipairs(Needs.List()) do
        if n.status == "bank" then take[#take + 1] = itemLink(n.item) .. " (" .. ns.QuestLabel(n.questId) .. ")" end
    end
    if #take > 0 then ns.Print(L.NEED_TAKE_FROM_BANK .. " " .. table.concat(take, ", ")) end
end

function Needs._Reset() told = {} end

return Needs
