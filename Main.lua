local ADDON, ns = ...

local L
local RXPA, QS = ns.RXPAdapter, ns.QuestSource

local function playerXP()
    local level = ns.Num(ns.Call(UnitLevel, "player"))
    local xp = ns.Num(ns.Call(UnitXP, "player"))
    local max = ns.Num(ns.Call(UnitXPMax, "player"))
    return level, xp, max
end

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

-- Collects everything and returns a render state.
function ns.Compute()
    if not RXPA.Get() then return { message = L.NO_RXP } end
    local guide = RXPA.CurrentGuide()
    if not guide then return { message = L.NO_GUIDE } end
    if RXPA.IsSidelineGuide(guide) then return { message = L.IN_SIDELINE, sideline = true } end
    if not QS.Ready() then
        return { message = QS.problem == "contract" and L.OLD_QUESTIEDB or L.NO_QUESTIEDB }
    end
    if not QS.IndexReady() then ns.StartIndex() end
    if not QS.IndexReady() then return { message = L.INDEXING } end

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
    local picks, total = ns.Planner.Pick(candidates, gap and gap.missing, o)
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
        message = message, gap = gap, picks = picks, total = total,
        missing = gap and gap.missing,
        main = { group = guide.group, name = guide.name },
    }
end

local lastGapKey

function ns.Refresh(forceShow)
    local state = ns.Compute()
    ns.state = state
    local gapKey = state.gap and (state.gap.kind .. ":" .. state.gap.targetLevel .. ":" .. (state.gap.questId or 0)) or nil
    local newGap = gapKey and gapKey ~= lastGapKey
    lastGapKey = gapKey

    local inCombat = ns.IsTrue(ns.Call(InCombatLockdown))
    if forceShow then
        ns.UI.Show()
    elseif newGap and ns.Opt("autoOpen") and #(state.picks or {}) > 0 and not inCombat then
        ns.UI.Show()
    end
    if ns.UI.IsShown() then ns.UI.Render(state) end
end

function ns.StartPlan()
    local state = ns.state
    if not (state and state.picks and #state.picks > 0 and state.main) then return end
    if ns.IsTrue(ns.Call(InCombatLockdown)) then return end
    ns.char.guideVersion = (ns.char.guideVersion or 0) + 1
    local text, name = ns.GuideBuilder.Build(state.picks, state.main, ns.char.guideVersion, L)
    if RXPA.StartGuide(text, name) then
        ns.Print(string.format(L.STARTED, tostring(state.main.name)))
        ns.UI.Hide()
    else
        ns.Print(L.START_FAILED)
    end
end

-- Coalesce bursts of events into one refresh.
local pending = false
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

-- The quest-giver index is built in small slices so login does not stall.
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
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("PLAYER_XP_UPDATE")
        self:RegisterEvent("PLAYER_LEVEL_UP")
        self:RegisterEvent("QUEST_LOG_UPDATE")
        self:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    if event == "PLAYER_XP_UPDATE" or event == "PLAYER_ENTERING_WORLD" then learnXpMax() end
    if event == "PLAYER_ENTERING_WORLD" and QS.Ready() then ns.StartIndex() end
    schedule()
end)

SLASH_SIDELINE1 = "/sideline"
SlashCmdList["SIDELINE"] = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if not ns.db then return end
    if msg == "auto" then
        ns.db.autoOpen = not ns.db.autoOpen
        ns.Print(ns.db.autoOpen and L.AUTO_ON or L.AUTO_OFF)
    elseif msg == "help" then
        ns.Print(L.HELP)
    else
        if ns.UI.IsShown() then ns.UI.Hide() else ns.Refresh(true) end
    end
end
