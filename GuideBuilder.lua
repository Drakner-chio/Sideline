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

function GuideBuilder.Build(picks, main, version, L)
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

    -- accept everything first
    for _, p in ipairs(picks) do
        lines[#lines + 1] = "step"
        local g = gotoLine(p.starter)
        if g then lines[#lines + 1] = g end
        lines[#lines + 1] = string.format("    .accept %d >>%s", p.questId, string.format(L.G_ACCEPT, clean(p.name)))
    end
    -- then the objectives (step is done once the quest is complete)
    for _, p in ipairs(picks) do
        lines[#lines + 1] = "step"
        lines[#lines + 1] = string.format("    >>%s", string.format(L.G_COMPLETE, clean(p.name)))
        lines[#lines + 1] = string.format("    .isQuestComplete %d", p.questId)
    end
    -- then hand in
    for _, p in ipairs(picks) do
        lines[#lines + 1] = "step"
        local g = gotoLine(p.finisher or p.starter)
        if g then lines[#lines + 1] = g end
        lines[#lines + 1] = string.format("    .turnin %d >>%s", p.questId, string.format(L.G_TURNIN, clean(p.name)))
    end
    return table.concat(lines, "\n") .. "\n", name
end
