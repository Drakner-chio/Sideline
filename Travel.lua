local _, ns = ...

-- Travel for catch-up guides: walk, fly (flight master), or take a zeppelin
-- or boat to the next quest giver. The planner works on plain data (testable);
-- Travel.Context() collects it from RestedXP, the map API and QuestieDB.
local Travel = {}
ns.Travel = Travel

Travel.FLIGHT_OVERHEAD = 25      -- seconds: talk to the flight master, land
Travel.TRANSPORT_OVERHEAD = 150  -- seconds: wait for the ship, the ride
Travel.FLY_SPEED = 30            -- yards per second when a flight time is unknown
Travel.WORTH = 0.75              -- a flight must save at least 25 % of the time

-- Zeppelins and boats. A port is a quest giver-like point: an NPC whose spawn
-- QuestieDB knows (zeppelin masters), or a map position (docks; Classic
-- positions). toZone: the map you arrive in (RestedXP's .zone completes there).
-- Keep the order: group plans refer to transports by their number.
Travel.TRANSPORTS = {
    { kind = "zeppelin", faction = "Horde", from = { npc = 9564 },  to = { npc = 9566 },  toZone = 1420 }, -- Orgrimmar -> Undercity
    { kind = "zeppelin", faction = "Horde", from = { npc = 9566 },  to = { npc = 9564 },  toZone = 1411 }, -- Undercity -> Orgrimmar
    { kind = "zeppelin", faction = "Horde", from = { npc = 12136 }, to = { npc = 3149 },  toZone = 1434 }, -- Orgrimmar -> Grom'gol
    { kind = "zeppelin", faction = "Horde", from = { npc = 3149 },  to = { npc = 12136 }, toZone = 1411 }, -- Grom'gol -> Orgrimmar
    { kind = "zeppelin", faction = "Horde", from = { npc = 3150 },  to = { npc = 12137 }, toZone = 1434 }, -- Undercity -> Grom'gol
    { kind = "zeppelin", faction = "Horde", from = { npc = 12137 }, to = { npc = 3150 },  toZone = 1420 }, -- Grom'gol -> Undercity
    { kind = "boat", from = { map = 1413, x = 63.7, y = 38.6 }, to = { map = 1434, x = 25.9, y = 73.1 }, toZone = 1434 }, -- Ratchet -> Booty Bay
    { kind = "boat", from = { map = 1434, x = 25.9, y = 73.1 }, to = { map = 1413, x = 63.7, y = 38.6 }, toZone = 1413 }, -- Booty Bay -> Ratchet
    { kind = "boat", faction = "Alliance", from = { map = 1437, x = 4.6, y = 57.2 }, to = { map = 1439, x = 32.4, y = 43.8 }, toZone = 1439 }, -- Menethil -> Auberdine
    { kind = "boat", faction = "Alliance", from = { map = 1439, x = 32.4, y = 43.8 }, to = { map = 1437, x = 4.6, y = 57.2 }, toZone = 1437 }, -- Auberdine -> Menethil
    { kind = "boat", faction = "Alliance", from = { map = 1437, x = 5.0, y = 63.4 }, to = { map = 1445, x = 71.5, y = 56.4 }, toZone = 1445 }, -- Menethil -> Theramore
    { kind = "boat", faction = "Alliance", from = { map = 1445, x = 71.5, y = 56.4 }, to = { map = 1437, x = 5.0, y = 63.4 }, toZone = 1437 }, -- Theramore -> Menethil
}

local function dist(a, b)
    if not (a and b and a.instance and b.instance) or a.instance ~= b.instance then return nil end
    local dx, dy = a.wx - b.wx, a.wy - b.wy
    return math.sqrt(dx * dx + dy * dy)
end
Travel.Distance = dist

--[[ ctx = {
  speed,                          -- yards per second on the ground
  fps = { {id, name, instance, wx, wy, map, x, y, known} },  -- flight masters of my faction
  flightTime = function(a, b) -> seconds or nil,
  transports = { [n] = { kind, from = point, to = point, toZone } },  -- usable ones, points resolved
} ]]

local function nearestKnown(ctx, p, count)
    local list = {}
    for _, fp in ipairs(ctx.fps or {}) do
        local d = fp.known and dist(p, fp)
        if d then list[#list + 1] = { fp = fp, d = d } end
    end
    table.sort(list, function(a, b) return a.d < b.d end)
    while #list > count do table.remove(list) end
    return list
end

-- One continent: walk, or walk – fly – walk. Returns legs, seconds.
function Travel.Leg(a, b, ctx)
    local d = dist(a, b)
    if not d then return nil end
    local walk = d / ctx.speed
    local best, legs = walk, {}
    for _, s in ipairs(nearestKnown(ctx, a, 2)) do
        for _, e in ipairs(nearestKnown(ctx, b, 2)) do
            if s.fp.id ~= e.fp.id then
                local flight = ctx.flightTime(s.fp.id, e.fp.id)
                    or ((dist(s.fp, e.fp) or math.huge) / Travel.FLY_SPEED)
                local t = s.d / ctx.speed + flight + Travel.FLIGHT_OVERHEAD + e.d / ctx.speed
                if t < best and t < walk * Travel.WORTH then
                    best = t
                    legs = { { kind = "fly", from = s.fp, to = e.fp } }
                end
            end
        end
    end
    return legs, best
end

-- From a to b anywhere: legs (possibly empty: just walk) and seconds,
-- or nil when there is no known way (other continent, no transport).
function Travel.Plan(a, b, ctx)
    if not (a and b and a.instance and b.instance) then return nil end
    if a.instance == b.instance then return Travel.Leg(a, b, ctx) end
    local best, bestLegs
    for n, tr in pairs(ctx.transports or {}) do
        if tr.from.instance == a.instance and tr.to.instance == b.instance then
            local l1, t1 = Travel.Leg(a, tr.from, ctx)
            local l2, t2 = Travel.Leg(tr.to, b, ctx)
            if l1 and l2 then
                local t = t1 + Travel.TRANSPORT_OVERHEAD + t2
                if not best or t < best then
                    best = t
                    bestLegs = {}
                    for _, l in ipairs(l1) do bestLegs[#bestLegs + 1] = l end
                    bestLegs[#bestLegs + 1] = { kind = "ship", n = n, transport = tr }
                    for _, l in ipairs(l2) do bestLegs[#bestLegs + 1] = l end
                end
            end
        end
    end
    return bestLegs, best
end

-- Legs as a short text for group plans: "F58-30" (flight), "T3" (transport 3).
function Travel.Encode(legs)
    local out = {}
    for _, l in ipairs(legs or {}) do
        if l.kind == "fly" then out[#out + 1] = "F" .. l.from.id .. "-" .. l.to.id
        elseif l.kind == "ship" then out[#out + 1] = "T" .. l.n end
    end
    return table.concat(out, ",")
end

function Travel.Decode(text, ctx)
    local legs = {}
    for token in tostring(text or ""):gmatch("[^,]+") do
        local a, b = token:match("^F(%d+)%-(%d+)$")
        if a then
            local from, to
            for _, fp in ipairs(ctx.fps or {}) do
                if fp.id == tonumber(a) then from = fp end
                if fp.id == tonumber(b) then to = fp end
            end
            if from and to then legs[#legs + 1] = { kind = "fly", from = from, to = to } end
        else
            local n = tonumber(token:match("^T(%d+)$") or "")
            local tr = n and ctx.transports and ctx.transports[n]
            if tr then legs[#legs + 1] = { kind = "ship", n = n, transport = tr } end
        end
    end
    return legs
end

---------------------------------------------------------------------------
-- Data from the game, RestedXP and QuestieDB
---------------------------------------------------------------------------
local CONTINENTS = { 1414, 1415 } -- Kalimdor, Eastern Kingdoms

local function faction()
    local f = ns.Plain(ns.Call(_G.UnitFactionGroup, "player"))
    return f == "Alliance" and "Alliance" or "Horde"
end

local function npcPoint(npc)
    local pts = {}
    local lib = _G.LibQuestieDB
    if not (lib and lib.Npc) then return nil end
    local spawns = ns.Call(lib.Npc.spawns, npc)
    for area, list in pairs(type(spawns) == "table" and spawns or {}) do
        local map = ns.QuestSource.UiMapFor(area)
        local s = type(list) == "table" and list[1]
        if map and type(s) == "table" and s[1] and s[1] >= 0 then
            local instance, wx, wy = ns.Geo.World(map, s[1], s[2])
            if instance then return { map = map, x = s[1], y = s[2], instance = instance, wx = wx, wy = wy } end
        end
    end
    return nil
end

local function mapPoint(p)
    local instance, wx, wy = ns.Geo.World(p.map, p.x, p.y)
    if not instance then return nil end
    return { map = p.map, x = p.x, y = p.y, instance = instance, wx = wx, wy = wy }
end

local function resolve(p)
    if p.npc then return npcPoint(p.npc) end
    return mapPoint(p)
end

function Travel.Context(level)
    local rxp = _G.RXP
    local my = faction()
    local fpdb = type(rxp) == "table" and type(rxp.FPDB) == "table" and rxp.FPDB[my] or {}
    local cdata = _G.RXPCData
    local known = type(cdata) == "table" and type(cdata.flightPaths) == "table" and cdata.flightPaths or {}

    local fps = {}
    local taxi = _G.C_TaxiMap
    if taxi and taxi.GetTaxiNodesForMap then
        for _, continent in ipairs(CONTINENTS) do
            for _, node in ipairs(ns.Call(taxi.GetTaxiNodesForMap, continent) or {}) do
                local id = type(node) == "table" and ns.Num(node.nodeID)
                local info = id and fpdb[id]
                if info and node.position then
                    local x, y = ns.CallMethod(node.position, "GetXY")
                    x, y = ns.Num(x), ns.Num(y)
                    local instance, wx, wy
                    if x and y then instance, wx, wy = ns.Geo.World(continent, x * 100, y * 100) end
                    if instance then
                        fps[#fps + 1] = {
                            id = id, name = tostring(info.name or id), known = known[id] and true or false,
                            instance = instance, wx = wx, wy = wy, map = continent, x = x * 100, y = y * 100,
                        }
                    end
                end
            end
        end
    end

    local transports = {}
    for n, tr in ipairs(Travel.TRANSPORTS) do
        if not tr.faction or tr.faction == my then
            local from, to = resolve(tr.from), resolve(tr.to)
            if from and to then transports[n] = { kind = tr.kind, from = from, to = to, toZone = tr.toZone } end
        end
    end

    return {
        speed = (level or 1) >= 40 and 12 or ns.Opt("speed"),
        fps = fps,
        flightTime = function(a, b)
            local t = fpdb[a] and fpdb[a][b]
            return type(t) == "number" and t or nil
        end,
        transports = transports,
    }
end

-- Travel legs for a list of picks (catch-up order), from where I stand.
-- Returns { [pick index] = legs before its accept }, and for the turn-in
-- { [pick index] = legs } when the finisher is elsewhere.
function Travel.ForPicks(picks, start, ctx)
    local before, toTurnin = {}, {}
    local cur = start
    for i, p in ipairs(picks) do
        if p.starter and p.starter.map and cur then
            local legs = Travel.Plan(cur, p.starter, ctx)
            if legs and #legs > 0 then before[i] = legs end
        end
        if p.finisher and p.starter and p.starter.map
            and not (p.finisher.map == p.starter.map and p.finisher.x == p.starter.x and p.finisher.y == p.starter.y) then
            local legs = Travel.Plan(p.starter, p.finisher, ctx)
            if legs and #legs > 0 then toTurnin[i] = legs end
        end
        cur = p.finisher or (p.starter and p.starter.map and p.starter) or cur
    end
    return before, toTurnin
end
