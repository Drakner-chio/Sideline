local _, ns = ...

local Planner = {}
ns.Planner = Planner

--[[ Candidate (plain data):
{ questId, name, level, xp, dist (yards from player or nil), inGuide, starter = {map,x,y}, finisher = {map,x,y}, objectives }
opts: speed, overheadMinutes, unknownTravelSeconds, maxDistance, maxQuests
]]

function Planner.Minutes(c, opts)
    local travelSeconds
    if c.dist then
        travelSeconds = 2 * c.dist / opts.speed -- there and back
    else
        travelSeconds = opts.unknownTravelSeconds
    end
    return travelSeconds / 60 + opts.overheadMinutes
end

function Planner.Score(c, opts)
    local minutes = Planner.Minutes(c, opts)
    if minutes <= 0 then return 0, minutes end
    return c.xp / minutes, minutes
end

local function usable(c, opts)
    if not c.xp or c.xp <= 0 then return false end
    if c.inGuide then return false end
    if c.dist and c.dist > opts.maxDistance then return false end
    if not c.starter then return false end
    return true
end

-- Ranks all usable candidates by XP per minute.
function Planner.Rank(candidates, opts)
    local list = {}
    for _, c in ipairs(candidates) do
        if usable(c, opts) then
            c.perMinute, c.minutes = Planner.Score(c, opts)
            list[#list + 1] = c
        end
    end
    table.sort(list, function(a, b)
        if a.perMinute ~= b.perMinute then return a.perMinute > b.perMinute end
        return a.questId < b.questId
    end)
    return list
end

-- Picks the best quests until `missing` XP is covered (or maxQuests reached).
-- missing = nil: just the best maxQuests.
function Planner.Pick(candidates, missing, opts)
    local ranked = Planner.Rank(candidates, opts)
    local picks, total = {}, 0
    for _, c in ipairs(ranked) do
        if #picks >= opts.maxQuests then break end
        if missing and total >= missing then break end
        picks[#picks + 1] = c
        total = total + c.xp
    end
    return picks, total, ranked
end

-- Visiting order: nearest quest giver first, then nearest from there.
function Planner.Order(picks, from)
    local rest, out = {}, {}
    for i, p in ipairs(picks) do rest[i] = p end
    local cur = from
    while #rest > 0 do
        local bestI, bestD = 1, math.huge
        for i, p in ipairs(rest) do
            local d = math.huge
            if cur and p.starter and cur.map == p.starter.map then
                local dx, dy = cur.x - p.starter.x, cur.y - p.starter.y
                d = dx * dx + dy * dy
            elseif p.dist then
                d = 1e6 + p.dist
            end
            if d < bestD then bestI, bestD = i, d end
        end
        local p = table.remove(rest, bestI)
        out[#out + 1] = p
        cur = p.starter
    end
    return out
end
