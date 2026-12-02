local _, ns = ...

-- Sideline's window: tabs, a list, buttons. Own frames only (no Blizzard
-- popups, no global frame names). What a tab shows comes from Views.lua.
local UI = {}
ns.UI = UI

UI.TABS = { "gaps", "check", "search", "bags", "chains" }
UI.tab = "gaps"
UI.offset = 0
UI.searchText = ""

local ROWS = 9
local ROW_H = 30
local WIDTH, HEIGHT = 440, 470

local ACCENT = { 0.31, 0.76, 0.97 }

local function button(parent, text, w, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 120, 22)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

local function tooltip(owner, lines)
    if not (lines and _G.GameTooltip) then return end
    local tip = _G.GameTooltip
    tip:SetOwner(owner, "ANCHOR_RIGHT")
    for i, line in ipairs(lines) do
        if i == 1 then tip:AddLine(tostring(line)) else tip:AddLine(tostring(line), 1, 1, 1, true) end
    end
    tip:Show()
end

local function hideTip() if _G.GameTooltip then _G.GameTooltip:Hide() end end

function UI.Create()
    if UI.frame then return UI.frame end
    local L = ns.L
    local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER", UIParent, "CENTER", 300, 60)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint()
        ns.db.pos = { point, rel, x, y }
    end)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        f:SetBackdropColor(0.06, 0.07, 0.09, 0.94)
        f:SetBackdropBorderColor(ACCENT[1], ACCENT[2], ACCENT[3], 0.8)
    end
    if type(ns.db.pos) == "table" then
        local p = ns.db.pos
        f:ClearAllPoints()
        f:SetPoint(p[1] or "CENTER", UIParent, p[2] or "CENTER", p[3] or 0, p[4] or 0)
    end

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 10, -8)
    title:SetText(L.TITLE)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)

    -- tabs
    f.tabs = {}
    local tw = (WIDTH - 20 - 4 * 4) / #UI.TABS
    for i, key in ipairs(UI.TABS) do
        local b = button(f, L["TAB_" .. key], tw, function() UI.Show(key) end)
        b:SetPoint("TOPLEFT", 10 + (i - 1) * (tw + 4), -28)
        b.key = key
        f.tabs[i] = b
    end

    -- plan from the group leader
    local banner = CreateFrame("Frame", nil, f, "BackdropTemplate")
    banner:SetSize(WIDTH - 20, 30)
    banner:SetPoint("TOPLEFT", 10, -54)
    banner.text = banner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    banner.text:SetPoint("LEFT", 6, 0)
    banner.text:SetWidth(WIDTH - 200)
    banner.text:SetJustifyH("LEFT")
    banner.yes = button(banner, L.PLAN_TAKE, 80, function() ns.Group.TakePlan() end)
    banner.yes:SetPoint("RIGHT", -88, 0)
    banner.no = button(banner, L.PLAN_DECLINE, 80, function() ns.Group.DeclinePlan() end)
    banner.no:SetPoint("RIGHT", -4, 0)
    banner:Hide()
    f.banner = banner

    -- search box
    local box = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    box:SetSize(WIDTH - 40, 20)
    box:SetAutoFocus(false)
    box:SetScript("OnTextChanged", function(self, user)
        if not user then return end
        UI.searchText = self:GetText() or ""
        UI.offset = 0
        UI.Render()
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:Hide()
    f.box = box

    local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetWidth(WIDTH - 20)
    status:SetJustifyH("LEFT")
    f.status = status

    -- list
    f.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Button", nil, f)
        r:SetSize(WIDTH - 24, ROW_H)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.name:SetPoint("TOPLEFT", 2, -2)
        r.name:SetWidth(WIDTH - 28)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.info = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.info:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 8, -1)
        r.info:SetWidth(WIDTH - 36)
        r.info:SetJustifyH("LEFT")
        r.info:SetWordWrap(false)
        r:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
        r:SetScript("OnEnter", function(self) tooltip(self, self.tip) end)
        r:SetScript("OnLeave", hideTip)
        f.rows[i] = r
    end
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        UI.offset = math.max(0, (UI.offset or 0) - delta)
        UI.Render()
    end)

    local summary = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    summary:SetPoint("BOTTOMLEFT", 10, 36)
    summary:SetWidth(WIDTH - 20)
    summary:SetJustifyH("LEFT")
    f.summary = summary

    f.buttons = {}
    for i = 1, 3 do
        local b = button(f, "", (WIDTH - 20 - 8) / 3)
        b:SetPoint("BOTTOMLEFT", 10 + (i - 1) * ((WIDTH - 20 - 8) / 3 + 4), 8)
        b:SetScript("OnEnter", function(self) tooltip(self, self.tip and { self:GetText() or "", self.tip }) end)
        b:SetScript("OnLeave", hideTip)
        f.buttons[i] = b
    end

    f:Hide()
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
    for _, b in ipairs(f.tabs) do
        if b.LockHighlight then
            if b.key == UI.tab then b:LockHighlight() else b:UnlockHighlight() end
        end
    end
    local model = UI.Model()
    UI.lastModel = model

    local y = -58
    local plan = ns.Group and ns.Group.PendingPlan()
    if plan then
        f.banner.text:SetText(string.format(L.PLAN_FROM, plan.from) .. " – " .. L["PLAN_" .. plan.kind])
        f.banner:Show()
        y = y - 34
    else
        f.banner:Hide()
    end
    if model.search then
        f.box:ClearAllPoints()
        f.box:SetPoint("TOPLEFT", 16, y)
        if f.box.SetText and (f.box:GetText() or "") ~= UI.searchText then f.box:SetText(UI.searchText) end
        f.box:Show()
        y = y - 26
    else
        f.box:Hide()
    end
    f.status:ClearAllPoints()
    f.status:SetPoint("TOPLEFT", 10, y)
    f.status:SetText(model.message or "")
    y = y - 30

    local rows = model.rows or {}
    local maxOffset = math.max(0, #rows - ROWS)
    UI.offset = math.min(UI.offset or 0, maxOffset)
    for i, r in ipairs(f.rows) do
        local row = rows[i + UI.offset]
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 12, y - (i - 1) * ROW_H)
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
    local more = #rows > ROWS and string.format(L.MORE_ROWS, UI.offset + 1, math.min(#rows, UI.offset + ROWS), #rows) or nil
    f.summary:SetText(model.summary and (more and (model.summary .. "   " .. more) or model.summary) or (more or ""))

    for i, b in ipairs(f.buttons) do
        local spec = model.buttons and model.buttons[i]
        if spec then
            b:SetText(spec.label)
            b:SetScript("OnClick", spec.onClick)
            b.tip = spec.tip
            if spec.enabled then b:Enable() else b:Disable() end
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
    if UI.frame and UI.frame.box and UI.frame.box.SetText then UI.frame.box:SetText(UI.searchText) end
    UI.Render()
end

function UI.Hide() if UI.frame then UI.frame:Hide() end end
function UI.IsShown() return UI.frame ~= nil and UI.frame:IsShown() and true or false end
function UI.Toggle() if UI.IsShown() then UI.Hide() else UI.Show() end end
