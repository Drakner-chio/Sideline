local _, ns = ...

-- What each tab shows, as plain data (no frames), so it can be tested:
-- { message, rows = { { text, info, tip = {lines}, onClick, color } }, buttons = { { label, onClick, enabled } } }
local Views = {}
ns.Views = Views

local GREEN, ORANGE, RED, GREY, BLUE = "7ee08a", "f2b84d", "ff6060", "9aa0aa", "4fc3f7"
local function col(hex, text) return "|cff" .. hex .. text .. "|r" end

local function label(id) return ns.QuestLabel(id) end

local function names(ids, max)
    max = max or 3
    local out = {}
    for i = 1, math.min(#ids, max) do out[i] = label(ids[i]) end
    local more = #ids > max and (" " .. string.format(ns.L.MORE_HOVER, #ids - max)) or ""
    return table.concat(out, ", ") .. more
end

-- "1 quest" / "2 quests"
local function count(n, one, many) return string.format(n == 1 and one or many, n) end

local function distText(c)
    if c.dist then return string.format(ns.L.DIST_YD, math.floor(c.dist + 0.5)) end
    return ns.L.DIST_UNKNOWN
end

local function isLeader() return ns.Group and ns.Group.IsLeader() end

---------------------------------------------------------------------------
-- what to do when a tab has nothing to show
local function hintFor(message)
    local L = ns.L
    if message == L.NO_GUIDE then return L.HINT_NO_GUIDE end
    if message == L.NO_RXP then return L.HINT_NO_RXP end
    if message == L.NO_QUESTIEDB or message == L.OLD_QUESTIEDB then return L.HINT_QUESTIEDB end
    if message == L.INDEXING then return L.HINT_INDEXING end
    if message == L.IN_SIDELINE then return L.HINT_IN_SIDELINE end
    return nil
end
Views.HintFor = hintFor

function Views.gaps()
    local L, st = ns.L, ns.state or {}
    local v = { message = st.message or "", rows = {}, buttons = {} }
    v.hint = hintFor(st.message) or (st.gap == nil and L.HINT_NO_GAP or nil)
    for _, c in ipairs(st.picks or {}) do
        v.rows[#v.rows + 1] = {
            text = string.format(L.ROW, c.level or 0, c.name),
            info = string.format(L.ROW_INFO, ns.FormatNumber(c.xp), distText(c), ns.FormatNumber(c.perMinute or 0)),
            tip = { c.name, string.format(L.ROW_INFO, ns.FormatNumber(c.xp), distText(c), ns.FormatNumber(c.perMinute or 0)) },
            onClick = function() ns.Diagram.Open(c.questId) end,
        }
    end
    local picks = st.picks or {}
    if #picks > 0 then
        if st.missing then
            v.summary = string.format(L.COVERS, #picks, ns.FormatNumber(st.total), ns.FormatNumber(st.missing))
        else
            v.summary = string.format(L.COVERS_FREE, #picks, ns.FormatNumber(st.total))
        end
    end
    v.buttons[1] = { label = L.START, onClick = ns.StartPlan, enabled = #picks > 0 }
    if isLeader() then
        v.buttons[2] = { label = L.START_GROUP, onClick = ns.Group.StartFillers, enabled = true,
                         tip = L.GROUP_START_FILL_TIP }
    end
    v.buttons[#v.buttons + 1] = { label = L.REFRESH, onClick = function() ns.Refresh(true) end, enabled = true }
    return v
end

---------------------------------------------------------------------------
function Views.check()
    local L = ns.L
    local check = ns.check or ns.RunGuideCheck() or {}
    local v = { rows = {}, buttons = {} }
    if not check.result then
        v.message = check.message or L.NO_GUIDE
        v.hint = hintFor(v.message)
        return v
    end
    local r = check.result
    if #r.blocked + #r.skipped == 0 then
        v.message = string.format(L.CHECK_OK, check.label)
    else
        v.message = string.format(L.CHECK_HEAD, check.label, #r.blocked, #r.skipped)
    end
    for _, b in ipairs(r.blocked) do
        local tip = { label(b.questId), string.format(L.CHECK_STEP, b.step), L.CHECK_FIRST }
        for _, id in ipairs(b.missing) do
            tip[#tip + 1] = string.format("  [%d] %s", ns.QuestSource.QuestLevel(id) or 0, label(id))
        end
        tip[#tip + 1] = L.CLICK_CHAIN
        v.rows[#v.rows + 1] = {
            text = col(RED, label(b.questId)) .. col(GREY, "  · " .. string.format(L.CHECK_STEP, b.step)),
            info = string.format(L.CHECK_MISSING, #b.missing, names(b.missing, 2)),
            tip = tip,
            onClick = function() ns.Diagram.Open(b.questId) end,
        }
    end
    for _, s in ipairs(r.skipped) do
        v.rows[#v.rows + 1] = {
            text = col(ORANGE, label(s.questId)) .. col(GREY, "  · " .. string.format(L.CHECK_STEP, s.useStep)),
            info = s.step and string.format(L.CHECK_SKIPPED, s.step) or L.CHECK_NOT_TAKEN,
            tip = { label(s.questId), s.step and string.format(L.CHECK_SKIPPED, s.step) or L.CHECK_NOT_TAKEN,
                    string.format(L.CHECK_NEEDED_AT, s.useStep), L.CHECK_CATCHUP_HINT },
            onClick = function() ns.Diagram.Open(s.questId) end,
        }
    end
    for _, n in ipairs(check.notPossible or {}) do
        v.rows[#v.rows + 1] = {
            text = col(GREY, label(n.questId)),
            info = L["WHY_" .. tostring(n.why)] or L.WHY_requirement,
        }
    end
    local catchup = #(check.list or {})
    if catchup > 0 then
        local levels = check.minLevel and (check.minLevel == check.maxLevel and tostring(check.minLevel)
            or (check.minLevel .. "–" .. check.maxLevel)) or "?"
        v.summary = string.format(L.CATCHUP_SUMMARY, catchup, levels, ns.FormatNumber(check.xp or 0))
    end
    v.buttons[1] = { label = L.CATCHUP, onClick = ns.StartCatchUp, enabled = catchup > 0, tip = L.CATCHUP_TIP }
    if isLeader() then
        v.buttons[2] = { label = L.CATCHUP_GROUP, onClick = ns.Group.StartCatchUp,
                         enabled = #ns.Group.CatchUpUnion() > 0, tip = L.GROUP_START_CATCHUP_TIP }
    end
    v.buttons[#v.buttons + 1] = { label = L.TURNIN_BTN, onClick = ns.StartTurnIns, enabled = true, tip = L.TURNIN_TIP }
    v.buttons[#v.buttons + 1] = { label = L.RECHECK, enabled = true,
        onClick = function() ns.RunGuideCheck(); ns.UI.Render() end }
    return v
end

---------------------------------------------------------------------------
local STATE_COLOR = { done = GREEN, active = BLUE, open = "ffffff", locked = GREY }

function Views.QuestRow(id, data)
    local L = ns.L
    local state = ns.Chains.State(id, data, data.done, data.active)
    local step, len = ns.Chains.Position(id, data)
    local level = ns.QuestSource.QuestLevel(id) or 0
    local info = L["STATE_" .. state]
    if len > 1 then info = info .. "  ·  " .. string.format(L.CHAIN_POS, step, len) end
    return {
        text = col(STATE_COLOR[state], string.format("[%d] %s", level, label(id))) .. col(GREY, "  #" .. id),
        info = info,
        tip = { label(id), info, L.CLICK_CHAIN, L.CLICK_CHAIN_GUIDE },
        onClick = function() ns.Diagram.Open(id) end,
    }
end

function Views.search()
    local L = ns.L
    local v = { rows = {}, buttons = {}, search = true }
    local text = ns.UI.searchText or ""
    if not ns.QuestSource.IndexReady() then v.message = L.INDEXING; return v end
    if text == "" then v.message = L.SEARCH_HINT; return v end
    local ids = ns.QuestSource.Search(text, 40)
    local data = ns.QuestData()
    for _, id in ipairs(ids) do v.rows[#v.rows + 1] = Views.QuestRow(id, data) end
    v.message = #ids == 0 and L.SEARCH_NONE or count(#ids, L.SEARCH_COUNT_ONE, L.SEARCH_COUNT)
    return v
end

---------------------------------------------------------------------------
-- An item for a row: icon, name in its quality colour. Items the client
-- hasn't seen yet have no name: then QuestieDB's, and ask the server – the
-- window is drawn again when it answers (Main: GET_ITEM_INFO_RECEIVED).
local QUALITY = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000", "e6cc80" }
local function itemName(id)
    local C = _G.C_Item
    local name = ns.Plain(ns.Call(C and C.GetItemNameByID, id))
    if type(name) ~= "string" then name = ns.Plain(ns.Call(_G.GetItemInfo, id)) end
    if type(name) ~= "string" then
        if C and C.RequestLoadItemDataByID then ns.Call(C.RequestLoadItemDataByID, id) end
        name = ns.Needs.ItemPlainName(id)
    end
    if type(name) ~= "string" then return "#" .. id end
    local q = ns.Num(ns.Call(C and C.GetItemQualityByID, id))
    local icon = ns.Plain(ns.Call(C and C.GetItemIconByID, id))
    local text = q and QUALITY[q] and ("|cff" .. QUALITY[q] .. name .. "|r") or name
    if icon and (type(icon) == "number" or type(icon) == "string") then text = "|T" .. icon .. ":14:14|t " .. text end
    return text
end

function Views.BagReason(r)
    local L = ns.L
    if r.kind == "active" then return string.format(L.BAG_ACTIVE, label(r.quest))
    elseif r.kind == "guide" then
        if r.quest then return string.format(L.BAG_GUIDE_QUEST, label(r.quest), tostring(r.where)) end
        return string.format(L.BAG_GUIDE, tostring(r.where))
    elseif r.kind == "group" then return string.format(L.BAG_GROUP, table.concat(r.who, ", "), label(r.quest))
    elseif r.kind == "starts" then return string.format(L.BAG_STARTS, label(r.quest))
    elseif r.kind == "done" then return L.BAG_DONE
    elseif r.kind == "open" then return string.format(L.BAG_OPEN, label(r.quest)) end
    return L.BAG_UNKNOWN
end

function Views.bags()
    local L = ns.L
    local bags = ns.bags or ns.RunBagCheck()
    local v = { rows = {}, buttons = {} }
    if bags.message then v.message = bags.message; v.hint = hintFor(bags.message); return v end
    local STATUS = {
        keep = { ORANGE, L.BAG_KEEP }, starts = { BLUE, L.BAG_START },
        optional = { "d8d8d8", L.BAG_OPTIONAL }, safe = { GREEN, L.BAG_SAFE },
    }
    -- first: what the coming quests want you to bring (Needs.lua)
    local NEED = { ok = { GREEN, L.NEED_OK }, bank = { ORANGE, L.NEED_BANK },
                   short = { ORANGE, L.NEED_SHORT }, missing = { RED, L.NEED_MISSING_SHORT } }
    local needs = ns.Needs.List()
    if #needs > 0 then
        v.rows[#v.rows + 1] = { text = col(BLUE, L.NEED_HEAD), info = "" }
        for _, nd in ipairs(needs) do
            local st = NEED[nd.status]
            v.rows[#v.rows + 1] = {
                text = col(st[1], st[2]) .. "  " .. ns.Needs.ItemName(nd.item) .. (nd.count > 1 and (" x" .. nd.count) or ""),
                info = ns.QuestLabel(nd.questId),
                tip = { ns.Needs.ItemName(nd.item), ns.QuestLabel(nd.questId),
                        nd.kind == "start" and L.NEED_TIP_START or L.NEED_TIP_BRING,
                        string.format(L.NEED_TIP_COUNT, nd.count, nd.bags, nd.bank) },
            }
        end
    end
    local n = { keep = 0, starts = 0, optional = 0, safe = 0 }
    for _, b in ipairs(bags.list) do
        n[b.status] = n[b.status] + 1
        local st = STATUS[b.status]
        local reasons = {}
        for i, r in ipairs(b.reasons) do reasons[i] = Views.BagReason(r) end
        local tip = { itemName(b.itemId), st[2] }
        for _, r in ipairs(reasons) do tip[#tip + 1] = r end
        if b.status == "optional" then tip[#tip + 1] = L.BAG_OPTIONAL_TIP end
        v.rows[#v.rows + 1] = {
            text = col(st[1], st[2]) .. "  " .. itemName(b.itemId) .. (b.count > 1 and (" x" .. b.count) or ""),
            info = reasons[1] or "",
            tip = tip,
        }
    end
    if #bags.list == 0 then
        v.message = L.BAG_NONE
    else
        local parts = {}
        if n.keep > 0 then parts[#parts + 1] = string.format(L.BAG_N_KEEP, n.keep) end
        if n.starts > 0 then parts[#parts + 1] = count(n.starts, L.BAG_N_STARTS_ONE, L.BAG_N_STARTS) end
        if n.optional > 0 then parts[#parts + 1] = string.format(L.BAG_N_OPTIONAL, n.optional) end
        if n.safe > 0 then parts[#parts + 1] = count(n.safe, L.BAG_N_SAFE_ONE, L.BAG_N_SAFE) end
        v.message = count(#bags.list, L.BAG_HEAD_ONE, L.BAG_HEAD) .. " " .. table.concat(parts, ", ")
    end
    v.buttons[1] = { label = L.REFRESH, enabled = true, onClick = function() ns.RunBagCheck(); ns.UI.Render() end }
    v.buttons[2] = { label = L.TURNIN_BTN, onClick = ns.StartTurnIns, enabled = true, tip = L.TURNIN_TIP }
    return v
end

---------------------------------------------------------------------------
-- chains of the zone I'm in
function Views.ZoneChains(area, data)
    local seen, chains = {}, {}
    for id, e in pairs(ns.QuestSource.Entries()) do
        if e.zone == area and not seen[id] then
            local depth = ns.Chains.Component(id, data)
            local members, done, first, firstDepth = 0, 0, nil, math.huge
            for q, d in pairs(depth) do
                seen[q] = true
                members = members + 1
                if data.done(q) then done = done + 1 end
                if d < firstDepth or (d == firstDepth and q < first) then first, firstDepth = q, d end
            end
            if members >= 2 then chains[#chains + 1] = { first = first, size = members, done = done } end
        end
    end
    table.sort(chains, function(a, b)
        local la, lb = ns.QuestSource.QuestLevel(a.first) or 0, ns.QuestSource.QuestLevel(b.first) or 0
        if la ~= lb then return la < lb end
        return a.first < b.first
    end)
    return chains
end

function Views.chains()
    local L = ns.L
    local v = { rows = {}, buttons = {} }
    if not ns.QuestSource.IndexReady() then v.message = L.INDEXING; v.hint = L.HINT_INDEXING; return v end
    local player = ns.Geo.Player()
    local area = player and ns.QuestSource.AreaFor(player.map)
    if not area then v.message = L.NO_POSITION; return v end
    local data = ns.QuestData()
    data.ok = function(q) return data.done(q) end
    local chains = Views.ZoneChains(area, data)
    for _, c in ipairs(chains) do
        local color = c.done == c.size and GREEN or (c.done > 0 and BLUE or "ffffff")
        v.rows[#v.rows + 1] = {
            text = col(color, string.format("[%d] %s", ns.QuestSource.QuestLevel(c.first) or 0, label(c.first))),
            info = string.format(L.CHAIN_INFO, c.size, c.done),
            tip = { label(c.first), string.format(L.CHAIN_INFO, c.size, c.done), L.CLICK_CHAIN },
            onClick = function() ns.Diagram.Open(c.first) end,
        }
    end
    v.message = #chains == 0 and L.CHAINS_NONE or count(#chains, L.CHAINS_HEAD_ONE, L.CHAINS_HEAD)
    return v
end

---------------------------------------------------------------------------
-- extra guides (Dungeons.lua): a list with search and a filter by kind;
-- a click opens one – what it's for, what to bring, load it
local KINDS = { "all", "dungeon", "quests", "gear" }
local KIND_COLOR = { dungeon = ORANGE, quests = BLUE, gear = GREEN }

local function guideDetail(d, v)
    local L = ns.L
    v.message = d.about()
    v.rows[#v.rows + 1] = {
        text = col(KIND_COLOR[d.kind] or BLUE, d.title()),
        info = L["GUIDE_KIND_" .. (d.kind or "quests")] .. " · " .. string.format(L.DUNGEON_LEVEL, d.level),
        tip = { d.title(), d.about(), L.DUNGEON_TIP },
        onClick = function() ns.Dungeons.Start(d.key) end,
    }
    local bring = ns.Dungeons.Bring(d)
    if #bring > 0 then v.rows[#v.rows + 1] = { text = col(BLUE, L.GUIDE_BRING), info = "" } end
    local doorOk, doorRows = false, {}
    for _, b in ipairs(bring) do
        local status
        if b.have >= b.count then status = col(GREEN, L.NEED_OK)
        elseif b.have + b.bank >= b.count then status = col(ORANGE, L.NEED_BANK)
        elseif b.have > 0 then status = col(ORANGE, L.NEED_SHORT)
        else status = col(b.door and GREY or RED, L.NEED_MISSING_SHORT) end
        local row = {
            text = "   " .. status .. "  " .. itemName(b.item) .. (b.count > 1 and (" x" .. b.count) or ""),
            info = b.door and L.DUNGEON_DOOR or (b.one and L.DUNGEON_ONE or ""),
            tip = { itemName(b.item), string.format(L.NEED_TIP_COUNT, b.count, b.have, b.bank),
                    b.door and L.DUNGEON_DOOR_TIP or (b.one and L.DUNGEON_ONE_TIP) or nil },
        }
        if b.door then
            if b.have >= b.count then doorOk = true end
            doorRows[#doorRows + 1] = row
        else
            v.rows[#v.rows + 1] = row
        end
    end
    local _, class = ns.Call(_G.UnitClass, "player")
    if #doorRows > 0 and ns.Plain(class) == "ROGUE" then doorOk = true end
    for _, r in ipairs(doorRows) do v.rows[#v.rows + 1] = r end
    if doorOk then v.rows[#v.rows + 1] = { text = "   " .. col(GREEN, L.DUNGEON_DOOR_OK), info = "" } end
    if not ns.Dungeons.Ready(d) then v.rows[#v.rows + 1] = { text = "   " .. col(GREY, L.NOT_READY), info = "" } end
    v.buttons[1] = { label = L.DUNGEON_START, enabled = ns.Dungeons.Ready(d), tip = L.DUNGEON_TIP,
                     onClick = function() ns.Dungeons.Start(d.key) end }
    v.buttons[2] = { label = L.GUIDE_BACK, enabled = true,
                     onClick = function() ns.UI.guideSel = nil; ns.UI.offset = 0; ns.UI.Render() end }
    -- what's still missing to a Craftline collection list (to gather or craft with the group)
    if #bring > 0 then
        v.buttons[3] = { label = L.WISH_TO_CRAFTLINE, enabled = ns.Wish.CraftlineApi() ~= nil, primary = false,
                         tip = { L.WISH_TO_CRAFTLINE, ns.Wish.CraftlineApi() and L.GUIDE_CRAFTLINE_TIP or L.WISH_NO_CRAFTLINE },
                         onClick = function() ns.Wish.BringToCraftline(d, true) end }
    end
end

function Views.dungeons()
    local L = ns.L
    local v = { rows = {}, buttons = {} }
    local UI = ns.UI
    local sel = UI.guideSel and ns.Dungeons.Get(UI.guideSel)
    if sel then guideDetail(sel, v); return v end

    v.search = true
    local filter = UI.guideFilter or "all"
    local words = {}
    for w in tostring(UI.guideText or ""):lower():gmatch("%S+") do words[#words + 1] = w end
    local shown = 0
    for _, d in ipairs(ns.Dungeons.LIST) do
        local hay = ns.Dungeons.SearchText(d)
        local ok = filter == "all" or d.kind == filter
        for _, w in ipairs(words) do if ok and not hay:find(w, 1, true) then ok = false end end
        if ok then
            shown = shown + 1
            local ready = ns.Dungeons.Ready(d)
            v.rows[#v.rows + 1] = {
                text = col(KIND_COLOR[d.kind] or BLUE, d.title()) .. "  " .. col(GREY, string.format(L.DUNGEON_LEVEL, d.level)),
                info = L["GUIDE_KIND_" .. (d.kind or "quests")] .. (ready and "" or (" · " .. L.NOT_READY)) .. " – " .. d.about(),
                tip = { d.title(), d.about(), L.GUIDE_OPEN },
                onClick = function() UI.guideSel = d.key; UI.offset = 0; UI.Render() end,
            }
        end
    end
    -- an item typed (or shift-clicked) in: a guide for it, built from its quest chain
    local items = (UI.guideText or "") ~= "" and ns.ItemGuide.Find(UI.guideText, 6) or {}
    for _, id in ipairs(items) do
        local plan = ns.ItemGuide.Plan(id)
        local name = ns.Needs.ItemPlainName(id) or ("#" .. id)
        local info
        if plan.chain then
            info = string.format(L.ITEM_ROW_INFO, ns.QuestLabel(plan.quest), #plan.chain)
        else
            info = plan.why or L.ITEM_NO_QUEST
        end
        v.rows[#v.rows + 1] = {
            text = col(plan.chain and GREEN or GREY, string.format(L.ITEM_ROW, name)),
            info = info,
            tip = { name, info, plan.chain and L.ITEM_TIP or nil },
            onClick = plan.chain and function() ns.ItemGuide.Start(id) end or nil,
        }
        shown = shown + 1
    end
    v.message = shown == 0 and L.GUIDE_NONE or L.DUNGEONS_HEAD
    for i, k in ipairs(KINDS) do
        v.buttons[i] = { label = L["GUIDE_FILTER_" .. k], enabled = true, primary = (filter == k),
                         onClick = function() UI.guideFilter = k; UI.offset = 0; UI.Render() end }
    end
    return v
end

---------------------------------------------------------------------------
-- the wish list (Wish.lua): add by name, ID or link; mine with have/where
-- from; what the group still misses. A click opens one item.
local SRC_COLOR = { quest = GREEN, questdone = GREY, questother = GREY, craft = BLUE, drop = ORANGE, unknown = GREY,
                    vendor = GREEN, dungeon = ORANGE, object = ORANGE, world = GREY }

local function haveText(h)
    local L = ns.L
    if h.done then return col(GREEN, h.worn and L.WISH_WORN or L.NEED_OK) end
    if h.have > 0 and h.bags + (h.worn and 1 or 0) >= h.want then return col(GREEN, L.NEED_OK) end
    if h.bank > 0 then return col(ORANGE, L.NEED_BANK) end
    return col(RED, L.NEED_MISSING_SHORT)
end

local function wishDetail(id, v)
    local L, UI = ns.L, ns.UI
    local h = ns.Wish.Have(id)
    local sources = ns.Wish.Sources(id)
    v.message = L.WISH_DETAIL_HEAD
    v.rows[#v.rows + 1] = {
        text = itemName(id) .. (h.want > 1 and (" x" .. h.want) or ""),
        info = haveText(h) .. "  " .. col(GREY, string.format(L.NEED_TIP_COUNT, h.want, h.bags, h.bank)),
        tip = { itemName(id), string.format(L.NEED_TIP_COUNT, h.want, h.bags, h.bank) },
    }
    local quest, farm
    for _, s in ipairs(sources) do
        if s.kind == "quest" then quest = s end
        if s.farm then farm = s end
        v.rows[#v.rows + 1] = {
            text = "   " .. col(SRC_COLOR[s.kind] or GREY, L["WISH_KIND_" .. s.kind]),
            info = s.text,
            tip = { L["WISH_KIND_" .. s.kind], s.text, s.kind == "quest" and L.ITEM_TIP or nil },
            onClick = s.kind == "quest" and function() ns.ItemGuide.Start(id) end or nil,
        }
    end
    local who = ns.Wish.WantedBy(id)
    if #who > 0 then
        v.rows[#v.rows + 1] = { text = col(BLUE, L.WISH_WANTED_BY), info = table.concat(who, ", ") }
    end
    v.buttons[1] = { label = L.WISH_GUIDE, enabled = quest ~= nil, tip = { L.WISH_GUIDE, quest and quest.text or L.ITEM_NO_QUEST },
                     onClick = function() ns.ItemGuide.Start(id) end }
    v.buttons[2] = { label = L.WISH_REMOVE, enabled = true, primary = false,
                     onClick = function() ns.Wish.Remove(id); UI.wishSel = nil; UI.offset = 0; UI.Render() end }
    v.buttons[3] = { label = L.GUIDE_BACK, enabled = true, primary = false,
                     onClick = function() UI.wishSel = nil; UI.offset = 0; UI.Render() end }
    if farm then
        v.buttons[4] = { label = L.FARM_BUTTON, enabled = true, primary = false, tip = { L.FARM_BUTTON, farm.text },
                         onClick = function() ns.Farm.Start({ { id = id, count = math.max(1, h.short) } }, ns.Needs.ItemPlainName(id)) end }
    end
end

function Views.wish()
    local L, UI = ns.L, ns.UI
    local v = { rows = {}, buttons = {} }
    if UI.wishSel and ns.Wish.Has(UI.wishSel) then wishDetail(UI.wishSel, v); return v end
    UI.wishSel = nil
    v.search = true

    -- typed in: items to add
    local text = UI.wishText or ""
    for _, id in ipairs(text ~= "" and ns.Wish.Find(text, 5) or {}) do
        local on = ns.Wish.Has(id)
        v.rows[#v.rows + 1] = {
            text = col(on and GREY or GREEN, on and L.WISH_ON or L.WISH_ADD) .. "  " .. itemName(id),
            info = ns.Wish.Sources(id)[1].text,
            tip = { itemName(id), on and L.WISH_ON_TIP or L.WISH_ADD_TIP },
            onClick = not on and function()
                ns.Wish.Add(id)
                UI.wishText = ""
                if UI.frame and UI.frame.box then UI.frame.box:SetText("") end
                UI.Render()
            end or nil,
        }
    end

    local list = ns.Wish.List()
    local missing = 0
    for _, id in ipairs(list) do
        local h = ns.Wish.Have(id)
        if not h.done then missing = missing + 1 end
        local src = ns.Wish.Sources(id)[1]
        v.rows[#v.rows + 1] = {
            text = haveText(h) .. "  " .. itemName(id) .. (h.want > 1 and (" x" .. h.want) or ""),
            info = col(SRC_COLOR[src.kind] or GREY, L["WISH_KIND_" .. src.kind]) .. " · " .. src.text,
            tip = { itemName(id), src.text, L.WISH_OPEN },
            onClick = function() UI.wishSel = id; UI.offset = 0; UI.Render() end,
        }
    end

    -- the group: what the others still miss
    local theirs = {}
    for who, p in pairs(ns.Group and ns.Group.Peers() or {}) do
        for id in pairs(p.wish or {}) do theirs[#theirs + 1] = { who = who, id = id } end
    end
    table.sort(theirs, function(a, b) if a.who ~= b.who then return a.who < b.who end return a.id < b.id end)
    if #theirs > 0 then
        v.rows[#v.rows + 1] = { text = col(BLUE, L.WISH_GROUP_HEAD), info = "" }
        for _, t in ipairs(theirs) do
            local src = ns.Wish.Sources(t.id)[1]
            v.rows[#v.rows + 1] = {
                text = "   " .. col(BLUE, t.who) .. ":  " .. itemName(t.id),
                info = col(SRC_COLOR[src.kind] or GREY, L["WISH_KIND_" .. src.kind]) .. " · " .. src.text,
                tip = { itemName(t.id), t.who, src.text },
            }
        end
    end

    if #list == 0 and text == "" then v.message = L.WISH_EMPTY
    else v.message = L.WISH_HEAD end
    if #list > 0 then v.summary = string.format(L.WISH_SUMMARY, #list, missing) end
    local api = ns.Wish.CraftlineApi()
    v.buttons[1] = { label = L.WISH_TO_CRAFTLINE, enabled = api ~= nil and missing > 0,
                     tip = { L.WISH_TO_CRAFTLINE, api and L.WISH_CRAFTLINE_TIP or L.WISH_NO_CRAFTLINE },
                     onClick = function() ns.Wish.SendToCraftline(true) end }
    local farm = ns.Wish.Farmable()
    v.buttons[2] = { label = L.FARM_BUTTON, enabled = #farm > 0, primary = false,
                     tip = { L.FARM_BUTTON, #farm > 0 and string.format(L.FARM_WISH_TIP, #farm) or L.FARM_WISH_NONE },
                     onClick = function() ns.Farm.Start(ns.Wish.Farmable(), L.FARM_WISH_TITLE) end }
    return v
end
