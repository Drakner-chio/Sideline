local _, ns = ...

-- Where an item comes from, and a farm guide for a few items: buy them at the
-- vendor, kill the mobs that drop them, a note for dungeon bosses, chests,
-- quest rewards and world drops. Data from QuestieDB (vendors, npcDrops,
-- objectDrops, questRewards). Used by the wish list and by Craftline's
-- recipe finder (SidelineAPI.FarmGuide).
local Farm = {}
ns.Farm = Farm

Farm.WORLD = 12          -- dropped by more NPCs than this: a world drop
Farm.MAX_ITEMS = 25
Farm.MAX_MOBS = 3

local DUNGEON_TYPE = 4   -- Enum.UIMapType.Dungeon

local function lib() return ns.QuestSource and ns.QuestSource.Ready() and _G.LibQuestieDB or nil end

local function myFaction()
    return ns.Plain(ns.Call(_G.UnitFactionGroup, "player")) == "Alliance" and "A" or "H"
end

-- the map's name and whether it is a dungeon (raid, instance)
local function mapInfo(map)
    local info = map and _G.C_Map and ns.Call(_G.C_Map.GetMapInfo, map)
    if type(info) ~= "table" then return nil, false end
    local kind = ns.Num(info.mapType)
    return ns.Plain(info.name), kind == DUNGEON_TYPE
end

local function npc(Q, id, from)
    local name = ns.Call(Q.Npc.name, id)
    if type(name) ~= "string" then return nil end
    local pts = ns.QuestSource.NpcPoints(id)
    local pt = from and ns.QuestSource.Nearest(pts, from) or pts[1]
    local zone, dungeon = mapInfo(pt and pt.map)
    return { id = id, name = name, point = pt, zone = zone, dungeon = dungeon,
             faction = tostring(ns.Call(Q.Npc.friendlyToFaction, id) or "") }
end

--[[ Where an item comes from:
  { vendors = { npc… }, drops = { npc… }, world = n (dropped by n NPCs),
    objects = { names }, quests = { ids } }  – or nil without QuestieDB.
  Vendors of the other faction are left out. ]]
function Farm.Sources(item, from)
    local Q = lib()
    item = tonumber(item)
    if not (Q and Q.Item and item) then return nil end
    from = from or (ns.Geo and ns.Geo.Player())
    local out = { vendors = {}, drops = {}, objects = {}, quests = {} }
    local mine = myFaction()
    for _, id in ipairs(ns.Call(Q.Item.vendors, item) or {}) do
        local v = npc(Q, id, from)
        if v and (v.faction == "" or v.faction:find(mine, 1, true)) then out.vendors[#out.vendors + 1] = v end
    end
    local drops = ns.Call(Q.Item.npcDrops, item) or {}
    if #drops > Farm.WORLD then
        out.world = #drops
    else
        for _, id in ipairs(drops) do
            local d = npc(Q, id, from)
            if d then out.drops[#out.drops + 1] = d end
        end
    end
    local objects = Q.Object or Q.GameObject
    for _, id in ipairs(ns.Call(Q.Item.objectDrops, item) or {}) do
        local name = objects and ns.Call(objects.name, id)
        if type(name) == "string" then out.objects[#out.objects + 1] = name end
    end
    for _, q in ipairs(ns.Call(Q.Item.questRewards, item) or {}) do out.quests[#out.quests + 1] = q end
    -- nearest first
    local function byDistance(a, b)
        local da = from and a.point and ns.Geo.Distance(from, a.point)
        local db = from and b.point and ns.Geo.Distance(from, b.point)
        if da and db then return da < db end
        if da or db then return da ~= nil end
        return a.id < b.id
    end
    table.sort(out.vendors, byDistance)
    table.sort(out.drops, byDistance)
    return out
end

-- one line for the wish list: "Händler: X (Zone)" …
function Farm.Summary(item)
    local L = ns.L
    local s = Farm.Sources(item)
    if not s then return nil end
    local function where(e) return e.zone and (e.name .. " (" .. e.zone .. ")") or e.name end
    if s.vendors[1] then return "vendor", string.format(L.FARM_SRC_VENDOR, where(s.vendors[1])) end
    local open, dungeon = {}, {}
    for _, d in ipairs(s.drops) do
        if d.dungeon then dungeon[#dungeon + 1] = d else open[#open + 1] = d end
    end
    if open[1] then return "drop", string.format(L.FARM_SRC_DROP, where(open[1])) end
    if dungeon[1] then return "dungeon", string.format(L.FARM_SRC_DUNGEON, where(dungeon[1])) end
    if s.objects[1] then return "object", string.format(L.FARM_SRC_OBJECT, s.objects[1]) end
    if s.quests[1] then return "quest", string.format(L.FARM_SRC_QUEST, ns.QuestLabel(s.quests[1])) end
    if s.world then return "world", string.format(L.FARM_SRC_WORLD, s.world) end
    return nil
end

---------------------------------------------------------------------------
-- the farm guide
---------------------------------------------------------------------------
local function clean(s) return (tostring(s or ""):gsub("|", "")) end
local function loot(n) return "|cRXP_LOOT_" .. clean(n) .. "|r" end
local function friendly(n) return "|cRXP_FRIENDLY_" .. clean(n) .. "|r" end
local function enemy(n) return "|cRXP_ENEMY_" .. clean(n) .. "|r" end
local function pick(n) return "|cRXP_PICK_" .. clean(n) .. "|r" end
local function arg(n) return (clean(n):gsub("[;,]", "")) end

--[[ One route stop for an item: { kind = "note", point, lines } – done when
  the item is in the bags. nil, reason when QuestieDB knows no source. ]]
function Farm.Stop(item, count, from)
    local L = ns.L
    local s = Farm.Sources(item, from)
    if not s then return nil, "nodata" end
    count = math.max(1, math.floor(tonumber(count) or 1))
    local name = ns.Needs.ItemPlainName(item) or ("#" .. item)
    local collect = string.format("    .collect %d,%d >>", item, count)
    local v = s.vendors[1]
    if v then
        local lines = { collect .. string.format(L.G_FARM_BUY, loot(name), friendly(v.name)), "    .target " .. arg(v.name) }
        return { kind = "note", point = v.point, lines = lines, item = item }
    end
    local open, dungeon = {}, {}
    for _, d in ipairs(s.drops) do
        if d.dungeon or not d.point then dungeon[#dungeon + 1] = d else open[#open + 1] = d end
    end
    if open[1] then
        -- the nearest mob, and others of the drop list close to it
        local mobs = { open[1].name }
        for i = 2, #open do
            if #mobs >= Farm.MAX_MOBS then break end
            local d = ns.Geo.Distance(open[1].point, open[i].point)
            if d and d <= 400 then mobs[#mobs + 1] = open[i].name end
        end
        local shown = {}
        for i, m in ipairs(mobs) do shown[i] = enemy(m) end
        local lines = { collect .. string.format(L.G_FARM_LOOT, table.concat(shown, ", "), loot(name)) }
        local args = {}
        for i, m in ipairs(mobs) do args[i] = arg(m) end
        lines[#lines + 1] = "    .mob " .. table.concat(args, ";")
        return { kind = "note", point = open[1].point, lines = lines, item = item }
    end
    if dungeon[1] then
        local d = dungeon[1]
        return { kind = "note", item = item, lines = {
            collect .. string.format(L.G_FARM_DUNGEON, d.zone or L.FARM_A_DUNGEON, enemy(d.name), loot(name)) } }
    end
    if s.objects[1] then
        return { kind = "note", item = item, lines = { collect .. string.format(L.G_FARM_OBJECT, pick(s.objects[1]), loot(name)) } }
    end
    if s.quests[1] then
        return { kind = "note", item = item, lines = { collect .. string.format(L.G_FARM_QUEST, loot(name), ns.QuestLabel(s.quests[1])) } }
    end
    if s.world then
        return { kind = "note", item = item, lines = { collect .. string.format(L.G_FARM_WORLD, loot(name)) } }
    end
    return nil, "nosource"
end

--[[ A farm guide for items = { { id, count } } (up to MAX_ITEMS), named
  after title. Returns true, or false + reason. ]]
function Farm.Start(items, title)
    local L = ns.L
    if not lib() then ns.Print(L.NOT_READY); return false, "nodata" end
    local from = ns.Geo.Player()
    local stops, none, ids = {}, {}, {}
    for i, it in ipairs(items or {}) do
        if i > Farm.MAX_ITEMS then break end
        local id = tonumber(type(it) == "table" and (it.id or it[1]) or it)
        local n = type(it) == "table" and (it.count or it.qty or it[2]) or 1
        if id then
            local st = Farm.Stop(id, n, from)
            if st then stops[#stops + 1] = st; ids[#ids + 1] = id
            else none[#none + 1] = ns.Needs.ItemPlainName(id) or ("#" .. id) end
        end
    end
    if #none > 0 then ns.Print(string.format(L.FARM_NO_SOURCE, table.concat(none, ", "))) end
    if #stops == 0 then return false, "nosource" end
    local ok = ns.StartGuide({}, "farm", nil, { extra = stops, title = title or L.FARM_TITLE, keyIds = ids })
    if ok then ns.Print(string.format(L.FARM_STARTED, #stops)) end
    return ok
end

---------------------------------------------------------------------------
-- for other addons (Craftline's recipe finder)
--   SidelineAPI.version              -> 1
--   SidelineAPI.Ready()              -> QuestieDB loaded
--   SidelineAPI.FarmGuide(items, title) -> true | false, reason
--       items = { { id = itemID, count = n } }
---------------------------------------------------------------------------
local API = { version = 1 }
SidelineAPI = API
function API.Ready() return lib() ~= nil end
function API.FarmGuide(items, title) return Farm.Start(items, title) end

return Farm
