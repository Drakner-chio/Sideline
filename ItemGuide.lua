local _, ns = ...

-- A guide for an item: the quest that rewards it, every quest of its chain
-- you still miss, in an order that works, with the way and the objectives
-- (the same route as a catch-up guide). Works for quest rewards – for
-- items that only drop there's nothing to guide.
local ItemGuide = {}
ns.ItemGuide = ItemGuide

local function lib() return _G.LibQuestieDB end

local function contains(list, v)
    for _, x in ipairs(type(list) == "table" and list or {}) do
        if x == v or (type(x) == "table" and x[1] == v) then return true end
    end
    return false
end

-- quests that give the item as a reward: QuestieDB lists every quest that has
-- to do with the item; a reward is one where it isn't an objective, a needed
-- item, the quest's own item or what starts it
function ItemGuide.Rewards(item)
    local L = lib()
    if not (L and L.Item and L.Quest) then return {} end
    local out = {}
    for _, q in ipairs(ns.Call(L.Item.relatedQuests, item) or {}) do
        local obj = ns.Call(L.Quest.objectives, q)
        local needs = type(obj) == "table" and contains(obj[3], item)
        local req = contains(ns.Call(L.Quest.requiredSourceItems, q), item)
        local own = ns.Num(ns.Call(L.Quest.sourceItemId, q)) == item
        local by = ns.Call(L.Quest.startedBy, q)
        local starts = type(by) == "table" and contains(by[3], item)
        if not (needs or req or own or starts) then out[#out + 1] = q end
    end
    return out
end

local function data()
    local d = ns.QuestData()
    d.ok = function(q) return d.done(q) or d.active(q) end
    return d
end

--[[ What it takes: { item, quest, chain = {ids in order, the reward quest last},
  done = true (already have the reward quest done), why = reason text } ]]
function ItemGuide.Plan(item)
    local L = ns.L
    local QS = ns.QuestSource
    if not (QS and QS.Ready()) then return { item = item, why = L.NOT_READY } end
    local rewards = ItemGuide.Rewards(item)
    if #rewards == 0 then return { item = item, why = L.ITEM_NO_QUEST } end
    local d = data()
    local who = QS.PlayerInfo(ns.Num(ns.Call(_G.UnitLevel, "player")) or 1)
    who.maxLevelAbove = 99
    -- a reward quest that's for me (race/class) and not done yet; the shortest chain wins
    local best, doneOne
    for _, q in ipairs(rewards) do
        if d.done(q) then doneOne = q
        else
            local ok, why = ns.Availability.Check(q, QS.Fields(q), who)
            local forMe = ok or not (why == "race" or why == "class" or why == "special" or why == "exclusive")
            if forMe then
                local missing, sound = ns.Chains.Missing(q, d)
                if sound then
                    local chain = {}
                    for _, x in ipairs(missing) do chain[#chain + 1] = x end
                    if not d.active(q) or #chain > 0 then chain[#chain + 1] = q end
                    if d.active(q) and #chain == 0 then chain[1] = q end
                    if not best or #chain < #best.chain then best = { quest = q, chain = chain } end
                end
            end
        end
    end
    if best then best.item = item; return best end
    if doneOne then return { item = item, quest = doneOne, done = true, why = L.ITEM_DONE } end
    return { item = item, why = L.ITEM_NOT_FOR_YOU }
end

--[[ A guide up to one quest (search / chain diagram): the quests still missing
  before it, in an order that works, and the quest itself.
  { quest, chain } or { quest, done = true, why } or { quest, why } ]]
function ItemGuide.PlanQuest(q)
    local L = ns.L
    local QS = ns.QuestSource
    if not (QS and QS.Ready() and q) then return { quest = q, why = L.NOT_READY } end
    local d = data()
    if d.done(q) then return { quest = q, done = true, why = L.QUEST_GUIDE_DONE } end
    local who = QS.PlayerInfo(ns.Num(ns.Call(_G.UnitLevel, "player")) or 1)
    who.maxLevelAbove = 99
    local ok, why = ns.Availability.Check(q, QS.Fields(q), who)
    if not ok and (why == "race" or why == "class" or why == "special" or why == "exclusive") then
        return { quest = q, why = L.ITEM_NOT_FOR_YOU }
    end
    local missing, sound = ns.Chains.Missing(q, d)
    if not sound then return { quest = q, why = L.QUEST_GUIDE_UNSURE } end
    local chain = {}
    for _, x in ipairs(missing) do chain[#chain + 1] = x end
    chain[#chain + 1] = q
    return { quest = q, chain = chain }
end

function ItemGuide.StartQuest(q)
    local L = ns.L
    local plan = ItemGuide.PlanQuest(q)
    if not plan.chain then ns.Print(plan.why or L.QUEST_GUIDE_UNSURE); return false end
    local name = ns.QuestLabel(q)
    ns.Print(string.format(L.QUEST_GUIDE_STARTED, name, #plan.chain))
    return ns.StartGuide(ns.PicksFor(plan.chain), "item", nil, { title = name })
end

function ItemGuide.Start(item)
    local L = ns.L
    local plan = ItemGuide.Plan(item)
    if not plan.chain then ns.Print(plan.why or L.ITEM_NO_QUEST); return false end
    local picks = ns.PicksFor(plan.chain)
    local name = ns.Needs.ItemPlainName(item) or ("#" .. item)
    ns.Print(string.format(L.ITEM_STARTED, name, #plan.chain))
    return ns.StartGuide(picks, "item", nil, { title = name })
end

---------------------------------------------------------------------------
-- finding the item: an item link or an ID, or a name – among the items that
-- some quest gives (found once, when first asked)
---------------------------------------------------------------------------
local rewardItems

local function buildIndex()
    rewardItems = {}
    local L = lib()
    if not (L and L.Item and L.Item.GetAllIds) then return end
    for _, id in ipairs(ns.Call(L.Item.GetAllIds) or {}) do
        local rel = ns.Call(L.Item.relatedQuests, id)
        if type(rel) == "table" and #rel > 0 then
            local name = ns.Call(L.Item.name, id)
            if type(name) == "string" then rewardItems[#rewardItems + 1] = { id = id, name = name, low = name:lower() } end
        end
    end
end

-- { item ids } for what was typed in the Guides search
function ItemGuide.Find(text, max)
    text = tostring(text or "")
    max = max or 6
    local link = text:match("|Hitem:(%d+)") or text:match("item:(%d+)")
    if link then return { tonumber(link) } end
    local id = text:match("^%s*#?(%d+)%s*$")
    if id then return { tonumber(id) } end
    local q = text:lower():gsub("^%s+", ""):gsub("%s+$", "")
    if #q < 3 or not (ns.QuestSource and ns.QuestSource.Ready()) then return {} end
    if not rewardItems then buildIndex() end
    local out = {}
    for _, it in ipairs(rewardItems) do
        if it.low:find(q, 1, true) and #ItemGuide.Rewards(it.id) > 0 then
            out[#out + 1] = it.id
            if #out >= max then break end
        end
    end
    return out
end

function ItemGuide._Reset() rewardItems = nil end

return ItemGuide
