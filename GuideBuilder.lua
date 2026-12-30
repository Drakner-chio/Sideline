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
GuideBuilder.FORMAT = 10
-- Every step has the same number of lines on every client. Syncline matches
-- steps by their line in the guide; a line one client has and another hasn't
-- (no "From:", no #next, an older QuestieDB) would shift all later steps.
GuideBuilder.HEADER_LINES = 8
GuideBuilder.STEP_LINES = 14
local FILL = "    #sl"

function GuideBuilder.NameFor(kind, ids, travel)
    local list = {}
    for i, id in ipairs(ids or {}) do list[i] = tostring(id) end
    local key = "v" .. GuideBuilder.FORMAT .. ":" .. kind .. ":" .. table.concat(list, ",") .. (travel and travel ~= "" and ("/" .. travel) or "")
    local letter = kind == "catchup" and "C" or kind == "turnin" and "T" or kind == "item" and "I"
        or kind == "farm" and "R" or "F"
    return GuideBuilder.NAME .. " " .. letter .. "-" .. hash(key)
end

-- RestedXP's look: the chat bubble for "talk to", colored names
local BUBBLE = "|Tinterface/worldmap/chatbubble_64grey.blp:20|t"
local function friendly(n) return "|cRXP_FRIENDLY_" .. n .. "|r" end
local function enemy(n) return "|cRXP_ENEMY_" .. n .. "|r" end
local function pick(n) return "|cRXP_PICK_" .. n .. "|r" end
local function loot(n) return "|cRXP_LOOT_" .. n .. "|r" end
-- names as arguments: RestedXP splits .target/.mob at ";" (not ",")
local function arg(n) return (clean(n):gsub(";", "")) end

local function short(text)
    if #text <= GuideBuilder.SHORT_TEXT then return text end
    -- cut on a character boundary (UTF-8), not inside "ä" or "×"
    local cut = GuideBuilder.SHORT_TEXT - 3
    while cut > 1 and text:byte(cut + 1) and text:byte(cut + 1) >= 128 and text:byte(cut + 1) < 192 do cut = cut - 1 end
    return text:sub(1, cut) .. "..."
end

local function list(names, max)
    local out, seen = {}, {}
    for _, n in ipairs(names or {}) do
        n = clean(n)
        if n ~= "" and not seen[n] and #out < (max or 2) then seen[n] = true; out[#out + 1] = n end
    end
    return out
end

GuideBuilder.MAX_TEXT = 220
GuideBuilder.MAX_COMPLETE = 6
GuideBuilder.SHORT_TEXT = 70
GuideBuilder.MAX_QUESTS_PER_TALK = 6
GuideBuilder.MAX_PART_LINES = 3
GuideBuilder.MAX_COLLECT = 8

---------------------------------------------------------------------------
-- Steps: built as a list first, then talks at the same giver are merged
-- (turn in A + accept B at one NPC is one step, as in RestedXP's guides)
---------------------------------------------------------------------------
local function giverKey(g)
    if not g then return nil end
    if g.kind and g.id then return g.kind .. g.id end
    return nil
end

local function talkStep(giver, quest, what)
    return { kind = "talk", giver = giver, key = giverKey(giver),
             turnins = what == "turnin" and { quest } or {}, accepts = what == "accept" and { quest } or {} }
end

local function mergeTalks(steps)
    local out = {}
    for _, st in ipairs(steps) do
        local last = out[#out]
        local clash = false
        if st.kind == "talk" and last and last.kind == "talk" then
            -- a quest taken in the last step can't be handed in within it (turn-ins come first)
            for _, t in ipairs(st.turnins) do
                for _, a in ipairs(last.accepts) do if a.questId == t.questId then clash = true end end
            end
        end
        if st.kind == "talk" and last and last.kind == "talk" and st.key and st.key == last.key and not clash
            and #last.turnins + #last.accepts < GuideBuilder.MAX_QUESTS_PER_TALK then
            for _, q in ipairs(st.turnins) do last.turnins[#last.turnins + 1] = q end
            for _, q in ipairs(st.accepts) do last.accepts[#last.accepts + 1] = q end
        else
            out[#out + 1] = st
        end
    end
    return out
end

local function renderTalk(lines, st, L)
    lines[#lines + 1] = "step"
    local g = st.giver
    local gl = g and gotoLine(g)
    if gl then lines[#lines + 1] = gl end
    local name = g and g.name and clean(g.name) or nil
    if g and g.kind == "item" and g.id then
        lines[#lines + 1] = string.format("    .use %d >>%s", g.id, string.format(L.G_USE_START, loot(name or ("#" .. g.id))))
    elseif g and g.kind == "object" and name then
        lines[#lines + 1] = "    >>" .. string.format(L.G_CLICK, pick(name))
    elseif g and name then
        lines[#lines + 1] = "    >>" .. BUBBLE .. string.format(L.G_TALK, friendly(name))
    end
    for _, q in ipairs(st.turnins) do
        lines[#lines + 1] = string.format("    .turnin %d >>%s", q.questId, string.format(L.G_TURNIN, clean(q.name)))
    end
    for _, q in ipairs(st.accepts) do
        local text = string.format(L.G_ACCEPT, clean(q.name))
        if not g then text = text .. " (" .. L.G_NO_GIVER .. ")" end
        -- one player can take it and share it with the group
        if ns.Share and ns.Share.Shareable(q.questId) then text = text .. " (" .. L.G_SHAREABLE .. ")" end
        lines[#lines + 1] = string.format("    .accept %d >>%s", q.questId, text)
    end
    if g and g.kind == "npc" and name then lines[#lines + 1] = "    .target " .. arg(name) end
end

-- What to do, as RestedXP writes it: "Kill X. Loot them for Y", progress
-- per objective (.complete, "0/9"), the mobs marked (.mob).
-- .isQuestNotComplete keeps the step until the quest is done, even if the
-- objective count from the data is off.
local function partLine(part, L)
    local k = part.kind
    if k == "kill" then
        return string.format(L.G_KILL, enemy(clean(part.name)))
    elseif k == "loot" then
        return string.format(L.G_KILL_LOOT, enemy(table.concat(list(part.sources), ", ")), loot(clean(part.name)))
    elseif k == "pick" then
        return string.format(L.G_PICK_LOOT, pick(table.concat(list(part.sources, 1), ", ")), loot(clean(part.name)))
    elseif k == "click" then
        return string.format(L.G_CLICK, pick(clean(part.name)))
    elseif k == "collect" then
        return string.format(L.G_COLLECT, loot(clean(part.name)))
    end
end

-- one quest's objectives at places far apart (one item here, the other there):
-- groups of parts that are close to each other, in objective order
local function placeGroups(o)
    local groups = {}
    for _, part in ipairs(o.parts or {}) do
        local home
        for _, g in ipairs(groups) do
            local d = part.point and g.point and ns.Geo and ns.Geo.Distance(part.point, g.point)
            -- split only when we know it's far: no spot or no distance keeps them together
            if not (part.point and g.point) or not d or d <= GuideBuilder.TOGETHER_YARDS then home = g; break end
        end
        if not home then home = { point = part.point, parts = {} }; groups[#groups + 1] = home end
        home.parts[#home.parts + 1] = part
    end
    return groups
end

-- one step per place: its arrow, its objectives, its .complete lines
local function renderDoSplit(lines, p, groups, L)
    local o = p.obj
    local covered = {}
    for _, g in ipairs(groups) do
        for _, part in ipairs(g.parts) do if part.index then covered[part.index] = true end end
    end
    for gi, g in ipairs(groups) do
        lines[#lines + 1] = "step"
        local gl = g.point and gotoLine(g.point)
        if gl then lines[#lines + 1] = gl end
        local mobs, idx = {}, {}
        for _, part in ipairs(g.parts) do
            local t = partLine(part, L)
            if t then lines[#lines + 1] = "    >>" .. t end
            for _, m in ipairs(part.mobs or {}) do mobs[#mobs + 1] = m end
            if part.index then idx[#idx + 1] = part.index end
        end
        -- objectives without a part of their own (reputation …) go with the last place
        if gi == #groups then
            for i = 1, math.min(o.count or 0, GuideBuilder.MAX_COMPLETE) do
                if not covered[i] then idx[#idx + 1] = i end
            end
        end
        table.sort(idx)
        for _, i in ipairs(idx) do lines[#lines + 1] = string.format("    .complete %d,%d", p.questId, i) end
        local m = list(mobs, 3)
        if #m > 0 then
            for i, n in ipairs(m) do m[i] = arg(n) end
            lines[#lines + 1] = "    .mob " .. table.concat(m, ";")
        end
        lines[#lines + 1] = string.format("    .isQuestNotComplete %d", p.questId)
    end
end

local function renderDo(lines, st, L)
    local quests = st.quests or { st.quest }
    if #quests == 1 and quests[1].obj then
        local groups = placeGroups(quests[1].obj)
        if #groups > 1 then return renderDoSplit(lines, quests[1], groups, L) end
    end
    lines[#lines + 1] = "step"
    local first
    for _, p in ipairs(quests) do
        local o = p.obj or {}
        first = first or (o.targets and o.targets[1] and o.targets[1].point)
    end
    local g = first and gotoLine(first)
    if g then lines[#lines + 1] = g end
    local texts, mobs, completes = {}, {}, {}
    for _, p in ipairs(quests) do
        local o = p.obj or {}
        local own = 0
        for _, part in ipairs(o.parts or {}) do
            local t = partLine(part, L)
            if t and #texts < GuideBuilder.MAX_PART_LINES then texts[#texts + 1] = t; own = own + 1 end
            for _, m in ipairs(part.mobs or {}) do mobs[#mobs + 1] = m end
        end
        if own == 0 and #texts < GuideBuilder.MAX_PART_LINES then
            -- nothing structured known: the quest's own words, short
            if o.text and o.text ~= "" then
                texts[#texts + 1] = short(clean(p.name) .. ": " .. clean(o.text))
            else
                texts[#texts + 1] = string.format(L.G_COMPLETE, clean(p.name))
            end
        end
        local room = math.floor(GuideBuilder.MAX_COMPLETE / #quests)
        for i = 1, math.min(o.count or 0, room) do
            completes[#completes + 1] = string.format("    .complete %d,%d", p.questId, i)
        end
    end
    for _, t in ipairs(texts) do lines[#lines + 1] = "    >>" .. t end
    for _, c in ipairs(completes) do lines[#lines + 1] = c end
    local m = list(mobs, 3)
    if #m > 0 then
        for i, n in ipairs(m) do m[i] = arg(n) end
        lines[#lines + 1] = "    .mob " .. table.concat(m, ";")
    end
    for _, p in ipairs(quests) do
        lines[#lines + 1] = string.format("    .isQuestNotComplete %d", p.questId)
    end
end

-- objectives close to each other: one step for both (kill there, loot here)
GuideBuilder.TOGETHER_YARDS = 150
GuideBuilder.MAX_QUESTS_PER_DO = 2
local function doPoint(p)
    local o = p.obj
    return o and o.targets and o.targets[1] and o.targets[1].point
end
local function mergeDos(steps)
    local out = {}
    for _, st in ipairs(steps) do
        local last = out[#out]
        if st.kind == "do" and last and last.kind == "do" and #last.quests < GuideBuilder.MAX_QUESTS_PER_DO then
            local a, b = doPoint(last.quests[#last.quests]), doPoint(st.quest)
            local d = a and b and ns.Geo and ns.Geo.Distance(a, b)
            if d and d <= GuideBuilder.TOGETHER_YARDS then
                last.quests[#last.quests + 1] = st.quest
            else
                st.quests = { st.quest }; out[#out + 1] = st
            end
        else
            if st.kind == "do" then st.quests = { st.quest } end
            out[#out + 1] = st
        end
    end
    return out
end

-- travel: fly from a flight master, or take a zeppelin/boat (Travel.lua)
local function travelSteps(steps, legs)
    for _, leg in ipairs(legs or {}) do steps[#steps + 1] = { kind = "travel", leg = leg } end
end

-- the zone a flight path lies in (its point is on the continent map)
local function zoneOf(p)
    if not (p and p.map) then return nil end
    local cmap = _G.C_Map
    if p.instance and cmap and cmap.GetMapInfoAtPosition and p.x and p.y and (p.map == 1414 or p.map == 1415) then
        local info = ns.Call(cmap.GetMapInfoAtPosition, p.map, p.x / 100, p.y / 100)
        local id = type(info) == "table" and ns.Num(info.mapID)
        if id then return id end
    end
    return p.map
end

local function zoneName(map)
    local cmap = _G.C_Map
    local info = cmap and ns.Call(cmap.GetMapInfo, map)
    local name = type(info) == "table" and ns.Plain(info.name)
    return type(name) == "string" and name ~= "" and name or ("#" .. map)
end

-- RestedXP's .zone only ticks when the map you stand on is exactly that ID.
-- Quest givers often stand on a smaller map inside a zone (a cave, a building,
-- a town with its own map): travel steps aim at the zone, and .zoneskip lists
-- the zone with all its smaller maps, so any of them counts as "arrived".
local ZONE_TYPE = 3       -- Enum.UIMapType.Zone; 4 Dungeon, 5 Micro, 6 Orphan
GuideBuilder.MAX_ZONE_MAPS = 24

-- the zone a map belongs to (itself if it is a zone or bigger)
local function zoneLevel(map)
    local cmap = _G.C_Map
    if not (map and cmap and cmap.GetMapInfo) then return map end
    local at, seen = map, 0
    while seen < 6 do
        local info = ns.Call(cmap.GetMapInfo, at)
        local kind = type(info) == "table" and ns.Num(info.mapType)
        local parent = type(info) == "table" and ns.Num(info.parentMapID)
        if not kind or kind <= ZONE_TYPE or not parent or parent == 0 then break end
        at, seen = parent, seen + 1
    end
    return at
end
GuideBuilder.ZoneLevel = zoneLevel

-- the zone and every smaller map in it: "1446/1447/…" for .zoneskip
local function zoneFamily(map)
    local ids, seen = { map }, { [map] = true }
    local cmap = _G.C_Map
    local kids = cmap and cmap.GetMapChildrenInfo and ns.Call(cmap.GetMapChildrenInfo, map, nil, true)
    for _, k in ipairs(type(kids) == "table" and kids or {}) do
        local id = type(k) == "table" and ns.Num(k.mapID)
        local kind = type(k) == "table" and ns.Num(k.mapType)
        -- smaller maps of this zone only (not a neighbouring zone shown on it)
        if id and not seen[id] and (not kind or kind > ZONE_TYPE) then
            seen[id] = true
            ids[#ids + 1] = id
            if #ids >= GuideBuilder.MAX_ZONE_MAPS then break end
        end
    end
    return table.concat(ids, "/")
end
GuideBuilder.ZoneFamily = zoneFamily

-- where the steps leave you: walking into another zone gets its own step
-- ("Reist nach Tanaris"), shown together with the next one (#completewith
-- next) so the arrow already points at the quest giver.
local function walkInto(steps, at, point)
    local to = point and point.map and zoneLevel(point.map)
    if to and at and zoneLevel(at) ~= to then
        steps[#steps + 1] = { kind = "walk", map = to }
    end
    return to or at
end

local function afterLegs(at, legs)
    for _, leg in ipairs(legs or {}) do
        if leg.kind == "fly" then at = zoneOf(leg.to) or at
        elseif leg.kind == "ship" and leg.transport then at = leg.transport.toZone or at end
    end
    return at
end

local function renderTravel(lines, st, L)
    local leg = st.leg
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
        local to = zoneLevel(tr.toZone)
        lines[#lines + 1] = string.format("    .zone %d >>%s", to, text)
        -- arrived (or already there): anywhere in that zone counts
        lines[#lines + 1] = "    .zoneskip " .. zoneFamily(to)
    end
end

-- old entry point, used by tests and tools
function GuideBuilder.TravelLines(lines, legs, L)
    for _, leg in ipairs(legs or {}) do renderTravel(lines, { leg = leg }, L) end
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
        "#group " .. (opts.group or GuideBuilder.GROUP),
    }
    if opts.display then lines[#lines + 1] = "#displayname " .. clean(opts.display) end
    if main and main.name then
        local next = main.group and (clean(main.group) .. "\\" .. clean(main.name)) or clean(main.name)
        lines[#lines + 1] = "#next " .. next
    end
    local steps = {}
    local function giverOf(p, which)
        if which == "f" then return p.finisher or (p.starter and p.starter.map and p.starter) or nil end
        return p.starter
    end
    if opts.route then
        -- Route.lua: stops in walking order, travel before a stop
        local at = opts.start and opts.start.map or nil
        for _, stop in ipairs(opts.route) do
            travelSteps(steps, stop.travel)
            at = afterLegs(at, stop.travel)
            at = walkInto(steps, at, stop.point)
            local p = stop.quest
            if stop.kind == "bank" then steps[#steps + 1] = { kind = "bank", stop = stop }
            elseif stop.kind == "note" then steps[#steps + 1] = { kind = "note", stop = stop }
            elseif stop.kind == "accept" then steps[#steps + 1] = talkStep(giverOf(p, "s"), p, "accept")
            elseif stop.kind == "do" then steps[#steps + 1] = { kind = "do", quest = p }
            else steps[#steps + 1] = talkStep(giverOf(p, "f"), p, "turnin") end
        end
    elseif opts.sequential then
        for _, p in ipairs(picks) do
            travelSteps(steps, p.travel)
            steps[#steps + 1] = talkStep(giverOf(p, "s"), p, "accept")
            steps[#steps + 1] = { kind = "do", quest = p }
            travelSteps(steps, p.travelTurnin)
            steps[#steps + 1] = talkStep(giverOf(p, "f"), p, "turnin")
        end
    else
        -- the same giver's quests next to each other, then merged
        local function grouped(which, what)
            local order, byKey = {}, {}
            for _, p in ipairs(picks) do
                local g = giverOf(p, which)
                local key = giverKey(g) or ("q" .. p.questId)
                if not byKey[key] then byKey[key] = {}; order[#order + 1] = key end
                table.insert(byKey[key], p)
            end
            for _, key in ipairs(order) do
                for _, p in ipairs(byKey[key]) do steps[#steps + 1] = talkStep(giverOf(p, which), p, what) end
            end
        end
        grouped("s", "accept")
        for _, p in ipairs(picks) do steps[#steps + 1] = { kind = "do", quest = p } end
        grouped("f", "turnin")
    end
    for _, st in ipairs(mergeDos(mergeTalks(steps))) do
        if st.kind == "talk" then renderTalk(lines, st, L)
        elseif st.kind == "do" then renderDo(lines, st, L)
        elseif st.kind == "note" then
            -- a hand-written step (Dungeons.lua scripts): where, and what to do
            lines[#lines + 1] = "step"
            local gl = st.stop.point and gotoLine(st.stop.point)
            if gl then lines[#lines + 1] = gl end
            for _, l in ipairs(st.stop.lines or {}) do lines[#lines + 1] = l end
        elseif st.kind == "bank" then
            -- to the banker, take the items out (done when they're in the bags)
            local b = st.stop
            lines[#lines + 1] = "step"
            local gl = b.point and gotoLine(b.point)
            if gl then lines[#lines + 1] = gl end
            local names = {}
            for i, it in ipairs(b.items or {}) do
                if i > GuideBuilder.MAX_COLLECT then break end
                names[#names + 1] = loot(clean(it.name or ("#" .. it.item)))
            end
            local who = b.point and b.point.name and clean(b.point.name)
            lines[#lines + 1] = "    >>" .. BUBBLE .. string.format(L.G_BANK, who and friendly(who) or "", table.concat(names, ", "))
            for i, it in ipairs(b.items or {}) do
                if i > GuideBuilder.MAX_COLLECT then break end
                lines[#lines + 1] = string.format("    .collect %d,%d", it.item, it.count)
            end
            if who then lines[#lines + 1] = "    .target " .. arg(who) end
        elseif st.kind == "walk" then
            lines[#lines + 1] = "step"
            lines[#lines + 1] = "    #completewith next"
            lines[#lines + 1] = string.format("    .zone %d >>%s", st.map,
                string.format(L.G_WALK, "|cFFfa9602" .. clean(zoneName(st.map)) .. "|r"))
            lines[#lines + 1] = "    .zoneskip " .. zoneFamily(st.map)
        else renderTravel(lines, st, L) end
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
