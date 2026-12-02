local _, ns = ...

-- Map positions via the game's own C_Map API (no Questie/HereBeDragons needed).
-- Coordinates are 0-100 like QuestieDB; world positions are in yards.
local Geo = {}
ns.Geo = Geo

local function xy(vec)
    if type(vec) ~= "table" and type(vec) ~= "userdata" then return nil end
    local x, y = ns.CallMethod(vec, "GetXY")
    return ns.Num(x), ns.Num(y)
end

-- World position of a map point: instance, wx, wy (or nil).
function Geo.World(map, x, y)
    local cmap = _G.C_Map
    local vector = _G.CreateVector2D
    if not (cmap and cmap.GetWorldPosFromMapPos and vector) then return nil end
    local pos = ns.Call(vector, x / 100, y / 100)
    if not pos then return nil end
    local instance, world = ns.Call(cmap.GetWorldPosFromMapPos, map, pos)
    instance = ns.Num(instance)
    local wx, wy = xy(world)
    if not (instance and wx and wy) then return nil end
    return instance, wx, wy
end

-- Player position: { map, x, y, instance, wx, wy } or nil (e.g. in instances).
function Geo.Player()
    local cmap = _G.C_Map
    if not cmap then return nil end
    local map = ns.Num(ns.Call(cmap.GetBestMapForUnit, "player"))
    if not map then return nil end
    local pos = ns.Call(cmap.GetPlayerMapPosition, map, "player")
    local x, y = xy(pos)
    if not (x and y) then return nil end
    x, y = x * 100, y * 100
    local instance, wx, wy = Geo.World(map, x, y)
    if not instance then return nil end
    return { map = map, x = x, y = y, instance = instance, wx = wx, wy = wy }
end

function Geo.Distance(a, b)
    if not (a and b and a.instance and b.instance) or a.instance ~= b.instance then return nil end
    local dx, dy = a.wx - b.wx, a.wy - b.wy
    return math.sqrt(dx * dx + dy * dy)
end
