local _, ns = ...

-- Sideline's window: tabs, a list, buttons – in Syncline's look, or the look
-- of your skin (Theme.lua). Own frames only (no Blizzard popups, no global
-- frame names). What a tab shows comes from Views.lua.
local UI = {}
ns.UI = UI

UI.TABS = { "gaps", "check", "search", "bags", "chains", "dungeons", "wish" }
UI.tab = "gaps"
UI.offset = 0
UI.searchText = ""

local ROWS = 9
local ROW_H = 34
local WIDTH, HEIGHT = 530, 500
local PAD = 12

function UI.Create()
    if UI.frame then return UI.frame end
    local T, C, L = ns.Theme, ns.Theme.C, ns.L
    T.Apply()
    local f = T.Window(WIDTH, HEIGHT, "pos")
    f:RestorePosition("CENTER", 300, 60)

    -- tabs: flat buttons, the open one in the accent colour
    f.tabs = {}
    local tw = (WIDTH - 2 * PAD - (#UI.TABS - 1) * 4) / #UI.TABS
    for i, key in ipairs(UI.TABS) do
        local b = T.FlatButton(f, L["TAB_" .. key], tw, 24)
        b:SetPoint("TOPLEFT", PAD + (i - 1) * (tw + 4), -40)
        b:SetScript("OnClick", function() UI.Show(key) end)
        b.key = key
        f.tabs[i] = b
    end

    -- search box
    local box = T.Input(f, WIDTH - 2 * PAD, 26)
    box:SetScript("OnTextChanged", function(self, user)
        if not user then return end
        -- the Guides tab has its own search
        UI.SetBoxText(self:GetText() or "")
        UI.offset = 0
        UI.Render()
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:Hide()
    f.box = box

    f.status = T.Text(f, "", 12, C.muted)
    f.status:SetWidth(WIDTH - 2 * PAD)

    -- nothing to list: logo, message and a hint in the middle
    local empty = CreateFrame("Frame", nil, f)
    empty:SetSize(WIDTH - 4 * PAD, 170)
    empty:SetPoint("CENTER", 0, -10)
    empty.logo = empty:CreateTexture(nil, "ARTWORK")
    empty.logo:SetSize(48, 48)
    empty.logo:SetPoint("TOP", 0, 0)
    empty.logo:SetTexture(T.LOGO)
    empty.logo:SetAlpha(0.55)
    empty.title = T.Text(empty, "", 15)
    empty.title:SetPoint("TOP", empty.logo, "BOTTOM", 0, -12)
    empty.title:SetWidth(WIDTH - 4 * PAD)
    empty.title:SetJustifyH("CENTER")
    empty.hint = T.Text(empty, "", 12, C.muted)
    empty.hint:SetPoint("TOP", empty.title, "BOTTOM", 0, -8)
    empty.hint:SetWidth(WIDTH - 6 * PAD)
    empty.hint:SetJustifyH("CENTER")
    empty:Hide()
    f.empty = empty

    -- list: rows light up on hover
    f.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Button", nil, f)
        r:SetSize(WIDTH - 2 * PAD, ROW_H - 2)
        r.hi = r:CreateTexture(nil, "BACKGROUND")
        r.hi:SetAllPoints()
        r.hi:SetColorTexture(1, 1, 1, 0.045)
        r.hi:Hide()
        r.name = T.Text(r, "", 13)
        r.name:SetPoint("TOPLEFT", 8, -3)
        r.name:SetWidth(WIDTH - 2 * PAD - 16)
        r.name:SetWordWrap(false)
        r.info = T.Text(r, "", 11, C.muted)
        r.info:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 8, -2)
        r.info:SetWidth(WIDTH - 2 * PAD - 24)
        r.info:SetWordWrap(false)
        r:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
        r:SetScript("OnEnter", function(self)
            if self.onClick or self.tip then self.hi:Show() end
            ns.Theme.ShowTip(self, self.tip)
        end)
        r:SetScript("OnLeave", function(self) self.hi:Hide(); ns.Theme.HideTip() end)
        f.rows[i] = r
    end
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        UI.offset = math.max(0, (UI.offset or 0) - delta)
        UI.Render()
    end)

    -- footer
    local line = f:CreateTexture(nil, "BORDER")
    line:SetPoint("BOTTOMLEFT", 1, 72)
    line:SetPoint("BOTTOMRIGHT", -1, 72)
    line:SetHeight(1)
    line:SetColorTexture(C.line[1], C.line[2], C.line[3], C.line[4] or 1)
    f.summary = T.Text(f, "", 12, C.accent)
    f.summary:SetPoint("BOTTOMLEFT", PAD, 48)
    f.summary:SetWidth(WIDTH - 2 * PAD)
    f.more = T.Text(f, "", 11, C.faint)
    f.more:SetPoint("BOTTOMRIGHT", -PAD, 78)

    f.buttons = {}
    -- up to 4 buttons, sharing the width (placed in Render)
    local bw = (WIDTH - 2 * PAD - 2 * 6) / 3
    for i = 1, 4 do
        local b = T.FlatButton(f, "", bw, 26)
        b:SetPoint("BOTTOMLEFT", PAD + (i - 1) * (bw + 6), PAD)
        f.buttons[i] = b
    end

    UI.frame = f
    return f
end

-- the model of the shown tab (Views.lua)
function UI.Model()
    local view = ns.Views[UI.tab]
    return view and view() or { rows = {}, buttons = {} }
end

function UI.Render()
    local f = UI.Create()
    local L = ns.L
    f:SetSubtitle(L["TAB_" .. UI.tab])
    for _, b in ipairs(f.tabs) do b:SetPrimary(b.key == UI.tab) end
    local model = UI.Model()
    UI.lastModel = model

    local y = -74
    if model.search then
        f.box:ClearAllPoints()
        f.box:SetPoint("TOPLEFT", PAD, y)
        local want = UI.BoxText()
        if (f.box:GetText() or "") ~= want then f.box:SetText(want) end
        f.box:Show()
        y = y - 32
    else
        f.box:Hide()
    end
    local rowsShown = model.rows and #model.rows > 0
    if rowsShown or model.search then
        f.empty:Hide()
        f.status:ClearAllPoints()
        f.status:SetPoint("TOPLEFT", PAD, y)
        f.status:SetText(model.message or "")
        f.status:Show()
    else
        -- empty: the message big in the middle, with a hint what to do
        f.status:Hide()
        local first, rest = tostring(model.message or ""):match("^([^\n]*)\n?(.*)$")
        f.empty.title:SetText(first or "")
        f.empty.hint:SetText((rest ~= "" and rest) or model.hint or "")
        f.empty:Show()
    end
    y = y - 34

    local rows = model.rows or {}
    local fit = math.max(1, math.min(ROWS, math.floor((y + HEIGHT - 82) / ROW_H)))
    local maxOffset = math.max(0, #rows - fit)
    UI.offset = math.min(UI.offset or 0, maxOffset)
    for i, r in ipairs(f.rows) do
        local row = i <= fit and rows[i + UI.offset]
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", PAD, y - (i - 1) * ROW_H)
        if row then
            r.name:SetText(row.text or "")
            r.info:SetText(row.info or "")
            r.tip, r.onClick = row.tip, row.onClick
            r:Show()
        else
            r.tip, r.onClick = nil, nil
            r:Hide()
        end
    end
    f.more:SetText(#rows > fit and string.format(L.MORE_ROWS, UI.offset + 1, math.min(#rows, UI.offset + fit), #rows) or "")
    f.summary:SetText(model.summary or "")

    local count = math.max(1, math.min(#f.buttons, #(model.buttons or {})))
    local bw = (WIDTH - 2 * PAD - (count - 1) * 6) / math.max(3, count)
    for i, b in ipairs(f.buttons) do
        local spec = model.buttons and model.buttons[i]
        if spec then
            b:SetWidth(bw)
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", PAD + (i - 1) * (bw + 6), PAD)
            b:SetText(spec.label)
            b:SetScript("OnClick", spec.onClick)
            b.tip = spec.tip
            if spec.primary ~= nil then b:SetPrimary(spec.primary) else b:SetPrimary(i == 1 and spec.enabled) end
            b:SetUsable(spec.enabled)
            b:Show()
        else
            b:Hide()
        end
    end
end

function UI.Show(tab)
    if tab then
        if tab ~= UI.tab then UI.offset = 0 end
        UI.tab = tab
        if tab == "bags" then ns.RunBagCheck() end
    end
    UI.Create():Show()
    UI.Render()
end

function UI.SetSearch(text)
    UI.searchText = text or ""
    UI.offset = 0
    UI.tab = "search"
    UI.Create():Show()
    if UI.frame.box then UI.frame.box:SetText(UI.searchText) end
    UI.Render()
end

-- the Guides and wish list tabs have their own search text
function UI.BoxText()
    if UI.tab == "dungeons" then return UI.guideText or "" end
    if UI.tab == "wish" then return UI.wishText or "" end
    return UI.searchText or ""
end

function UI.SetBoxText(text)
    if UI.tab == "dungeons" then UI.guideText = text
    elseif UI.tab == "wish" then UI.wishText = text
    else UI.searchText = text end
end

-- shift-click on an item while typing in Sideline's box: the link goes in
function UI.InsertLink(link)
    local box = UI.frame and UI.frame.box
    if type(link) ~= "string" or not (box and UI.IsShown() and box:IsShown()) then return false end
    if not ns.IsTrue(ns.CallMethod(box, "HasFocus")) then return false end
    box:SetText(link)
    UI.SetBoxText(link)
    UI.offset = 0
    UI.Render()
    return true
end

local linkHooked = false
function UI.HookLinks()
    if linkHooked or not _G.hooksecurefunc then return end
    linkHooked = true
    if type(_G.ChatEdit_InsertLink) == "function" then
        _G.hooksecurefunc("ChatEdit_InsertLink", function(link) UI.InsertLink(link) end)
    elseif type(_G.ChatFrameUtil) == "table" and type(_G.ChatFrameUtil.InsertLink) == "function" then
        _G.hooksecurefunc(_G.ChatFrameUtil, "InsertLink", function(link) UI.InsertLink(link) end)
    end
end

function UI.Hide() if UI.frame then UI.frame:Hide() end end
function UI.IsShown() return UI.frame ~= nil and UI.frame:IsShown() and true or false end
function UI.Toggle() if UI.IsShown() then UI.Hide() else UI.Show() end end

-- a new look (skin loaded later, or switched): repaint
function UI.Restyle()
    ns.Theme.Apply()
    if UI.IsShown() then UI.Render() end
end
