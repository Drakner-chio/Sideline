local _, ns = ...

-- The way through a mini guide: every quest is three stops (accept at the
-- giver, do the objectives, turn in). The route always goes to the nearest
-- stop that may come next:
--   * do after accept, turn in after do,
--   * a quest after the turn-in of its prerequisites (when they are in the list).
-- So givers close to each other are visited together (several quests taken
-- at once), objectives in one area are done side by side, and chains stay in
-- order. A second pass moves single stops to a better place if that makes
-- the way shorter (and keeps the order rules).
--
-- Everything here depends only on the picks and the start point, so every
-- client in a group builds the same route from the same plan.
local Route = {}
ns.Route = Route

Route.FAR = 100000       -- other continent / unknown: after everything nearby
Route.TALK = 0.7         -- givers count a bit closer: talking is quick
Route.PASSES = 2

local function dist(a, b)
    if not (a and b) then return 0 end
    if not (a.instance and b.instance) then return 0 end
    return ns.Geo.Distance(a, b) or Route.FAR
end

local function prereqs(id)
    local e = ns.QuestSource.Entry and ns.QuestSource.Entry(id)
    local out = {}
    if not e then return out end
    for _, list in ipairs({ e.single, e.group }) do
        if type(list) == "table" then for _, q in ipairs(list) do out[#out + 1] = q end end
    end
    return out
end

-- picks: { questId, starter, finisher, obj } ; start: a point or nil
-- opts.turninOnly: only the turn-ins (quests already in the log)
-- opts.extra: more stops { kind, point, …, beforeQuests = {ids} } – they come
--   before the turn-in of those quests (e.g. the bank before quests that
--   need an item from it)
function Route.Build(picks, start, opts)
    opts = opts or {}
    local stops, byQuest = {}, {}
    for i, p in ipairs(picks) do
        local s = {}
        s.accept = { kind = "accept", quest = p, point = p.starter and p.starter.map and p.starter or nil, order = #stops + 1 }
        if not opts.turninOnly then stops[#stops + 1] = s.accept end
        local o = p.obj
        local target = o and o.targets and o.targets[1] and o.targets[1].point
        if not opts.turninOnly and o and ((o.count or 0) > 0 or (o.parts and #o.parts > 0) or target) then
            s["do"] = { kind = "do", quest = p, point = target, order = #stops + 1 }
            stops[#stops + 1] = s["do"]
        end
        s.turnin = { kind = "turnin", quest = p, point = p.finisher or s.accept.point, order = #stops + 1 }
        stops[#stops + 1] = s.turnin
        byQuest[p.questId] = s
    end
    -- order rules: before[stop] = stops that have to come first
    for _, p in ipairs(picks) do
        local s = byQuest[p.questId]
        s.accept.before = {}
        for _, q in ipairs(prereqs(p.questId)) do
            if byQuest[q] and q ~= p.questId then table.insert(s.accept.before, byQuest[q].turnin) end
        end
        if s["do"] then s["do"].before = { s.accept } end
        s.turnin.before = opts.turninOnly and {} or { s["do"] or s.accept }
        if opts.turninOnly then s.accept.before = {} end
    end
    for _, x in ipairs(opts.extra or {}) do
        x.before = x.before or {}
        x.order = #stops + 1
        stops[#stops + 1] = x
        for _, qid in ipairs(x.beforeQuests or {}) do
            if byQuest[qid] then table.insert(byQuest[qid].turnin.before, x) end
        end
    end
    for _, st in ipairs(stops) do
        st.after = {}
    end
    for _, st in ipairs(stops) do
        for _, b in ipairs(st.before) do table.insert(b.after, st) end
    end

    -- nearest stop that may come next
    local done, route, cur = {}, {}, start
    local function ready(st)
        for _, b in ipairs(st.before) do if not done[b] then return false end end
        return true
    end
    for _ = 1, #stops do
        local best, bestCost
        for _, st in ipairs(stops) do
            if not done[st] and ready(st) then
                local c = dist(cur, st.point)
                if st.kind ~= "do" then c = c * Route.TALK end
                if not bestCost or c < bestCost - 1e-9 then best, bestCost = st, c end
            end
        end
        if not best then
            -- a loop in the data (A needs B needs A): take the rest in list order
            for _, st in ipairs(stops) do if not done[st] then best = st; break end end
        end
        done[best] = true
        route[#route + 1] = best
        if best.point then cur = best.point end
    end
    Route.Improve(route, start)
    return route
end

-- length of the whole way (unknown points cost nothing)
local function pointAt(route, i, start)
    for k = i, 1, -1 do if route[k].point then return route[k].point end end
    return start
end

function Route.Length(route, start)
    local total, cur = 0, start
    for _, st in ipairs(route) do
        if st.point then total = total + dist(cur, st.point); cur = st.point end
    end
    return total
end

-- moves single stops where the way gets shorter (cost of taking a stop out
-- and putting it in elsewhere, without walking the whole route each time)
function Route.Improve(route, start)
    local n = #route
    if n < 3 then return route end
    for _ = 1, Route.PASSES do
        local better = false
        for i = 1, n do
            local st = route[i]
            table.remove(route, i)
            local m = #route
            -- last point before each position, first point from each position on
            local prev, nextp = {}, {}
            local cur = start
            for k = 1, m + 1 do
                prev[k] = cur
                if k <= m and route[k].point then cur = route[k].point end
            end
            cur = nil
            for k = m + 1, 1, -1 do
                if k <= m and route[k].point then cur = route[k].point end
                nextp[k] = cur
            end
            local function gain(pos)
                if not st.point then return 0 end
                local a, b = prev[pos], nextp[pos]
                return dist(a, st.point) + (b and dist(st.point, b) or 0) - (b and dist(a, b) or 0)
            end
            -- allowed places: after its last "before", up to its first "after"
            local lo, hi = 1, m + 1
            local isBefore, isAfter = {}, {}
            for _, x in ipairs(st.before) do isBefore[x] = true end
            for _, x in ipairs(st.after) do isAfter[x] = true end
            for k = 1, m do
                if isBefore[route[k]] then lo = k + 1 end
                if isAfter[route[k]] and hi == m + 1 then hi = k end
            end
            local bestPos, bestCost = i, gain(i)
            for pos = lo, hi do
                if pos ~= i then
                    local c = gain(pos)
                    if c < bestCost - 1 then bestPos, bestCost = pos, c end
                end
            end
            table.insert(route, bestPos, st)
            if bestPos ~= i then better = true end
        end
        if not better then break end
    end
    return route
end
Route.PointAt = pointAt

---------------------------------------------------------------------------
-- The plan's route code: where the leader started, and the travel before
-- stops ("@1434:30.52:22.10;3>F58-30,T3"). Everyone builds the same route
-- from it; travel legs come from the leader (known flight paths differ).
---------------------------------------------------------------------------
function Route.Encode(start, route)
    local parts = {}
    if start and start.map then
        parts[1] = string.format("@%d:%.2f:%.2f", start.map, start.x, start.y)
    end
    for i, st in ipairs(route or {}) do
        if st.travel and #st.travel > 0 then parts[#parts + 1] = i .. ">" .. ns.Travel.Encode(st.travel) end
    end
    return table.concat(parts, ";")
end

function Route.DecodeStart(code)
    local map, x, y = tostring(code or ""):match("^@(%d+):([%d%.]+):([%d%.]+)")
    if not map then return nil end
    map, x, y = tonumber(map), tonumber(x), tonumber(y)
    local instance, wx, wy = ns.Geo.World(map, x, y)
    return { map = map, x = x, y = y, instance = instance, wx = wx, wy = wy }
end

function Route.ApplyTravel(route, code, ctx)
    for part in tostring(code or ""):gmatch("[^;]+") do
        local i, legs = part:match("^(%d+)>(.+)$")
        local st = i and route[tonumber(i)]
        if st then st.travel = ns.Travel.Decode(legs, ctx) end
    end
end

-- travel legs between stops far apart (Travel.Plan decides if it's worth it)
function Route.AddTravel(route, start, ctx)
    local cur = start
    for _, st in ipairs(route) do
        if st.point then
            if cur then
                local legs = ns.Travel.Plan(cur, st.point, ctx)
                if legs and #legs > 0 then st.travel = legs end
            end
            cur = st.point
        end
    end
end

return Route
