local _, ns = ...

-- Read access to RestedXP. RestedXP exposes its addon table as the global
-- `RXP` and the public `RXPGuides.RegisterGuide`. Everything is read-only
-- except registering/loading our own mini guide.
local RXPAdapter = {}
ns.RXPAdapter = RXPAdapter

function RXPAdapter.Get()
    local rxp = _G.RXP
    if type(rxp) == "table" then return rxp end
    return nil
end

function RXPAdapter.CurrentGuide()
    local rxp = RXPAdapter.Get()
    local guide = rxp and rxp.currentGuide
    if type(guide) == "table" and type(guide.steps) == "table" and not guide.empty then
        return guide
    end
    return nil
end

function RXPAdapter.IsSidelineGuide(guide)
    return guide and guide.group == ns.GuideBuilder.GROUP
end

function RXPAdapter.CurrentStepIndex()
    local rxp = RXPAdapter.Get()
    local step = rxp and ns.Call(rxp.GetGuideProgress)
    step = tonumber(step)
    if not step then
        local cdata = _G.RXPCData
        step = type(cdata) == "table" and tonumber(cdata.currentStep)
    end
    return step
end

local function elements(step)
    local list = {}
    if type(step) ~= "table" then return list end
    for _, el in ipairs(step) do
        if type(el) == "table" then list[#list + 1] = el end
    end
    if type(step.elements) == "table" then
        for _, el in ipairs(step.elements) do
            if type(el) == "table" then list[#list + 1] = el end
        end
    end
    return list
end

-- `.xp` elements of the active step (plain copies).
function RXPAdapter.ActiveXpElements(guide, index)
    local out = {}
    local step = guide and index and guide.steps[index]
    if not step or step.completed then return out end
    for _, el in ipairs(elements(step)) do
        if el.tag == "xp" and type(el.level) == "number" then
            out[#out + 1] = { level = el.level, xp = el.xp, reverse = el.reverseLogic, skipstep = el.skipstep }
        end
    end
    return out
end

-- Quests accepted in the next `count` steps, starting with the active one.
function RXPAdapter.UpcomingAccepts(guide, index, count)
    local out = {}
    if not (guide and index) then return out end
    for i = index, math.min(#guide.steps, index + count - 1) do
        for _, el in ipairs(elements(guide.steps[i])) do
            if el.tag == "accept" and type(el.questId) == "number" then
                out[#out + 1] = { questId = el.questId }
            end
        end
    end
    return out
end

-- All quest ids the guide uses anywhere (so we never suggest them).
function RXPAdapter.GuideQuestIds(guide)
    local set = {}
    if not guide then return set end
    for _, step in ipairs(guide.steps) do
        for _, el in ipairs(elements(step)) do
            local id = el.questId
            if type(id) == "number" then set[id] = true end
            if type(el.ids) == "table" then
                for _, x in ipairs(el.ids) do
                    if type(x) == "number" then set[x] = true end
                end
            end
        end
    end
    return set
end

-- Registers the mini guide text and loads it. Returns true on success.
function RXPAdapter.StartGuide(text, name)
    local rxp = RXPAdapter.Get()
    local api = _G.RXPGuides
    if not (rxp and type(api) == "table" and type(api.RegisterGuide) == "function") then
        return false
    end
    local ok = pcall(api.RegisterGuide, text)
    if not ok then return false end
    local guide = ns.Call(rxp.GetGuideTable, ns.GuideBuilder.GROUP, name)
    if type(guide) ~= "table" then return false end
    local loaded = pcall(rxp.LoadGuide, rxp, guide)
    return loaded and true or false
end
