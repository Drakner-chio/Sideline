local _, ns = ...

-- Steps only some in the group have. RestedXP drops steps for other
-- classes/races when it loads a guide ("step << Warrior"), so everyone has
-- their own list. Steps are numbered by their line in the guide (that's how
-- Syncline matches them), so a line I have and a groupmate hasn't – inside
-- the stretch of guide he's looking at – is a step only I have to do.
-- Everyone sends the lines of their next steps (Group "l") and names their
-- own extra steps (Group "x"); the card and the chat show who has extra
-- steps, so the group waits instead of running off.
local Extra = {}
ns.Extra = Extra

Extra.WINDOW = 15         -- my next steps that I send
Extra.MAX = 3             -- extra steps named at most
Extra.LABEL = 40          -- characters of a step's text

local function hash(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 16777216 end
    return string.format("%06x", h)
end

-- a step's text, plain and short (colors, icons and the separators of our
-- messages removed)
local function clean(text)
    text = tostring(text or "")
    text = text:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cRXP_[%u_]+_", ""):gsub("|r", "")
    text = text:gsub("[%^|,:]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if #text > Extra.LABEL then
        local cut = Extra.LABEL - 3
        while cut > 1 and text:byte(cut + 1) and text:byte(cut + 1) >= 128 and text:byte(cut + 1) < 192 do cut = cut - 1 end
        text = text:sub(1, cut) .. "..."
    end
    return text
end

function Extra.StepText(step)
    if type(step) ~= "table" then return "" end
    for _, el in ipairs(step.elements or {}) do
        local t = type(el) == "table" and ns.Plain(el.text)
        if type(t) == "string" and t:find("%S") then return clean(t) end
    end
    return ""
end

-- my next steps: { key, lines = {…}, byLine = { [line] = { index, label } } }
function Extra.Mine()
    local RXPA = ns.RXPAdapter
    local guide = RXPA and RXPA.CurrentGuide()
    local index = guide and RXPA.CurrentStepIndex()
    local gid = guide and ns.Num(guide.guideId)
    if not (guide and index and gid and guide.steps) then return nil end
    local out = { key = hash(RXPA.GuideKey(guide)), lines = {}, byLine = {} }
    for i = index, math.min(#guide.steps, index + Extra.WINDOW - 1) do
        local step = guide.steps[i]
        local id = type(step) == "table" and ns.Num(step.stepId)
        if id then
            local line = id - gid
            out.lines[#out.lines + 1] = line
            out.byLine[line] = { index = i, label = Extra.StepText(step) }
        end
    end
    return out
end

function Extra.EncodeLines(mine)
    if not mine then return "" end
    return mine.key .. "^" .. table.concat(mine.lines, ",")
end

function Extra.DecodeLines(key, text)
    local lines, set = {}, {}
    for n in tostring(text or ""):gmatch("%d+") do
        n = tonumber(n)
        lines[#lines + 1] = n
        set[n] = true
    end
    if #lines == 0 then return nil end
    local lo, hi = lines[1], lines[1]
    for _, n in ipairs(lines) do lo = math.min(lo, n); hi = math.max(hi, n) end
    return { key = key, set = set, lo = lo, hi = hi }
end

--[[ My extra steps: lines in my next steps that a groupmate looking at the
same stretch of the same guide doesn't have.
peers: { [name] = { lines = DecodeLines(…) } }
Returns { { line, index, label, missing = {names} } } in guide order ]]
function Extra.Compute(mine, peers)
    local out = {}
    if not mine then return out end
    local names = {}
    for name in pairs(peers or {}) do names[#names + 1] = name end
    table.sort(names)
    for _, line in ipairs(mine.lines) do
        local missing = {}
        for _, name in ipairs(names) do
            local l = peers[name].lines
            -- same guide, and the line lies inside what he sent: he'd have it
            if l and l.key == mine.key and line > l.lo and line < l.hi and not l.set[line] then
                missing[#missing + 1] = name
            end
        end
        if #missing > 0 then
            local s = mine.byLine[line]
            out[#out + 1] = { line = line, index = s.index, label = s.label, missing = missing }
        end
    end
    return out
end

-- "x" payload: "34:Talk to Krom'zar|36:Kill …"
function Extra.EncodeMine(list)
    local parts = {}
    for i, e in ipairs(list or {}) do
        if i > Extra.MAX then break end
        parts[#parts + 1] = e.index .. ":" .. e.label
    end
    return table.concat(parts, "|")
end

function Extra.DecodeTheirs(text)
    local out = {}
    for part in tostring(text or ""):gmatch("[^|]+") do
        local idx, label = part:match("^(%d+):(.*)$")
        if idx then out[#out + 1] = { index = tonumber(idx), label = label } end
    end
    return out
end

return Extra
