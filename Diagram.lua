local _, ns = ...

-- A quest chain as a diagram: columns by depth (prerequisites left), lines
-- from each prerequisite to the quests it opens. Colours: done, in the log,
-- can be taken now, locked. A click on a quest pins its quest giver on the
-- map (and sets a TomTom arrow when TomTom is there).
local Diagram = {}
ns.Diagram = Diagram

local NODE_W, NODE_H, COL_GAP, ROW_GAP, BAND_GAP = 190, 48, 36, 10, 26
local MAX_W, MAX_H = 980, 560
-- columns that fit side by side; longer chains wrap into bands below
Diagram.WRAP = math.floor((MAX_W - 20 + COL_GAP) / (NODE_W + COL_GAP))

local COLORS = {
    done = { 0.36, 0.85, 0.48 }, active = { 0.31, 0.765, 0.969 },
    open = { 0.93, 0.94, 0.96 }, locked = { 0.42, 0.45, 0.50 },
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

local function create()
    if Diagram.frame then return Diagram.frame end
    local T, C = ns.Theme, ns.Theme.C
    T.Apply()
    local f = T.Window(600, 400, "diagramPos", "HIGH")
    f:RestorePosition("CENTER", 0, 0)
    f.legend = T.Text(f, "", 11, C.muted)
    f.legend:SetPoint("TOPLEFT", 12, -36)
    -- a guide up to the quest you looked for (ItemGuide.StartQuest)
    f.guide = T.FlatButton(f, ns.L.QUEST_GUIDE_BUTTON, 170, 22)
    f.guide:SetPoint("TOPRIGHT", -12, -31)
    f.guide.tip = ns.L.QUEST_GUIDE_TIP
    f.guide:SetScript("OnClick", function(self)
        if self.questId then ns.ItemGuide.StartQuest(self.questId) end
    end)

    local scroll = CreateFrame("ScrollFrame", nil, f)
    scroll:SetPoint("TOPLEFT", 12, -58)
    scroll:SetPoint("BOTTOMRIGHT", -12, 12)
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
    Diagram.frame = f
    return f
end

-- a box: dark fill, hairline in the state colour, accent bar on the left
local function node(f, i)
    if f.nodes[i] then return f.nodes[i] end
    local T = ns.Theme
    local b = CreateFrame("Button", nil, f.canvas)
    b:SetSize(NODE_W, NODE_H)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    T.Border(b, "line")
    b.bar = b:CreateTexture(nil, "ARTWORK")
    b.bar:SetWidth(3)
    b.bar:SetPoint("TOPLEFT", 1, -1)
    b.bar:SetPoint("BOTTOMLEFT", 1, 1)
    -- quest (up to two lines), below it the quest giver and what's in the way
    b.text = T.Text(b, "", 11)
    b.text:SetPoint("TOPLEFT", 9, -4)
    b.text:SetPoint("TOPRIGHT", -6, -4)
    b.text:SetHeight(26)
    if b.text.SetJustifyV then b.text:SetJustifyV("TOP") end
    if b.text.SetMaxLines then b.text:SetMaxLines(2) end
    b.sub = T.Text(b, "", 10)
    b.sub:SetPoint("BOTTOMLEFT", 9, 4)
    b.sub:SetPoint("BOTTOMRIGHT", -6, 4)
    if b.sub.SetWordWrap then b.sub:SetWordWrap(false) end
    b:SetScript("OnClick", function(self)
        -- shift-click: a guide up to this quest; click: map pin at its giver
        if ns.IsTrue(ns.Call(_G.IsShiftKeyDown)) then ns.ItemGuide.StartQuest(self.questId)
        else Diagram.Pin(self.questId) end
    end)
    b:SetScript("OnEnter", function(self)
        self.bg:SetColorTexture(self.color[1] * 0.3, self.color[2] * 0.3, self.color[3] * 0.3, 0.95)
        T.ShowTip(self, self.tip)
    end)
    b:SetScript("OnLeave", function(self)
        self.bg:SetColorTexture(self.color[1] * 0.16, self.color[2] * 0.16, self.color[3] * 0.16, 0.95)
        T.HideTip()
    end)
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
    f:SetSubtitle(string.format(L.DIAGRAM_TITLE, ns.QuestLabel(id), #layout.nodes))
    f.legend:SetText(L.DIAGRAM_LEGEND)
    -- the button builds a guide up to the quest you opened the diagram for
    local plan = ns.ItemGuide.PlanQuest(id)
    f.guide.questId = id
    f.guide:SetUsable(plan.chain ~= nil)
    f.guide.tip = plan.chain and string.format(L.QUEST_GUIDE_TIP_N, ns.QuestLabel(id), #plan.chain) or (plan.why or L.QUEST_GUIDE_UNSURE)

    local w = layout.gridCols * (NODE_W + COL_GAP) - COL_GAP
    local h = layout.gridRows * (NODE_H + ROW_GAP) - ROW_GAP + (layout.bands - 1) * BAND_GAP
    f.canvas:SetSize(math.max(w, 10), math.max(h, 10))
    f:SetSize(math.max(600, math.min(MAX_W, w + 26)), math.min(MAX_H, h + 72))

    local byId = {}
    for i, n in ipairs(layout.nodes) do
        local b = node(f, i)
        b.questId = n.id
        local c = COLORS[n.state]
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", (n.gx - 1) * (NODE_W + COL_GAP), -((n.gy - 1) * (NODE_H + ROW_GAP) + n.band * BAND_GAP))
        b.color = c
        b.bg:SetColorTexture(c[1] * 0.16, c[2] * 0.16, c[3] * 0.16, 0.95)
        b:SetEdgeColor(n.id == id and { 1, 0.82, 0.2, 1 } or { c[1] * 0.7, c[2] * 0.7, c[3] * 0.7, 1 })
        b.bar:SetColorTexture(c[1], c[2], c[3], 1)
        local level = QS.QuestLevel(n.id) or 0
        b.text:SetText(string.format("[%d] %s", level, ns.QuestLabel(n.id)))
        if b.text.SetTextColor then b.text:SetTextColor(c[1], c[2], c[3]) end
        local info = ns.Requirements.Info(n.id)
        local giver = info.giver and info.giver:gsub(" %(.*%)$", "") or L.REQ_NO_GIVER
        b.sub:SetText(info.hurdle and (giver .. " |cffff6b6b· " .. info.hurdle .. "|r") or giver)
        if b.sub.SetTextColor then b.sub:SetTextColor(0.62, 0.64, 0.68) end
        local tip = { ns.QuestLabel(n.id), L["STATE_" .. n.state] .. "  ·  #" .. n.id }
        tip[#tip + 1] = string.format(L.REQ_GIVER, info.giver or L.REQ_NO_GIVER)
        if info.finisher then tip[#tip + 1] = string.format(L.REQ_FINISHER, info.finisher) end
        if #info.lines > 0 then
            tip[#tip + 1] = L.REQ_HEAD
            for _, line in ipairs(info.lines) do tip[#tip + 1] = "  " .. line end
        end
        tip[#tip + 1] = L.CLICK_PIN
        if n.state ~= "done" then tip[#tip + 1] = L.SHIFT_CLICK_GUIDE end
        b.tip = tip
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
