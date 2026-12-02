local _, ns = ...

-- Bag check: for every quest item, may it go or who still needs it?
-- Classify works on plain data; Scan reads the bags.
local Bags = {}
ns.Bags = Bags

--[[ items: { { itemId, count } }
ctx = {
  item(itemId)  -> { related = {questIds}, start = questId|nil, questItem = bool } or nil (no quest item)
  done(q), active(q),
  upcoming      = { [questId] = guide label },    -- quests in the coming guides
  guideItems    = { [itemId] = guide label },     -- items the coming guides collect or use
  groupWants    = function(q) -> { names } or nil -- group members who still need the quest
}
Returns a list of { itemId, count, status, reasons = { {kind, quest, where/who} } }
status: keep (still needed), starts (starts a quest you haven't done), optional (its
quest is open but not in your coming guides: your call), safe (every quest done)
kind: active, guide, group, starts, done, open, unknown ]]
function Bags.Classify(items, ctx)
    local out = {}
    for _, it in ipairs(items) do
        local info = ctx.item(it.itemId)
        if info then
            local reasons, keep = {}, false
            local quests = {}
            for _, q in ipairs(info.related or {}) do quests[#quests + 1] = q end
            if info.start then quests[#quests + 1] = info.start end

            local guideUse = ctx.guideItems and ctx.guideItems[it.itemId]
            if guideUse then
                keep = true
                reasons[#reasons + 1] = { kind = "guide", where = guideUse }
            end
            local allDone = #quests > 0
            for _, q in ipairs(quests) do
                if not ctx.done(q) then allDone = false end
                if ctx.active(q) and not ctx.done(q) then
                    keep = true
                    reasons[#reasons + 1] = { kind = "active", quest = q }
                elseif ctx.upcoming and ctx.upcoming[q] and not ctx.done(q) then
                    keep = true
                    reasons[#reasons + 1] = { kind = "guide", quest = q, where = ctx.upcoming[q] }
                end
                local who = ctx.groupWants and ctx.groupWants(q)
                if who and #who > 0 then
                    keep = true
                    reasons[#reasons + 1] = { kind = "group", quest = q, who = who }
                end
            end
            local status
            if keep then
                status = "keep"
            elseif info.start and not ctx.done(info.start) and not ctx.active(info.start) then
                status = "starts"
                reasons[#reasons + 1] = { kind = "starts", quest = info.start }
            elseif allDone then
                status = "safe"
                reasons[#reasons + 1] = { kind = "done" }
            else
                status = "optional"
                local open
                for _, q in ipairs(quests) do if not ctx.done(q) then open = q; break end end
                reasons[#reasons + 1] = open and { kind = "open", quest = open } or { kind = "unknown" }
            end
            out[#out + 1] = { itemId = it.itemId, count = it.count, status = status, reasons = reasons }
        end
    end
    -- keep first, then quest starters, optional, safe
    local rank = { keep = 1, starts = 2, optional = 3, safe = 4 }
    table.sort(out, function(a, b)
        if rank[a.status] ~= rank[b.status] then return rank[a.status] < rank[b.status] end
        return a.itemId < b.itemId
    end)
    return out
end

-- Items in the bags (0-4), summed per item id.
function Bags.Scan()
    local cont = _G.C_Container
    if not cont then return {} end
    local sums, order = {}, {}
    for bag = 0, 4 do
        local slots = ns.Num(ns.Call(cont.GetContainerNumSlots, bag)) or 0
        for slot = 1, slots do
            local info = ns.Call(cont.GetContainerItemInfo, bag, slot)
            local id = type(info) == "table" and ns.Num(info.itemID)
            if id then
                if not sums[id] then order[#order + 1] = id; sums[id] = 0 end
                sums[id] = sums[id] + (ns.Num(info.stackCount) or 1)
            end
        end
    end
    local items = {}
    for _, id in ipairs(order) do items[#items + 1] = { itemId = id, count = sums[id] } end
    return items
end
