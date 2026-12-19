local ADDON, ns = ...

ns.name = ADDON
-- the packager writes the version into the TOC; "dev" for a git checkout
do
    local get = (_G.C_AddOns and _G.C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
    local ok, v = pcall(get or function() end, ADDON, "Version")
    ns.version = (ok and type(v) == "string" and not v:find("@", 1, true)) and v or "dev"
end

-- version of another addon, nil if it isn't loaded
function ns.AddonVersion(name)
    local A = _G.C_AddOns
    local loaded = A and A.IsAddOnLoaded or _G.IsAddOnLoaded
    local okL, isLoaded = pcall(loaded or function() end, name)
    if not okL or isLoaded ~= true then return nil end
    local get = (A and A.GetAddOnMetadata) or _G.GetAddOnMetadata
    local ok, v = pcall(get or function() end, name, "Version")
    if ok and type(v) == "string" and v ~= "" and not v:find("@", 1, true) then return v end
    return "?"
end

-- Secret values: game queries may return protected values. Never compare or
-- do arithmetic on them directly; only plain values pass these helpers.
local issecretvalue = _G.issecretvalue

function ns.Plain(value)
    if value == nil then return nil end
    if issecretvalue then
        local ok, secret = pcall(issecretvalue, value)
        if not ok or secret then return nil end
    end
    return value
end

function ns.Num(value)
    value = ns.Plain(value)
    if type(value) == "number" then return value end
    return nil
end

-- Only a plain `true` counts as yes.
function ns.IsTrue(value)
    return ns.Plain(value) == true
end

local function passResults(ok, ...)
    if ok then return ... end
    return nil
end

-- Calls fn safely; returns nothing on error.
function ns.Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    return passResults(pcall(fn, ...))
end

-- Same for methods: ns.CallMethod(obj, "Name", ...)
function ns.CallMethod(obj, method, ...)
    if type(obj) ~= "table" then return nil end
    local fn = obj[method]
    if type(fn) ~= "function" then return nil end
    return passResults(pcall(fn, obj, ...))
end

function ns.FormatNumber(n)
    n = math.floor((n or 0) + 0.5)
    local s = tostring(n)
    local sep = ns.L and ns.L.THOUSANDS or ","
    local out = s:reverse():gsub("(%d%d%d)", "%1" .. sep):reverse()
    if out:sub(1, 1) == sep then out = out:sub(2) end
    return out
end

function ns.Print(msg)
    local frame = _G.DEFAULT_CHAT_FRAME
    if frame and frame.AddMessage then
        frame:AddMessage("|cff4fc3f7Sideline|r: " .. tostring(msg))
    end
end

ns.defaults = {
    autoOpen = true,
    maxQuests = 5,
    maxDistance = 700,       -- yards from the player to a quest giver
    speed = 7,               -- yards per second (running)
    overheadMinutes = 3,     -- rough time to do a quest besides walking
    unknownTravelSeconds = 240,
    upcomingSteps = 4,       -- steps ahead checked for too-high quests
    maxLevelAbove = 2,       -- suggest quests at most this many levels above you
    indexBudget = 250,       -- quests indexed per frame
    guidesAhead = 3,         -- bag check: how many coming guides to read
    announceCheck = true,    -- chat line when a new guide has quests that can't be done
    minimapButton = true,
    travel = true,
    needWarn = true,
    wishTip = true,      -- item tooltip: who has it on their wish list
    extraWarn = true,    -- chat: someone in the group has steps the others don't     -- chat: a coming quest needs an item from the bank / that's gone           -- catch-up guides: flights, zeppelins and boats as steps
    look = "auto",           -- auto: EllesmereUI / ElvUI / RestedXP theme when there; own: Sideline's
    ownLook = false,
}

function ns.InitDB()
    -- Our own SavedVariables only.
    SidelineDB = type(SidelineDB) == "table" and SidelineDB or {}
    SidelineCharDB = type(SidelineCharDB) == "table" and SidelineCharDB or {}
    ns.db = SidelineDB
    ns.char = SidelineCharDB
    for k, v in pairs(ns.defaults) do
        if ns.db[k] == nil then ns.db[k] = v end
    end
    ns.db.xpMax = type(ns.db.xpMax) == "table" and ns.db.xpMax or {}
    ns.char.guideVersion = nil
    ns.char.guides = type(ns.char.guides) == "table" and ns.char.guides or {}
    ns.char.guideOrder = type(ns.char.guideOrder) == "table" and ns.char.guideOrder or {}
end

function ns.Opt(key)
    if ns.db and ns.db[key] ~= nil then return ns.db[key] end
    return ns.defaults[key]
end
