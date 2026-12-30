local _, ns = ...

-- The wish list ("Merkliste"): items you want – picked from a BiS site or in
-- the game – per character. For each: do you have it (bags, bank, worn), and
-- where it comes from: a quest (with a guide), a crafter in the group
-- (Craftline), a drop. The group sees each other's missing items (Group "m")
-- and the item tooltip says who wants it. Missing items can go to a
-- Craftline collection list.
--
--   SidelineCharDB.wish = { order = { itemIDs }, items = { [id] = { qty, u } } }
local Wish = {}
ns.Wish = Wish

local MAX = 60

local function lib() return _G.LibQuestieDB end

local function store()
    local c = ns.char
    if not c then return { order = {}, items = {} } end
    c.wish = type(c.wish) == "table" and c.wish or {}
    c.wish.order = type(c.wish.order) == "table" and c.wish.order or {}
    c.wish.items = type(c.wish.items) == "table" and c.wish.items or {}
    return c.wish
end

function Wish.List()
    local s, out = store(), {}
    for _, id in ipairs(s.order) do if s.items[id] then out[#out + 1] = id end end
    return out
end

function Wish.Has(id) return store().items[tonumber(id) or 0] ~= nil end
function Wish.Count() return #Wish.List() end

function Wish.Add(id, qty)
    id = tonumber(id)
    if not id or id <= 0 then return false end
    local s = store()
    if s.items[id] then return false end
    if #Wish.List() >= MAX then return false, "full" end
    s.items[id] = { qty = math.max(1, math.floor(tonumber(qty) or 1)), u = ns.Num(ns.Call(_G.time)) or 0 }
    s.order[#s.order + 1] = id
    Wish.Changed()
    return true
end

function Wish.Remove(id)
    id = tonumber(id)
    local s = store()
    if not (id and s.items[id]) then return false end
    s.items[id] = nil
    for i = #s.order, 1, -1 do if s.order[i] == id then table.remove(s.order, i) end end
    Wish.Changed()
    return true
end

-- tell the group, redraw
function Wish.Changed()
    if ns.Group and ns.Group.PublishWish then ns.Group.PublishWish() end
    if ns.UI and ns.UI.IsShown() then ns.UI.Render() end
end

---------------------------------------------------------------------------
-- have it?
---------------------------------------------------------------------------
local function equipped(id)
    local C = _G.C_Item
    local fn = (C and C.IsEquippedItem) or _G.IsEquippedItem
    return ns.IsTrue(ns.Call(fn, id))
end

-- { want, bags, bank, worn, have (all together), done, short }
function Wish.Have(id)
    local e = store().items[id]
    local want = e and e.qty or 1
    local bags, bank = ns.Needs.Where(id)
    local worn = equipped(id)
    -- worn items are not in the bags count
    local have = bags + bank + ((worn and bags == 0) and 1 or 0)
    return { want = want, bags = bags, bank = bank, worn = worn, have = have,
             done = have >= want, short = math.max(0, want - have) }
end

---------------------------------------------------------------------------
-- where it comes from
---------------------------------------------------------------------------
local function zoneOf(spawns)
    if type(spawns) ~= "table" then return nil end
    for zone in pairs(spawns) do
        local map = ns.QuestSource and ns.QuestSource.UiMapFor(zone)
        local info = map and _G.C_Map and ns.Call(_G.C_Map.GetMapInfo, map)
        local name = type(info) == "table" and ns.Plain(info.name)
        if type(name) == "string" and name ~= "" then return name end
    end
    return nil
end

-- "Name (Zone)" of up to 2 NPCs or objects that drop it
local function drops(id)
    local Q = lib()
    if not (Q and Q.Item) then return {} end
    local out = {}
    for _, npc in ipairs(ns.Call(Q.Item.npcDrops, id) or {}) do
        local name = Q.Npc and ns.Call(Q.Npc.name, npc)
        if type(name) == "string" then
            local zone = zoneOf(Q.Npc and ns.Call(Q.Npc.spawns, npc))
            out[#out + 1] = zone and (name .. " (" .. zone .. ")") or name
            if #out >= 2 then return out end
        end
    end
    for _, obj in ipairs(ns.Call(Q.Item.objectDrops, id) or {}) do
        local objects = Q.Object or Q.GameObject
        local name = objects and ns.Call(objects.name, obj)
        if type(name) == "string" then
            out[#out + 1] = name
            if #out >= 2 then return out end
        end
    end
    return out
end

function Wish.CraftlineApi()
    local a = _G.CraftlineAPI
    if type(a) == "table" and type(a.version) == "number" and a.version >= 1 and ns.Call(a.Ready) == true then return a end
    return nil
end

-- who can craft it (Craftline): { { char, prof, me } }
function Wish.Crafters(id)
    local a = Wish.CraftlineApi()
    return a and (ns.Call(a.Crafters, id) or {}) or {}
end

local function bare(name) return (tostring(name or ""):gsub("%-.*", "")) end

--[[ Every way to get it, best first:
  { { kind = "quest"|"questdone"|"questother"|"craft"|"drop"|"unknown", text, plan } } ]]
function Wish.Sources(id)
    local L = ns.L
    local out = {}
    if ns.QuestSource and ns.QuestSource.Ready() and #ns.ItemGuide.Rewards(id) > 0 then
        local plan = ns.ItemGuide.Plan(id)
        if plan.chain then
            out[#out + 1] = { kind = "quest", plan = plan,
                text = string.format(L.WISH_SRC_QUEST, ns.QuestLabel(plan.quest), #plan.chain) }
        elseif plan.done then
            out[#out + 1] = { kind = "questdone", text = L.WISH_SRC_QUEST_DONE }
        else
            out[#out + 1] = { kind = "questother", text = plan.why or L.ITEM_NOT_FOR_YOU }
        end
    end
    local crafters = Wish.Crafters(id)
    if #crafters > 0 then
        local names = {}
        for i, c in ipairs(crafters) do
            if i > 3 then break end
            names[#names + 1] = c.me and L.WISH_YOU or bare(c.char)
        end
        out[#out + 1] = { kind = "craft", crafters = crafters,
            text = string.format(L.WISH_SRC_CRAFT, table.concat(names, ", ")) }
    end
    -- vendor, drop, dungeon boss, chest … (Farm.lua); older data without a place: the drop list
    local kind, text
    if ns.Farm then kind, text = ns.Farm.Summary(id) end
    if kind and kind ~= "quest" then
        out[#out + 1] = { kind = kind, text = text, farm = true }
    else
        local d = drops(id)
        if #d > 0 then out[#out + 1] = { kind = "drop", text = string.format(L.WISH_SRC_DROP, table.concat(d, ", ")) } end
    end
    if #out == 0 then out[1] = { kind = "unknown", text = L.WISH_SRC_UNKNOWN } end
    return out
end

---------------------------------------------------------------------------
-- finding an item to add: link, ID or name (QuestieDB knows the names of
-- many items; the game knows the ones you've seen)
---------------------------------------------------------------------------
local index

local function buildIndex()
    index = {}
    local Q = lib()
    if not (Q and Q.Item and Q.Item.GetAllIds) then return end
    for _, id in ipairs(ns.Call(Q.Item.GetAllIds) or {}) do
        local name = ns.Call(Q.Item.name, id)
        if type(name) == "string" then index[#index + 1] = { id = id, low = name:lower() } end
    end
end

function Wish.Find(text, max)
    text = tostring(text or "")
    max = max or 6
    local link = text:match("|Hitem:(%d+)") or text:match("item:(%d+)")
    if link then return { tonumber(link) } end
    local id = text:match("^%s*#?(%d+)%s*$")
    if id then return { tonumber(id) } end
    local q = text:lower():gsub("^%s+", ""):gsub("%s+$", "")
    if #q < 3 then return {} end
    local out, seen = {}, {}
    -- the game finds a cached item by its exact name
    local C = _G.C_Item
    local _, gameLink = ns.Call((C and C.GetItemInfo) or _G.GetItemInfo, text)
    local direct = type(gameLink) == "string" and tonumber(gameLink:match("item:(%d+)"))
    if direct then out[1] = direct; seen[direct] = true end
    if not index then buildIndex() end
    local starts, inside = {}, {}
    for _, it in ipairs(index) do
        if not seen[it.id] then
            local at = it.low:find(q, 1, true)
            if at == 1 then starts[#starts + 1] = it.id elseif at then inside[#inside + 1] = it.id end
        end
    end
    for _, group in ipairs({ starts, inside }) do
        for _, x in ipairs(group) do
            if #out >= max then return out end
            out[#out + 1] = x
        end
    end
    return out
end

function Wish._Reset() index = nil end

---------------------------------------------------------------------------
-- the group and Craftline
---------------------------------------------------------------------------
-- my missing items, for the group
function Wish.Missing()
    local out = {}
    for _, id in ipairs(Wish.List()) do
        if not Wish.Have(id).done then out[#out + 1] = id end
    end
    return out
end

-- who wants an item: { "Du", "Thorin" }
function Wish.WantedBy(id)
    local out = {}
    if Wish.Has(id) and not Wish.Have(id).done then out[#out + 1] = ns.L.WISH_YOU end
    for who, p in pairs(ns.Group and ns.Group.Peers() or {}) do
        if p.wish and p.wish[id] then out[#out + 1] = who end
    end
    table.sort(out, function(a, b)
        if a == ns.L.WISH_YOU then return b ~= ns.L.WISH_YOU end
        if b == ns.L.WISH_YOU then return false end
        return a < b
    end)
    return out
end

local function me() return bare(ns.Plain(ns.Call(_G.UnitName, "player")) or "?") end

--[[ Puts items on a Craftline collection list "Sideline: <name>" (made or
  kept in step: exact amounts, lines no longer sent go). items = { { id, qty } }.
  Returns the number of lines, or nil + reason ("nocraftline"/"empty"). ]]
function Wish.ToCraftline(name, items, open)
    local a = Wish.CraftlineApi()
    if not a then return nil, "nocraftline" end
    if #items == 0 then return nil, "empty" end
    local listId = ns.Call(a.SetList, "Sideline: " .. name, items, { replace = true })
    if not listId then return nil, "nocraftline" end
    if open then ns.Call(a.ShowList, listId) end
    return #items
end

-- my missing items that can be bought or farmed: { { id, count } }
function Wish.Farmable()
    local out = {}
    for _, id in ipairs(Wish.List()) do
        local h = Wish.Have(id)
        if not h.done then
            for _, s in ipairs(Wish.Sources(id)) do
                if s.farm then out[#out + 1] = { id = id, count = h.short }; break end
            end
        end
    end
    return out
end

-- my missing wish items to Craftline
function Wish.SendToCraftline(open)
    local L = ns.L
    local items = {}
    for _, id in ipairs(Wish.List()) do
        local h = Wish.Have(id)
        if not h.done then items[#items + 1] = { id = id, qty = h.short } end
    end
    local n, why = Wish.ToCraftline(me(), items, open)
    if n then ns.Print(string.format(L.WISH_CRAFTLINE_DONE, n, "Sideline: " .. me()))
    else ns.Print(why == "empty" and L.WISH_CRAFTLINE_EMPTY or L.WISH_NO_CRAFTLINE) end
    return n
end

-- what a guide wants you to bring (still missing) to Craftline
function Wish.BringToCraftline(guide, open)
    local L = ns.L
    local items = {}
    for _, b in ipairs(ns.Dungeons.Bring(guide)) do
        local short = b.count - b.have - b.bank
        if short > 0 and not b.door then items[#items + 1] = { id = b.item, qty = short } end
    end
    local name = guide.title()
    local n, why = Wish.ToCraftline(name, items, open)
    if n then ns.Print(string.format(L.WISH_CRAFTLINE_DONE, n, "Sideline: " .. name))
    else ns.Print(why == "empty" and L.WISH_CRAFTLINE_EMPTY or L.WISH_NO_CRAFTLINE) end
    return n
end

---------------------------------------------------------------------------
-- the item tooltip: "Merkliste: Du, Thorin"
---------------------------------------------------------------------------
function Wish.TipLine(id)
    if not (ns.db and ns.Opt("wishTip")) then return nil end
    id = tonumber(id)
    if not id then return nil end
    local who = Wish.WantedBy(id)
    if #who == 0 then return nil end
    return string.format(ns.L.WISH_TIP_LINE, table.concat(who, ", "))
end

local hooked = false
function Wish.HookTooltip()
    if hooked then return end
    local function add(tip, id)
        local line = Wish.TipLine(id)
        if line and tip and tip.AddLine then tip:AddLine(line, 0.31, 0.76, 0.97) end
    end
    local TDP, Enum = _G.TooltipDataProcessor, _G.Enum
    if TDP and TDP.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        hooked = true
        TDP.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data)
            add(tip, ns.Num(type(data) == "table" and data.id or nil))
        end)
        return
    end
    local gt = _G.GameTooltip
    if gt and gt.HookScript and gt.GetItem then
        hooked = true
        gt:HookScript("OnTooltipSetItem", function(tip)
            local _, link = tip:GetItem()
            link = ns.Plain(link)
            add(tip, type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil)
        end)
    end
end

return Wish
