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

function GuideBuilder.NameFor(kind, ids)
    local list = {}
    for i, id in ipairs(ids or {}) do list[i] = tostring(id) end
    return GuideBuilder.NAME .. " " .. (kind == "catchup" and "C" or "F") .. "-" .. hash(kind .. ":" .. table.concat(list, ","))
end

local function acceptLines(lines, p, L)
    lines[#lines + 1] = "step"
    local g = gotoLine(p.starter)
    if g then lines[#lines + 1] = g end
    local text = string.format(L.G_ACCEPT, clean(p.name))
    if not p.starter then text = text .. " (" .. L.G_NO_GIVER .. ")" end
    lines[#lines + 1] = string.format("    .accept %d >>%s", p.questId, text)
end

local function completeLines(lines, p, L)
    lines[#lines + 1] = "step"
    lines[#lines + 1] = string.format("    >>%s", string.format(L.G_COMPLETE, clean(p.name)))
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
            acceptLines(lines, p, L)
            completeLines(lines, p, L)
            turninLines(lines, p, L)
        end
    else
        for _, p in ipairs(picks) do acceptLines(lines, p, L) end
        for _, p in ipairs(picks) do completeLines(lines, p, L) end
        for _, p in ipairs(picks) do turninLines(lines, p, L) end
    end
    return table.concat(lines, "\n") .. "\n", name
end
