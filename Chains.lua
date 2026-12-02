local _, ns = ...

-- Quest chains from prerequisite data. Plain functions over an accessor, so
-- they can be tested without the game:
--   data.pre(id)    -> single (list: any one is enough), group (list: all needed)
--   data.succ(id)   -> quests that need this one
--   data.ok(id)     -> true when the quest is done, in the log, or will be done
--                      earlier in the guide anyway
local Chains = {}
ns.Chains = Chains

Chains.MAX_DEPTH = 40

local function list(t) return type(t) == "table" and t or {} end

-- Quests to do first, in an order that works, so that `id` becomes possible.
-- For "any one of" prerequisites the one with the fewest missing quests wins.
-- Returns the list (empty: nothing missing) and, on a loop or a chain that is
-- too deep, false as second value. `outer` is for the inner cost estimates:
-- quests already on the way there count as a loop.
function Chains.Missing(id, data, outer)
    local order, placed, visiting = {}, {}, {}
    local sound = true
    local depth0 = outer and outer.depth or 0
    local function onPath(q) return visiting[q] or (outer and outer.path[q]) end

    local function need(q, depth)
        if placed[q] or data.ok(q) then return end
        if onPath(q) or depth0 + depth > Chains.MAX_DEPTH then sound = false; return end
        visiting[q] = true
        local single, group = data.pre(q)
        single, group = list(single), list(group)
        if #single > 0 then
            local satisfied = false
            for _, p in ipairs(single) do
                if placed[p] or data.ok(p) then satisfied = true; break end
            end
            if not satisfied then
                -- try each alternative, keep the cheapest that works
                local path = {}
                if outer then for k in pairs(outer.path) do path[k] = true end end
                for k in pairs(visiting) do path[k] = true end
                local best
                for _, p in ipairs(single) do
                    if not path[p] then
                        local cost, ok = Chains.Missing(p, data, { path = path, depth = depth0 + depth + 1 })
                        local n = ok and #cost or math.huge
                        if not best or n < best.n then best = { p = p, n = n } end
                    end
                end
                if best and best.n < math.huge then need(best.p, depth + 1) else sound = false end
            end
        end
        for _, p in ipairs(group) do need(p, depth + 1) end
        visiting[q] = nil
        if q ~= id then
            placed[q] = true
            order[#order + 1] = q
        end
    end

    need(id, 0)
    return order, sound
end

-- All quests connected to `id` through prerequisites (both directions),
-- with their depth: { [id] = depth }, depth 1 = no prerequisite in the chain.
function Chains.Component(id, data, limit)
    limit = limit or 80
    local seen, queue, count = { [id] = true }, { id }, 1
    local i = 1
    while i <= #queue and count < limit do
        local q = queue[i]
        i = i + 1
        local single, group = data.pre(q)
        local around = {}
        for _, p in ipairs(list(single)) do around[#around + 1] = p end
        for _, p in ipairs(list(group)) do around[#around + 1] = p end
        for _, s in ipairs(list(data.succ(q))) do around[#around + 1] = s end
        for _, n in ipairs(around) do
            if not seen[n] and count < limit then
                seen[n] = true
                count = count + 1
                queue[#queue + 1] = n
            end
        end
    end
    -- depth = longest prerequisite path inside the component
    local depth = {}
    local function d(q, guard)
        if depth[q] then return depth[q] end
        if guard > Chains.MAX_DEPTH then return 1 end
        local best = 0
        local single, group = data.pre(q)
        for _, p in ipairs(list(single)) do if seen[p] then best = math.max(best, d(p, guard + 1)) end end
        for _, p in ipairs(list(group)) do if seen[p] then best = math.max(best, d(p, guard + 1)) end end
        depth[q] = best + 1
        return depth[q]
    end
    for q in pairs(seen) do d(q, 0) end
    return depth
end

-- Position of a quest in its chain: step, length of the chain.
function Chains.Position(id, data)
    local depth = Chains.Component(id, data)
    local longest = 0
    for _, v in pairs(depth) do longest = math.max(longest, v) end
    return depth[id] or 1, longest
end

-- State of a quest for display: "done", "active", "open" (can be taken now),
-- "locked" (a prerequisite is missing).
function Chains.State(id, data, done, active)
    if done(id) then return "done" end
    if active(id) then return "active" end
    local single, group = data.pre(id)
    single, group = list(single), list(group)
    if #single > 0 then
        local any = false
        for _, p in ipairs(single) do if done(p) then any = true; break end end
        if not any then return "locked" end
    end
    for _, p in ipairs(group) do if not done(p) then return "locked" end end
    return "open"
end

-- Same-named quests in one chain (e.g. four times "Mok'Thardin's Enchantment"):
-- which part is this one? Returns part, count, or nil when the name is unique.
function Chains.Part(id, data, nameOf)
    local name = nameOf(id)
    local depth = Chains.Component(id, data)
    local same = {}
    for q in pairs(depth) do
        if nameOf(q) == name then same[#same + 1] = q end
    end
    if #same < 2 then return nil end
    table.sort(same, function(a, b)
        if depth[a] ~= depth[b] then return depth[a] < depth[b] end
        return a < b
    end)
    for i, q in ipairs(same) do
        if q == id then return i, #same end
    end
    return nil
end
