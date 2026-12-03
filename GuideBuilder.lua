local _, ns = ...

local GuideBuilder = {}
ns.GuideBuilder = GuideBuilder

GuideBuilder.GROUP = "Sideline"
GuideBuilder.NAME = "Sideline"

local function clean(text)
    -- keep the guide syntax intact: no line breaks, no `>>`, no `[[`/`]]`
    text = tostring(text or "")
    text = text:gsub("[\r\n]", " "):gsub(">>", ">"):gsub("%[%[", "["):gsub("%]%]", "]")
    return text
end

local function coord(v)
    return string.format("%.2f", v)
end

local function gotoLine(pos)
    if not (pos and pos.map and pos.x and pos.y) then return nil end
    return string.format("    .goto %d,%s,%s", pos.map, coord(pos.x), coord(pos.y))
end

--[[ Builds the RestedXP guide text.
picks: ordered list of candidates (questId, name, starter, finisher)
main: { group, name } of the main guide (RestedXP continues there via #next)
version: number (newer replaces the older Sideline guide)
L: locale table
]]
-- A guide's name comes from what it contains (kind and quest ids), the same
-- on every client and in every language: "Sideline C-3f2a1b". So the whole
-- group builds the same guide under the same name and Syncline sees one guide.
-- (RestedXP keeps the first guide registered under a name; same name = same
-- content, so that is fine.)
local function hash(text)
    local h = 5381
    for i = 1, #text do h = (h * 33 + text:byte(i)) % 16777216 end
    return string.format("%06x", h)
end

-- Bump FORMAT whenever the guide text changes shape (and Group's PROTO with
-- it): a new name, so nobody reuses a text an older version built.
GuideBuilder.FORMAT = 3
-- Every step has the same number of lines on every client. Syncline matches
-- steps by their line in the guide; a line one client has and another hasn't
-- (no "From:", no #next, an older QuestieDB) would shift all later steps.
GuideBuilder.HEADER_LINES = 8
GuideBuilder.STEP_LINES = 12
local FILL = "    #sl"

function GuideBuilder.NameFor(kind, ids, travel)
    local list = {}
    for i, id in ipairs(ids or {}) do list[i] = tostring(id) end
    local key = "v" .. GuideBuilder.FORMAT .. ":" .. kind .. ":" .. table.concat(list, ",") .. (travel and travel ~= "" and ("/" .. travel) or "")
    return GuideBuilder.NAME .. " " .. (kind == "catchup" and "C" or "F") .. "-" .. hash(key)
end

-- travel steps: fly from a flight master, or take a zeppelin/boat (Travel.lua)
local function travelLines(lines, legs, L)
    for _, leg in ipairs(legs or {}) do
        lines[#lines + 1] = "step"
        if leg.kind == "fly" then
            local g = gotoLine(leg.from)
            if g then lines[#lines + 1] = g end
            -- RestedXP picks the flight by this name (English, from its own data);
            -- no comma: that would split the line's arguments
            local target = clean(tostring(leg.to.name):match("^([^,]+)") or leg.to.name)
            lines[#lines + 1] = string.format("    .fly %s >>%s", target, string.format(L.G_FLY, target))
        elseif leg.kind == "ship" then
            local tr = leg.transport
            local g = gotoLine(tr.from)
            if g then lines[#lines + 1] = g end
            local zone = clean(tr.toZoneName or tostring(tr.toZone))
            local text = string.format(tr.kind == "zeppelin" and L.G_ZEPPELIN or L.G_BOAT, zone)
            lines[#lines + 1] = string.format("    .zone %d >>%s", tr.toZone, text)
        end
    end
end
GuideBuilder.TravelLines = travelLines

local function acceptLines(lines, p, L)
    lines[#lines + 1] = "step"
    local g = gotoLine(p.starter)
    if g then lines[#lines + 1] = g end
    local text = string.format(L.G_ACCEPT, clean(p.name))
    if not p.starter then text = text .. " (" .. L.G_NO_GIVER .. ")" end
    lines[#lines + 1] = string.format("    .accept %d >>%s", p.questId, text)
end

GuideBuilder.MAX_TEXT = 220
GuideBuilder.MAX_COMPLETE = 6
GuideBuilder.SHORT_TEXT = 70

-- What to do: objective text, where (arrow to the nearest target), and one
-- .complete line per objective so RestedXP shows the progress ("0/30").
-- .isQuestNotComplete keeps the step until the quest is done, even if the
-- objective count from the data is off.
local function completeLines(lines, p, L)
    lines[#lines + 1] = "step"
    local o = p.obj or {}
    local first = o.targets and o.targets[1]
    local g = first and gotoLine(first.point)
    if g then lines[#lines + 1] = g end
    -- short: the arrow shows this line. "Quest: 9× Item" or "Erledige Quest";
    -- the long objective text only when nothing better is known
    local text
    if o.goals and #o.goals > 0 then
        local g = {}
        for i, s in ipairs(o.goals) do
            if i > 2 then break end
            g[#g + 1] = clean(s)
        end
        text = clean(p.name) .. ": " .. table.concat(g, ", ")
    elseif o.text and o.text ~= "" then
        text = clean(p.name) .. ": " .. clean(o.text)
    else
        text = string.format(L.G_COMPLETE, clean(p.name))
    end
    if #text > GuideBuilder.SHORT_TEXT then
        -- cut on a character boundary (UTF-8), not inside "ä" or "×"
        local cut = GuideBuilder.SHORT_TEXT - 3
        while cut > 1 and text:byte(cut + 1) and text:byte(cut + 1) >= 128 and text:byte(cut + 1) < 192 do cut = cut - 1 end
        text = text:sub(1, cut) .. "..."
    end
    lines[#lines + 1] = string.format("    >>%s", text)
    if o.targets and #o.targets > 0 then
        local names, seen = {}, {}
        for _, t in ipairs(o.targets) do
            if #names >= 2 then break end
            local n = clean(t.name)
            if n ~= "" and not seen[n] then seen[n] = true; names[#names + 1] = n end
        end
        if #names > 0 then
            lines[#lines + 1] = string.format("    >>%s", string.format(L.G_WHERE, table.concat(names, ", ")))
        end
    end
    for i = 1, math.min(o.count or 0, GuideBuilder.MAX_COMPLETE) do
        lines[#lines + 1] = string.format("    .complete %d,%d", p.questId, i)
    end
    lines[#lines + 1] = string.format("    .isQuestNotComplete %d", p.questId)
end

local function turninLines(lines, p, L)
    lines[#lines + 1] = "step"
    local g = gotoLine(p.finisher or p.starter)
    if g then lines[#lines + 1] = g end
    lines[#lines + 1] = string.format("    .turnin %d >>%s", p.questId, string.format(L.G_TURNIN, clean(p.name)))
end

-- opts.sequential: one quest after the other (catch-up: chains in order);
-- otherwise accept all, do all, turn in all (fillers nearby).
-- name: from NameFor; opts.display: the title RestedXP shows
function GuideBuilder.Build(picks, main, name, L, opts)
    opts = opts or {}
    local lines = {
        "#forever",
        "#name " .. name,
        "#version 1",
        "#group " .. GuideBuilder.GROUP,
    }
    if opts.display then lines[#lines + 1] = "#displayname " .. clean(opts.display) end
    if main and main.name then
        local next = main.group and (clean(main.group) .. "\\" .. clean(main.name)) or clean(main.name)
        lines[#lines + 1] = "#next " .. next
    end
    if opts.sequential then
        for _, p in ipairs(picks) do
            travelLines(lines, p.travel, L)
            acceptLines(lines, p, L)
            completeLines(lines, p, L)
            travelLines(lines, p.travelTurnin, L)
            turninLines(lines, p, L)
        end
    else
        for _, p in ipairs(picks) do acceptLines(lines, p, L) end
        for _, p in ipairs(picks) do completeLines(lines, p, L) end
        for _, p in ipairs(picks) do turninLines(lines, p, L) end
    end
    return table.concat(GuideBuilder.Pad(lines), "\n") .. "\n", name
end

-- header and every step to a fixed number of lines (see STEP_LINES)
function GuideBuilder.Pad(lines)
    local out, size, inStep = {}, 0, false
    local function fill(to)
        while size < to do out[#out + 1] = inStep and FILL or "#sl"; size = size + 1 end
    end
    for _, line in ipairs(lines) do
        if line == "step" then
            fill(inStep and GuideBuilder.STEP_LINES or GuideBuilder.HEADER_LINES)
            inStep, size = true, 0
        end
        out[#out + 1] = line
        size = size + 1
    end
    fill(inStep and GuideBuilder.STEP_LINES or GuideBuilder.HEADER_LINES)
    return out
end
