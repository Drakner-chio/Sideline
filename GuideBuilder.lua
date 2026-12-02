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
-- RestedXP keeps the first guide registered under a name, so every mini guide
-- gets its own name ("Sideline 3"). Returns text, name.
function GuideBuilder.NameFor(version)
    return GuideBuilder.NAME .. " " .. tostring(version or 1)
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
function GuideBuilder.Build(picks, main, version, L, opts)
    local name = GuideBuilder.NameFor(version)
    local lines = {
        "#forever",
        "#name " .. name,
        "#version " .. tostring(version or 1),
        "#group " .. GuideBuilder.GROUP,
    }
    if main and main.name then
        local next = main.group and (clean(main.group) .. "\\" .. clean(main.name)) or clean(main.name)
        lines[#lines + 1] = "#next " .. next
    end
    if opts and opts.sequential then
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
