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

-- Sideline's own guides: mini guides ("Sideline") and dungeon guides
-- ("Sideline Dungeons") – no gaps to fill, nothing to check in them
function RXPAdapter.IsSidelineGuide(guide)
    return guide and type(guide.group) == "string" and guide.group:sub(1, #ns.GuideBuilder.GROUP) == ns.GuideBuilder.GROUP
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

-- Quest ids in steps from..from+count-1, in guide order
function RXPAdapter.QuestsInSteps(guide, from, count)
    local out, seen = {}, {}
    if not (guide and guide.steps) then return out end
    for i = math.max(1, from or 1), math.min(#guide.steps, (from or 1) + count - 1) do
        for _, el in ipairs(elements(guide.steps[i])) do
            local id = type(el.questId) == "number" and el.questId or nil
            if id and not seen[id] then seen[id] = true; out[#out + 1] = id end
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

function RXPAdapter.GuideKey(guide)
    if not guide then return nil end
    return tostring(guide.group) .. "\\" .. tostring(guide.name)
end

function RXPAdapter.Label(guide)
    if not guide then return "?" end
    return tostring(guide.displayname or guide.name or "?")
end

-- Per step: quests accepted, completed and turned in (for GuideCheck).
function RXPAdapter.StepQuests(guide)
    local out = {}
    if not guide then return out end
    for i, step in ipairs(guide.steps) do
        local s = { accepts = {}, turnins = {}, completes = {} }
        for _, el in ipairs(elements(step)) do
            local id = type(el.questId) == "number" and el.questId or nil
            if id then
                if el.tag == "accept" then s.accepts[#s.accepts + 1] = id
                elseif el.tag == "turnin" then s.turnins[#s.turnins + 1] = id
                elseif el.tag == "complete" then s.completes[#s.completes + 1] = id end
            end
        end
        out[i] = s
    end
    return out
end

-- The guides that follow (RestedXP's #next), loaded on demand.
function RXPAdapter.NextGuides(guide, count)
    local rxp = RXPAdapter.Get()
    local out = {}
    local cur = guide
    while cur and #out < count do
        local nextName = type(cur.next) == "string" and cur.next:match("^([^;]+)")
        if not nextName then break end
        local group = cur.group
        local grp, name = nextName:match("^(.-)\\(.+)$")
        if grp then group, nextName = grp, name end
        local g = rxp and ns.Call(rxp.GetGuideTable, group, nextName)
        if type(g) == "table" and not g.steps and rxp.FetchGuide then
            g = ns.CallMethod(rxp, "FetchGuide", g) or g
        end
        if type(g) ~= "table" or type(g.steps) ~= "table" then break end
        out[#out + 1] = g
        cur = g
    end
    return out
end

-- Quests and items the guide still uses from step `from` on, plus the next
-- `ahead` guides: { quests = { [id] = label }, items = { [itemId] = label } }
function RXPAdapter.Upcoming(guide, from, ahead)
    local res = { quests = {}, items = {} }
    local function scan(g, start)
        local label = RXPAdapter.Label(g)
        for i = start, #g.steps do
            for _, el in ipairs(elements(g.steps[i])) do
                if type(el.questId) == "number" and not res.quests[el.questId] then
                    res.quests[el.questId] = label
                end
                if el.tag == "collect" and type(el.id) == "number" and not res.items[el.id] then
                    res.items[el.id] = label
                end
                if type(el.activeItems) == "table" then
                    for itemId in pairs(el.activeItems) do
                        if type(itemId) == "number" and not res.items[itemId] then res.items[itemId] = label end
                    end
                end
            end
        end
    end
    if guide then
        scan(guide, math.max(1, from or 1))
        for _, g in ipairs(RXPAdapter.NextGuides(guide, ahead or 3)) do scan(g, 1) end
    end
    return res
end

-- Registers a mini guide without loading it (Syncline loads it for the group,
-- or it comes back after a reload). Returns the guide table or nil.
function RXPAdapter.RegisterGuide(text, name, group)
    group = group or ns.GuideBuilder.GROUP
    local rxp = RXPAdapter.Get()
    local api = _G.RXPGuides
    if not (rxp and type(api) == "table" and type(api.RegisterGuide) == "function") then return nil end
    local have = ns.Call(rxp.GetGuideTable, group, name)
    if type(have) == "table" then return have end
    if not pcall(api.RegisterGuide, text) then return nil end
    local guide = ns.Call(rxp.GetGuideTable, group, name)
    return type(guide) == "table" and guide or nil
end

-- Registers the mini guide text and loads it. Returns true on success.
function RXPAdapter.StartGuide(text, name, group)
    local rxp = RXPAdapter.Get()
    local api = _G.RXPGuides
    if not (rxp and type(api) == "table" and type(api.RegisterGuide) == "function") then
        return false
    end
    local guide = RXPAdapter.RegisterGuide(text, name, group)
    if not guide then return false end
    local loaded = pcall(rxp.LoadGuide, rxp, guide)
    return loaded and true or false
end
