local ADDON, ns = ...

local L
local RXPA, QS = ns.RXPAdapter, ns.QuestSource

local function playerXP()
    local level = ns.Num(ns.Call(UnitLevel, "player"))
    local xp = ns.Num(ns.Call(UnitXP, "player"))
    local max = ns.Num(ns.Call(UnitXPMax, "player"))
    return level, xp, max
end
ns.PlayerXP = playerXP

local function learnXpMax()
    local level, _, max = playerXP()
    if level and max and max > 0 then ns.db.xpMax[level] = max end
end

local function maxFor(level)
    return ns.XP.MaxFor(level, ns.db.xpMax)
end

local function opts()
    return {
        speed = ns.Opt("speed"),
        overheadMinutes = ns.Opt("overheadMinutes"),
        unknownTravelSeconds = ns.Opt("unknownTravelSeconds"),
        maxDistance = ns.Opt("maxDistance"),
        maxQuests = ns.Opt("maxQuests"),
    }
end
ns.PlannerOpts = opts

local function inCombat() return ns.IsTrue(ns.Call(InCombatLockdown)) end
ns.InCombat = inCombat

-- Common checks before quest data can be used. Returns guide or nil, message.
local function base()
    if not RXPA.Get() then return nil, L.NO_RXP end
    local guide = RXPA.CurrentGuide()
    if not guide then return nil, L.NO_GUIDE end
    if not QS.Ready() then
        return nil, QS.problem == "contract" and L.OLD_QUESTIEDB or L.NO_QUESTIEDB
    end
    if not QS.IndexReady() then ns.StartIndex() end
    if not QS.IndexReady() then return nil, L.INDEXING end
    return guide
end

local function questData(who)
    return {
        pre = function(id)
            local e = QS.Entry(id)
            if e then return e.single, e.group end
        end,
        succ = function(id) return QS.Successors(id) end,
        done = who.done, active = who.active,
    }
end
-- Quest name with "(part n)" when the chain has more quests of that name.
local labels = {}
function ns.QuestLabel(id)
    if labels[id] then return labels[id] end
    local name = QS.Name(id)
    if not QS.IndexReady() then return name end
    local data = {
        pre = function(q) local e = QS.Entry(q); if e then return e.single, e.group end end,
        succ = function(q) return QS.Successors(q) end,
    }
    local part = ns.Chains.Part(id, data, QS.Name)
    labels[id] = part and (name .. " " .. string.format(L.PART, part)) or name
    return labels[id]
end

ns.QuestData = function()
    local level = playerXP()
    return questData(QS.PlayerInfo(level or 1))
end

---------------------------------------------------------------------------
-- Gaps: fillers nearby
---------------------------------------------------------------------------
-- Collects everything and returns the state for the "Gaps" tab.
function ns.Compute(onlyIds)
    local guide, problem = base()
    if not guide then return { message = problem } end
    if RXPA.IsSidelineGuide(guide) then return { message = L.IN_SIDELINE, sideline = true } end

    local level, xp, xpMax = playerXP()
    local index = RXPA.CurrentStepIndex()
    local upcoming = RXPA.UpcomingAccepts(guide, index, ns.Opt("upcomingSteps"))
    for _, q in ipairs(upcoming) do q.questLevel = QS.QuestLevel(q.questId) end

    local gap = ns.Gap.Detect({
        level = level, xp = xp, xpMax = xpMax, maxFor = maxFor,
        xpElements = RXPA.ActiveXpElements(guide, index),
        upcoming = upcoming,
    })

    local player = ns.Geo.Player()
    local maxLevel = ns.Num(ns.Call(GetMaxPlayerLevel))
    local candidates = QS.Candidates(RXPA.GuideQuestIds(guide), player, level, maxLevel)
    local o = opts()
    local missing = gap and gap.missing
    -- group plan: only quests every member with Sideline has nearby
    if onlyIds then
        local keep = {}
        for _, c in ipairs(candidates) do if onlyIds[c.questId] then keep[#keep + 1] = c end end
        candidates = keep
    end
    local picks, total, ranked = ns.Planner.Pick(candidates, missing, o)
    picks = ns.Planner.Order(picks, player)

    local message
    if gap and gap.kind == "grind" then
        message = string.format(L.GAP_GRIND, ns.FormatNumber(gap.missing), gap.targetLevel)
    elseif gap then
        message = string.format(L.GAP_UNDERLEVEL, gap.questLevel, level, ns.FormatNumber(gap.missing), gap.targetLevel)
    else
        message = L.NO_GAP
    end
    if not player then
        message = message .. "\n" .. L.NO_POSITION
    elseif #picks == 0 then
        message = message .. "\n" .. L.NO_QUESTS
    end

    return {
        message = message, gap = gap, picks = picks, total = total, ranked = ranked or {},
        missing = missing,
        main = { group = guide.group, name = guide.name },
    }
end

---------------------------------------------------------------------------
-- Guide check and catch-up
---------------------------------------------------------------------------
-- Runs the check for the loaded guide: { key, label, result, list, notPossible }
function ns.RunGuideCheck()
    local guide, problem = base()
    if not guide then ns.check = { message = problem }; return ns.check end
    if RXPA.IsSidelineGuide(guide) then return ns.check end
    local level = playerXP()
    local who = QS.PlayerInfo(level or 1)
    local data = questData(who)
    local result = ns.GuideCheck.Run(RXPA.StepQuests(guide), RXPA.CurrentStepIndex(), data)
    local list, notPossible = {}, {}
    for _, id in ipairs(ns.GuideCheck.CatchUpList(result)) do
        local q = QS.Fields(id)
        local ok, why = true, nil
        if q then ok, why = ns.Availability.Eligible(q, who) end
        if ok then list[#list + 1] = id else notPossible[#notPossible + 1] = { questId = id, why = why } end
    end
    -- what the detour brings: levels and XP at my level
    local maxLevel = ns.Num(ns.Call(GetMaxPlayerLevel))
    local xpTotal, minLevel, maxQLevel = 0, nil, nil
    for _, id in ipairs(list) do
        xpTotal = xpTotal + QS.XP(id, level or 1, maxLevel)
        local ql = QS.QuestLevel(id)
        if ql then
            minLevel = math.min(minLevel or ql, ql)
            maxQLevel = math.max(maxQLevel or ql, ql)
        end
    end
    ns.check = {
        key = RXPA.GuideKey(guide), label = RXPA.Label(guide), result = result,
        list = list, notPossible = notPossible,
        xp = xpTotal, minLevel = minLevel, maxLevel = maxQLevel,
        main = { group = guide.group, name = guide.name },
    }
    return ns.check
end

-- Turns quest ids into picks for the guide builder, choosing for each quest
-- the giver closest to the previous stop.
-- start: where the route begins (the leader's spot in a group plan)
function ns.PicksFor(ids, start)
    local picks = {}
    local from = start or ns.Geo.Player()
    -- in a group everyone builds the leader's guide: the same givers for all
    local same = ns.Group and ns.Group.Active and ns.Group.Active() or false
    for _, id in ipairs(ids) do
        local starter = QS.PickGiver(id, "s", from, same)
        local placed = starter and starter.map and starter or nil
        local finisher = QS.PickGiver(id, "f", placed or from, same)
        if finisher and not finisher.map then finisher = nil end
        picks[#picks + 1] = { questId = id, name = ns.QuestLabel(id), starter = starter, finisher = finisher or placed }
        from = finisher or placed or from
    end
    return picks
end

-- Mini guides are kept per character (the newest few) and registered again
-- after a reload or login: RestedXP remembers the loaded guide, not its text.
local KEEP_GUIDES = 6

local function mainGuide()
    local guide = RXPA.CurrentGuide()
    if guide and not RXPA.IsSidelineGuide(guide) then return { group = guide.group, name = guide.name } end
end

local function ids(picks)
    local out = {}
    for i, p in ipairs(picks) do out[i] = p.questId end
    return out
end

-- Travel steps for a catch-up guide (Travel.lua): per pick p.travel (before
-- accepting) and p.travelTurnin. code: the same as text, for group plans.
local function travelCode(picks)
    local parts = {}
    for i, p in ipairs(picks) do
        if p.travel and #p.travel > 0 then parts[#parts + 1] = i .. ">" .. ns.Travel.Encode(p.travel) end
        if p.travelTurnin and #p.travelTurnin > 0 then parts[#parts + 1] = i .. "<" .. ns.Travel.Encode(p.travelTurnin) end
    end
    return table.concat(parts, ";")
end
ns.TravelCode = travelCode

local function zoneNames(ctx)
    local cmap = _G.C_Map
    for _, tr in pairs(ctx.transports) do
        local info = cmap and ns.Call(cmap.GetMapInfo, tr.toZone)
        tr.toZoneName = type(info) == "table" and ns.Plain(info.name) or nil
    end
end

-- objectives for the route and the "do" steps
local function withObjectives(picks)
    for _, p in ipairs(picks) do
        if not p.obj then p.obj = QS.Objectives(p.questId, p.starter and p.starter.map and p.starter or nil) end
    end
    return picks
end

-- route: Route.Build's stops; code: Route.Encode (start + travel), also the plan's
function ns.BuildGuide(picks, kind, main, name, route, code, title)
    withObjectives(picks)
    name = name or ns.GuideBuilder.NameFor(kind, ids(picks), code or travelCode(picks))
    local display = (kind == "item" or kind == "farm") and string.format(L.G_TITLE_ITEM, tostring(title or "?"))
        or string.format(kind == "catchup" and L.G_TITLE_CATCHUP or kind == "turnin" and L.G_TITLE_TURNIN
        or L.G_TITLE_FILL, #picks)
    local start = code and ns.Route.DecodeStart(code) or nil
    local text = ns.GuideBuilder.Build(picks, main, name, L,
        { sequential = kind == "catchup", display = display, route = route, start = start })
    local store = ns.char.guides
    if not store[name] then
        table.insert(ns.char.guideOrder, name)
        while #ns.char.guideOrder > KEEP_GUIDES do
            store[table.remove(ns.char.guideOrder, 1)] = nil
        end
    end
    store[name] = text
    return text, name
end

-- Builds and loads a mini guide. kind = "fill" | "catchup".
-- In a group (Syncline) the quest list goes to the others first, so they have
-- the same guide when Syncline hands them the leader's guide.
-- opts.extra: more route stops (the bank on a turn-in run)
function ns.StartGuide(picks, kind, main, opts)
    opts = opts or {}
    if inCombat() then ns.Print(L.COMBAT_WAIT); return false end
    -- a farm guide has no quests, only its stops (Farm.lua)
    if not (picks and #picks > 0) and not (kind == "farm" and opts.extra and #opts.extra > 0) then return false end
    main = main or mainGuide()
    -- a turn-in run is my own quest log: not for the group
    local forGroup = kind ~= "turnin" and kind ~= "item" and kind ~= "farm" and ns.Group and ns.Group.Active()
    if forGroup then
        picks = ns.Group.Fit(picks)
    end
    -- the way through all quests (Route.lua), from where I stand
    local start = ns.Geo.Player()
    withObjectives(picks)
    local route = ns.Route.Build(picks, start, { turninOnly = kind == "turnin", extra = opts.extra })
    if (kind == "catchup" or kind == "turnin" or kind == "item" or kind == "farm") and ns.Opt("travel") then
        local ctx = ns.Travel.Context(playerXP())
        zoneNames(ctx)
        ns.Route.AddTravel(route, start, ctx)
    end
    local code = ns.Route.Encode(start, route)
    -- in a group the travel has to fit into the plan message too
    if forGroup and not ns.Group.Fits(ids(picks), code) then
        for _, st in ipairs(route) do st.travel = nil end
        code = ns.Route.Encode(start, route)
    end
    local fixedName = kind == "farm" and ns.GuideBuilder.NameFor("farm", opts.keyIds or {}, code) or nil
    local text, name = ns.BuildGuide(picks, kind, main, fixedName, route, code, opts.title)
    if forGroup then ns.Group.Announce(kind, name, ids(picks), code) end
    if RXPA.StartGuide(text, name) then
        ns.Print(string.format(L.STARTED, tostring(main and main.name or "?")))
        return true
    end
    ns.Print(L.START_FAILED)
    return false
end

-- Somebody in the group started a mini guide: build the same one here, not
-- loaded – Syncline loads it like any guide of the leader.
function ns.PrepareGuide(kind, name, questIds, code)
    if not (QS.Ready() and name and #questIds > 0) then return false end
    local text = ns.char.guides[name]
    if not text then
        -- the leader's route: same start, same stops, the leader's travel
        local start = ns.Route.DecodeStart(code)
        local picks = withObjectives(ns.PicksFor(questIds, start))
        local route = ns.Route.Build(picks, start)
        if code and code:find(">", 1, true) then
            local ctx = ns.Travel.Context(playerXP())
            zoneNames(ctx)
            ns.Route.ApplyTravel(route, code, ctx)
        end
        text = ns.BuildGuide(picks, kind, mainGuide(), name, route, code)
    end
    return RXPA.RegisterGuide(text, name) ~= nil
end

-- after a reload or login
function ns.RestoreGuides()
    for _, name in ipairs(ns.char.guideOrder) do
        local text = ns.char.guides[name]
        if text then RXPA.RegisterGuide(text, name) end
    end
end

function ns.StartPlan()
    local state = ns.state
    if not (state and state.picks and #state.picks > 0) then return end
    if ns.StartGuide(state.picks, "fill", state.main) then ns.UI.Hide() end
end

-- Turn-in run: finished quests in the log (and those the bank finishes),
-- in a route with travel; the bank first if something has to come out.
function ns.StartTurnIns()
    if not QS.Ready() then ns.Print(L.NOT_READY); return false end
    local r = ns.TurnIn.Collect()
    if #r.list == 0 then ns.Print(L.TURNIN_NONE); return false end
    local start = ns.Geo.Player()
    local picks = {}
    for _, id in ipairs(r.list) do
        local fin = QS.PickGiver(id, "f", start, false)
        if fin and not fin.map then fin = nil end
        picks[#picks + 1] = { questId = id, name = ns.QuestLabel(id), finisher = fin }
    end
    local extra
    if r.bankCount > 0 then
        local items, before, seen = {}, {}, {}
        for id, take in pairs(r.bank) do
            before[#before + 1] = id
            for _, t in ipairs(take) do
                local key = t.item
                if seen[key] then seen[key].count = seen[key].count + t.count
                else
                    seen[key] = { item = t.item, count = t.count, name = ns.Needs.ItemPlainName(t.item) }
                    items[#items + 1] = seen[key]
                end
            end
        end
        table.sort(before)
        table.sort(items, function(a, b) return a.item < b.item end)
        extra = { { kind = "bank", point = ns.TurnIn.NearestBanker(start), items = items, beforeQuests = before } }
    end
    ns.Print(string.format(r.bankCount > 0 and L.TURNIN_STARTED_BANK or L.TURNIN_STARTED, #r.ready, r.bankCount))
    return ns.StartGuide(picks, "turnin", mainGuide(), { extra = extra })
end

function ns.StartCatchUp()
    local check = ns.check
    if not (check and check.list and #check.list > 0) then return end
    if ns.StartGuide(ns.PicksFor(check.list), "catchup", check.main) then ns.UI.Hide() end
end

---------------------------------------------------------------------------
-- Bags
---------------------------------------------------------------------------
function ns.RunBagCheck()
    local guide, problem = base()
    if not guide then ns.bags = { message = problem, list = {} }; return ns.bags end
    local level = playerXP()
    local who = QS.PlayerInfo(level or 1)
    local main = guide
    if RXPA.IsSidelineGuide(guide) then main = nil end
    local up = RXPA.Upcoming(main, RXPA.CurrentStepIndex(), ns.Opt("guidesAhead"))
    local list = ns.Bags.Classify(ns.Bags.Scan(), {
        item = QS.Item, done = who.done, active = who.active,
        upcoming = up.quests, guideItems = up.items,
        groupWants = ns.Group and ns.Group.Wants or nil,
    })
    ns.bags = { list = list }
    return ns.bags
end

---------------------------------------------------------------------------
-- Refresh and events
---------------------------------------------------------------------------
local lastGapKey, lastCheckedGuide

function ns.Refresh(forceShow)
    local state = ns.Compute()
    ns.state = state
    local gapKey = state.gap and (state.gap.kind .. ":" .. state.gap.targetLevel .. ":" .. (state.gap.questId or 0)) or nil
    local newGap = gapKey and gapKey ~= lastGapKey
    lastGapKey = gapKey

    -- a new main guide: check it once
    local guide = RXPA.CurrentGuide()
    local key = guide and not RXPA.IsSidelineGuide(guide) and RXPA.GuideKey(guide)
    if key and QS.IndexReady() and key ~= lastCheckedGuide then
        lastCheckedGuide = key
        local check = ns.RunGuideCheck()
        local blocked = check.result and #check.result.blocked or 0
        local skipped = check.result and #check.result.skipped or 0
        if blocked + skipped > 0 and ns.Opt("announceCheck") then
            ns.Print(string.format(L.CHECK_ANNOUNCE, check.label, blocked, skipped))
        end
    elseif QS.IndexReady() and ns.check and ns.check.key == key then
        ns.RunGuideCheck()
    end

    if forceShow then
        ns.UI.Show()
    elseif newGap and ns.Opt("autoOpen") and #(state.picks or {}) > 0 and not inCombat() then
        ns.UI.Show("gaps")
    end
    if ns.Group then ns.Group.Publish() end
    -- guides built from QuestieDB data, once it's ready (Dungeons.lua)
    if QS.Ready() then ns.Dungeons.RegisterAll() end
    -- a quest in the next steps wants an item that's in the bank / gone
    if QS.Ready() and ns.Opt("needWarn") then ns.Needs.WarnSoon() end
    if ns.UI.IsShown() then ns.UI.Render() end
end

-- Coalesce bursts of events into one refresh.
local pending = false
local itemRedraw = false
local function schedule()
    if pending then return end
    pending = true
    local after = _G.C_Timer and _G.C_Timer.After
    if after then
        after(1, function() pending = false; ns.Refresh() end)
    else
        pending = false
        ns.Refresh()
    end
end
ns.Schedule = schedule

-- The quest index is built in small slices so login does not stall.
local indexing = false
function ns.StartIndex()
    if indexing or QS.IndexReady() then return end
    indexing = true
    local timer = _G.C_Timer
    local function slice()
        if QS.BuildIndex(ns.Opt("indexBudget")) then
            indexing = false
            schedule()
        elseif timer and timer.After then
            timer.After(0, slice)
        else
            slice()
        end
    end
    slice()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        ns.InitDB()
        L = ns.L
        ns.RestoreGuides()
        ns.Dungeons.RegisterAll()
        ns.Wish.HookTooltip()
        ns.UI.HookLinks()
        if ns.Group then ns.Group.Init() end
        ns.UpdateMinimapButton()
        ns.Options.Register()
        for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "QUEST_LOG_UPDATE",
                             "QUEST_TURNED_IN", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED", "BAG_UPDATE_DELAYED",
                             "BANKFRAME_OPENED", "PLAYERBANKSLOTS_CHANGED", "GET_ITEM_INFO_RECEIVED" }) do
            self:RegisterEvent(e)
        end
        return
    end
    if event == "PLAYER_XP_UPDATE" or event == "PLAYER_ENTERING_WORLD" then learnXpMax() end
    if event == "PLAYER_ENTERING_WORLD" then
        if QS.Ready() then ns.StartIndex() end
        -- skins are loaded by now: take their look
        ns.UI.Restyle()
    end
    if event == "GET_ITEM_INFO_RECEIVED" then
        -- names of items the client didn't know yet: draw the window again, once
        local after = _G.C_Timer and _G.C_Timer.After
        if ns.UI.IsShown() and not itemRedraw and after then
            itemRedraw = true
            after(0.3, function() itemRedraw = false; if ns.UI.IsShown() then ns.UI.Render() end end)
        end
        return
    end
    if event == "BANKFRAME_OPENED" then
        -- at the bank: what the coming quests need from it
        if QS.Ready() then ns.Needs.AtBank() end
        return
    elseif event == "PLAYERBANKSLOTS_CHANGED" then
        if QS.Ready() then ns.Needs.RememberBank() end
        return
    end
    if event == "BAG_UPDATE_DELAYED" then
        if ns.UI.IsShown() and ns.UI.tab == "bags" then ns.RunBagCheck(); ns.UI.Render() end
        return
    end
    schedule()
end)

local COMMANDS = {
    check = "check", pruefen = "check", ["prüfen"] = "check",
    bags = "bags", taschen = "bags",
    search = "search", suche = "search",
    chains = "chains", ketten = "chains",
    guides = "dungeons",
    gaps = "gaps", luecken = "gaps", ["lücken"] = "gaps",
}

-- for bug reports: Sideline and the addons it works with
function ns.PrintVersion()
    local parts = { "Sideline " .. ns.version }
    for _, a in ipairs({ { "QuestieDB", "QuestieDB" }, { "RXPGuides", "RestedXP" }, { "Syncline", "Syncline" }, { "TomTom", "TomTom" } }) do
        parts[#parts + 1] = a[2] .. " " .. (ns.AddonVersion(a[1]) or ("|cff9aa0aa" .. L.NOT_LOADED .. "|r"))
    end
    ns.Print(table.concat(parts, " · "))
end

SLASH_SIDELINE1 = "/sideline"
SLASH_SIDELINE2 = "/sdl"
SlashCmdList["SIDELINE"] = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if not ns.db then return end
    local cmd, rest = msg:match("^(%S+)%s*(.-)$")
    cmd = cmd and cmd:lower()
    if cmd == "auto" then
        ns.db.autoOpen = not ns.db.autoOpen
        ns.Print(ns.db.autoOpen and L.AUTO_ON or L.AUTO_OFF)
    elseif cmd == "minimap" then
        ns.db.minimapButton = not ns.db.minimapButton
        ns.UpdateMinimapButton()
    elseif cmd == "options" or cmd == "optionen" or cmd == "settings" or cmd == "einstellungen" then
        ns.Options.Open()
    elseif cmd == "look" then
        ns.db.look = ns.db.look == "own" and "auto" or "own"
        ns.db.ownLook = ns.db.look == "own"
        ns.UI.Restyle()
    elseif cmd == "version" or cmd == "ver" or cmd == "v" then
        ns.PrintVersion()
    elseif cmd == "item" or cmd == "gegenstand" then
        -- a guide for an item: link (shift-click), ID or name
        local found = ns.ItemGuide.Find(rest, 1)
        if found[1] then ns.ItemGuide.Start(found[1]) else ns.Print(L.ITEM_NOT_FOUND) end
    elseif cmd == "wish" or cmd == "merk" or cmd == "merkliste" then
        -- add an item (link, ID, name) – or open the wish list
        if rest ~= "" then
            local found = ns.Wish.Find(rest, 1)
            if not found[1] then ns.Print(L.ITEM_NOT_FOUND)
            else
                local ok, why = ns.Wish.Add(found[1])
                local name = ns.Needs.ItemPlainName(found[1]) or ("#" .. found[1])
                ns.Print(ok and string.format(L.WISH_ADDED, name) or (why == "full" and L.WISH_FULL or string.format(L.WISH_ALREADY, name)))
            end
        end
        ns.UI.Show("wish")
    elseif cmd == "turnin" or cmd == "abgabe" or cmd == "abgeben" then
        ns.StartTurnIns()
    elseif cmd == "help" or cmd == "hilfe" then
        ns.Print(L.HELP)
    elseif cmd and COMMANDS[cmd] then
        ns.Refresh()
        ns.UI.Show(COMMANDS[cmd])
        if COMMANDS[cmd] == "search" and rest ~= "" then ns.UI.SetSearch(rest) end
    elseif not cmd then
        if ns.UI.IsShown() then ns.UI.Hide() else ns.Refresh(true) end
    else
        -- anything else: search for it
        ns.Refresh()
        ns.UI.Show("search")
        ns.UI.SetSearch(msg)
    end
end
