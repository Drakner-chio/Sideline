local _, ns = ...

-- Guide check: which quests of a RestedXP guide can't be done yet (a
-- prerequisite was never done, e.g. part of a zone skipped) and which were
-- passed without picking them up. Plain functions over plain data.
local GuideCheck = {}
ns.GuideCheck = GuideCheck

--[[ steps: list of { accepts = {ids}, turnins = {ids}, completes = {ids} } in guide order
from: index of the active step
q = { done(id), active(id), pre(id) -> single, group }
Returns {
  blocked = { { questId, step, missing = {ids in order} } },  -- ahead, prerequisite missing
  skipped = { { questId, step, useStep, missing } },            -- not in the log, the guide still needs it
                                                                -- (step: where this guide accepts it, if it does)
} ]]
function GuideCheck.Run(steps, from, q)
    local result = { blocked = {}, skipped = {} }
    from = math.max(1, from or 1)

    -- quests the guide turns in from `from` on: done by the time a later step comes
    local doneBefore = {}
    local function okAt(id) return q.done(id) or q.active(id) or doneBefore[id] end
    local data = { pre = q.pre, succ = function() return {} end, ok = okAt }

    local acceptedAhead = {}
    for i = from, #steps do
        local s = steps[i]
        -- a step that turns in and accepts: the turn-in comes first.
        -- A turn-in only counts if I'll have the quest by then (in the log, or
        -- accepted on the way) – a quest I never took isn't done by being
        -- turned in on paper; its whole chain is still missing.
        for _, id in ipairs(s.turnins or {}) do
            if q.active(id) or acceptedAhead[id] then doneBefore[id] = true end
        end
        for _, id in ipairs(s.accepts or {}) do
            if not q.done(id) and not q.active(id) and not acceptedAhead[id] then
                acceptedAhead[id] = true
                local missing = ns.Chains.Missing(id, data)
                if #missing > 0 then
                    result.blocked[#result.blocked + 1] = { questId = id, step = i, missing = missing }
                end
            end
        end
    end

    -- not picked up: the guide still completes or turns it in from here on, it's
    -- neither done nor in the log, and the guide doesn't accept it any more.
    -- Where it was to be accepted doesn't matter: earlier in this guide, in an
    -- earlier guide (zone guides are split up), or nowhere.
    local laterUse = {}
    for i = from, #steps do
        for _, id in ipairs(steps[i].turnins or {}) do laterUse[id] = laterUse[id] or i end
        for _, id in ipairs(steps[i].completes or {}) do laterUse[id] = laterUse[id] or i end
    end
    local acceptedAt = {}
    for i = 1, from - 1 do
        for _, id in ipairs(steps[i].accepts or {}) do acceptedAt[id] = acceptedAt[id] or i end
    end
    local list = {}
    for id, useStep in pairs(laterUse) do
        if not q.done(id) and not q.active(id) and not acceptedAhead[id] then
            list[#list + 1] = { questId = id, step = acceptedAt[id], useStep = useStep, missing = ns.Chains.Missing(id, data) }
        end
    end
    table.sort(list, function(a, b) return a.useStep < b.useStep end)
    result.skipped = list
    return result
end

-- Quests a catch-up guide should do, in order: missing prerequisites first,
-- then the skipped quests themselves (accept, do, turn in). No duplicates.
function GuideCheck.CatchUpList(result)
    local out, seen = {}, {}
    local function add(id)
        if not seen[id] then seen[id] = true; out[#out + 1] = id end
    end
    for _, b in ipairs(result.blocked) do
        for _, id in ipairs(b.missing) do add(id) end
    end
    for _, s in ipairs(result.skipped) do
        for _, id in ipairs(s.missing or {}) do add(id) end
        add(s.questId)
    end
    return out
end
