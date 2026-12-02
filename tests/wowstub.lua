-- Minimal WoW environment for loading Sideline outside the game.
-- Every write to a global from addon code is recorded in GLOBAL_WRITES.

local real = _G

local function noop() end

local function newFrame()
    local f = { scripts = {}, events = {}, shown = true, points = {} }
    local mt = {}
    mt.__index = function(t, k)
        if k == "SetScript" then return function(self, name, fn) self.scripts[name] = fn end end
        if k == "GetScript" then return function(self, name) return self.scripts[name] end end
        if k == "RegisterEvent" then return function(self, e) self.events[e] = true end end
        if k == "UnregisterEvent" then return function(self, e) self.events[e] = nil end end
        if k == "Show" then return function(self) self.shown = true end end
        if k == "Hide" then return function(self) self.shown = false end end
        if k == "IsShown" then return function(self) return self.shown end end
        if k == "CreateFontString" or k == "CreateTexture" or k == "CreateLine" then
            return function()
                local fs = newFrame()
                fs.SetText = function(self, s) self.text = s end
                return fs
            end
        end
        if k == "GetText" then return function(self) return self.text end end
        if k == "SetFont" then return function(self, font, size, flags) self.lastFont, self.lastFlags = font, flags; return true end end
        if k == "SetShown" then return function(self, on) self.shown = on and true or false end end
        if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
        if k == "SetText" then return function(self, s) self.text = s end end
        if k == "Enable" then return function(self) self.enabled = true end end
        if k == "Disable" then return function(self) self.enabled = false end end
        return noop
    end
    return setmetatable(f, mt)
end

STUB = {
    frames = {},
    level = 5, xp = 1000, xpMax = 2800,
    combat = false,
    locale = "deDE",
}

local api = {
    GetLocale = function() return STUB.locale end,
    UnitLevel = function() return STUB.level end,
    UnitXP = function() return STUB.xp end,
    UnitXPMax = function() return STUB.xpMax end,
    InCombatLockdown = function() return STUB.combat end,
    CreateFrame = function(kind, name, ...)
        local f = newFrame()
        f.globalName = name
        STUB.frames[#STUB.frames + 1] = f
        return f
    end,
    UIParent = newFrame(),
    DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) STUB.lastPrint = msg end },
    SlashCmdList = {},
    C_Timer = { After = function(_, fn) fn() end },
}

-- Builds an environment for addon files: reads fall back to the stub API and
-- the real Lua globals; writes are recorded.
function MakeEnv()
    local store = {}
    local writes = {}
    local env = setmetatable({}, {
        __index = function(_, k)
            if store[k] ~= nil then return store[k] end
            if api[k] ~= nil then return api[k] end
            return real[k]
        end,
        __newindex = function(_, k, v)
            writes[#writes + 1] = k
            store[k] = v
        end,
    })
    rawset(env, "_G", env)
    return env, writes, store
end

function LoadAddon(files, env, ns)
    for _, file in ipairs(files) do
        local path = ROOT .. "/" .. file
        local fh = assert(io.open(path, "r"))
        local src = fh:read("*a")
        fh:close()
        local chunk = assert(loadstring(src, "@" .. file))
        setfenv(chunk, env)
        chunk("Sideline", ns)
    end
end

function ReadToc()
    local files = {}
    local fh = assert(io.open(ROOT .. "/Sideline.toc", "r"))
    for line in fh:lines() do
        line = line:gsub("\r", "")
        if line ~= "" and not line:find("^#") then files[#files + 1] = line end
    end
    fh:close()
    return files
end
