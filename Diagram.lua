local _, ns = ...

-- A quest chain as a diagram: columns by depth (prerequisites left), lines
-- from each prerequisite to the quests it opens. Colours: done, in the log,
-- can be taken now, locked. A click on a quest pins its quest giver on the
-- map (and sets a TomTom arrow when TomTom is there).
local Diagram = {}
ns.Diagram = Diagram

local NODE_W, NODE_H, COL_GAP, ROW_GAP, BAND_GAP = 168, 34, 36, 10, 26
local MAX_W, MAX_H = 980, 560
-- columns that fit side by side; longer chains wrap into bands below
Diagram.WRAP = math.floor((MAX_W - 20 + COL_GAP) / (NODE_W + COL_GAP))

local COLORS = {
    done = { 0.49, 0.88, 0.54 }, active = { 0.31, 0.76, 0.97 },
    open = { 0.95, 0.95, 0.95 }, locked = { 0.45, 0.47, 0.5 },
}

-- Plain layout: { nodes = { {id, col, row, state, gx, gy, band} }, edges = { {from, to, wraps} },
-- cols, rows, gridCols, gridRows }. Chains longer than `wrap` columns continue
-- in a new band below (gx, gy: grid position; gy counts rows across bands).
function Diagram.Layout(id, data, wrap)
    wrap = wrap or Diagram.WRAP
    local depth = ns.Chains.Component(id, data)
    local cols = {}
    local maxCol = 0
    for q, d in pairs(depth) do
        cols[d] = cols[d] or {}
        table.insert(cols[d], q)
        if d > maxCol then maxCol = d end
    end
    local level = data.level or function() return 0 end
    local layout = { nodes = {}, edges = {}, cols = maxCol, rows = 0, focus = id }
    local pos = {}
    for c = 1, maxCol do
        local list = cols[c] or {}
        table.sort(list, function(a, b)
            local la, lb = level(a), level(b)
            if la ~= lb then return la < lb end
            return a < b
        end)
        for r, q in ipairs(list) do
            pos[q] = true
            layout.nodes[#layout.nodes + 1] = {
                id = q, col = c, row = r, state = ns.Chains.State(q, data, data.done, data.active),
            }
        end
        if #list > layout.rows then layout.rows = #list end
    end
    local band = {}
    for _, n in ipairs(layout.nodes) do
        n.band = math.floor((n.col - 1) / wrap)
        n.gx = (n.col - 1) % wrap + 1
        n.gy = n.band * layout.rows + n.row
        band[n.id] = n.band
    end
    layout.bands = math.floor((maxCol - 1) / wrap) + 1
    layout.gridCols = math.min(maxCol, wrap)
    layout.gridRows = layout.bands * layout.rows
    for q in pairs(depth) do
        local single, group = data.pre(q)
        for _, p in ipairs(single or {}) do
            if pos[p] then layout.edges[#layout.edges + 1] = { from = p, to = q, any = true, wraps = band[p] ~= band[q] } end
        end
        for _, p in ipairs(group or {}) do
            if pos[p] then layout.edges[#layout.edges + 1] = { from = p, to = q, wraps = band[p] ~= band[q] } end
        end
    end
    return layout
end

-- Pins the quest giver closest to me on the map; TomTom arrow if available.
function Diagram.Pin(id)
    local L = ns.L
    local QS = ns.QuestSource
    local points = QS.Givers(id, "s")
    local pt = QS.Nearest(points, ns.Geo.Player()) or points[1]
    if not pt then ns.Print(string.format(L.PIN_NONE, QS.Name(id))); return false end
    local name = QS.Name(id)
    local cmap, point = _G.C_Map, _G.UiMapPoint
    local pinned = false
    if cmap and cmap.SetUserWaypoint and point and point.CreateFromCoordinates then
        local wp = ns.Call(point.CreateFromCoordinates, pt.map, pt.x / 100, pt.y / 100)
        if wp then
            ns.Call(cmap.SetUserWaypoint, wp)
            local st = _G.C_SuperTrack
            if st and st.SetSuperTrackedUserWaypoint then ns.Call(st.SetSuperTrackedUserWaypoint, true) end
            pinned = true
        end
    end
    local tomtom = _G.TomTom
    if type(tomtom) == "table" and type(tomtom.AddWaypoint) == "function" then
        ns.CallMethod(tomtom, "AddWaypoint", pt.map, pt.x / 100, pt.y / 100, { title = name, from = "Sideline" })
        pinned = true
    end
    if pinned then ns.Print(string.format(L.PINNED, name, pt.x, pt.y)) end
    return pinned
end

local function tooltip(owner, lines)
    local tip = _G.GameTooltip
    if not tip then return end
    tip:SetOwner(owner, "ANCHOR_RIGHT")
    for i, line in ipairs(lines) do
        if i == 1 then tip:AddLine(tostring(line)) else tip:AddLine(tostring(line), 1, 1, 1, true) end
    end
    tip:Show()
end

local function create()
    if Diagram.frame then return Diagram.frame end
    local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    f:SetSize(600, 400)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        f:SetBackdropColor(0.05, 0.06, 0.08, 0.96)
        f:SetBackdropBorderColor(0.31, 0.76, 0.97, 0.8)
    end
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 10, -8)
    f.legend = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.legend:SetPoint("TOPLEFT", 10, -24)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)

    local scroll = CreateFrame("ScrollFrame", nil, f)
    scroll:SetPoint("TOPLEFT", 10, -42)
    scroll:SetPoint("BOTTOMRIGHT", -10, 10)
    local canvas = CreateFrame("Frame", nil, scroll)
    canvas:SetSize(100, 100)
    scroll:SetScrollChild(canvas)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        if ns.IsTrue(ns.Call(_G.IsShiftKeyDown)) then
            local x = (self:GetHorizontalScroll() or 0) - delta * 60
            self:SetHorizontalScroll(math.max(0, math.min(x, self:GetHorizontalScrollRange() or 0)))
        else
            local y = (self:GetVerticalScroll() or 0) - delta * 40
            self:SetVerticalScroll(math.max(0, math.min(y, self:GetVerticalScrollRange() or 0)))
        end
    end)
    f.scroll, f.canvas = scroll, canvas
    f.nodes, f.lines = {}, {}
    f:Hide()
    Diagram.frame = f
    return f
end

local function node(f, i)
    if f.nodes[i] then return f.nodes[i] end
    local b = CreateFrame("Button", nil, f.canvas, "BackdropTemplate")
    b:SetSize(NODE_W, NODE_H)
    if b.SetBackdrop then
        b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    end
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("TOPLEFT", 6, -4)
    b.text:SetPoint("BOTTOMRIGHT", -6, 4)
    b.text:SetJustifyH("LEFT")
    b:SetScript("OnClick", function(self) Diagram.Pin(self.questId) end)
    b:SetScript("OnEnter", function(self) tooltip(self, self.tip) end)
    b:SetScript("OnLeave", function() if _G.GameTooltip then _G.GameTooltip:Hide() end end)
    f.nodes[i] = b
    return b
end

local function line(f, i)
    if f.lines[i] then return f.lines[i] end
    local l = f.canvas.CreateLine and f.canvas:CreateLine(nil, "BACKGROUND") or nil
    if l and l.SetThickness then l:SetThickness(1.5) end
    f.lines[i] = l or false
    return f.lines[i]
end

function Diagram.Open(id)
    local QS, L = ns.QuestSource, ns.L
    if not (QS.IndexReady() and id) then return end
    local data = ns.QuestData()
    data.ok = function(q) return data.done(q) end
    data.level = function(q) return QS.QuestLevel(q) or 0 end
    local layout = Diagram.Layout(id, data)
    Diagram.layout = layout
    local f = create()
    f.title:SetText(string.format(L.DIAGRAM_TITLE, ns.QuestLabel(id), #layout.nodes))
    f.legend:SetText(L.DIAGRAM_LEGEND)

    local w = layout.gridCols * (NODE_W + COL_GAP) - COL_GAP
    local h = layout.gridRows * (NODE_H + ROW_GAP) - ROW_GAP + (layout.bands - 1) * BAND_GAP
    f.canvas:SetSize(math.max(w, 10), math.max(h, 10))
    f:SetSize(math.min(MAX_W, w + 20), math.min(MAX_H, h + 54))

    local byId = {}
    for i, n in ipairs(layout.nodes) do
        local b = node(f, i)
        b.questId = n.id
        local c = COLORS[n.state]
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", (n.gx - 1) * (NODE_W + COL_GAP), -((n.gy - 1) * (NODE_H + ROW_GAP) + n.band * BAND_GAP))
        if b.SetBackdropColor then
            b:SetBackdropColor(c[1] * 0.18, c[2] * 0.18, c[3] * 0.18, 0.95)
            local edge = n.id == id and { 1, 0.82, 0.2 } or c
            b:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
        end
        local level = QS.QuestLevel(n.id) or 0
        b.text:SetText(string.format("[%d] %s", level, ns.QuestLabel(n.id)))
        if b.text.SetTextColor then b.text:SetTextColor(c[1], c[2], c[3]) end
        b.tip = { ns.QuestLabel(n.id), L["STATE_" .. n.state], "#" .. n.id, L.CLICK_PIN }
        b:Show()
        byId[n.id] = b
    end
    for i = #layout.nodes + 1, #f.nodes do f.nodes[i]:Hide() end

    for i, e in ipairs(layout.edges) do
        local l = line(f, i)
        if l then
            -- into the next band: from the bottom of the last box to the top of the first
            l:SetStartPoint(e.wraps and "BOTTOM" or "RIGHT", byId[e.from])
            l:SetEndPoint(e.wraps and "TOP" or "LEFT", byId[e.to])
            local done = data.done(e.from)
            if l.SetColorTexture then
                if done then l:SetColorTexture(0.49, 0.88, 0.54, 0.7) else l:SetColorTexture(0.6, 0.62, 0.66, 0.5) end
            end
            l:Show()
        end
    end
    for i = #layout.edges + 1, #f.lines do if f.lines[i] then f.lines[i]:Hide() end end
    f:Show()
end
