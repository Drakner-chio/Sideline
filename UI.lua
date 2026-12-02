local _, ns = ...

-- Own small window (no Blizzard StaticPopups, no global frame names).
local UI = {}
ns.UI = UI

local ROWS = 5
local WIDTH, HEIGHT = 340, 230

local function button(parent, text, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(120, 22)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

function UI.Create()
    if UI.frame then return UI.frame end
    local L = ns.L
    local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER", UIParent, "CENTER", 300, 100)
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
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        f:SetBackdropColor(0.06, 0.07, 0.09, 0.92)
        f:SetBackdropBorderColor(0.31, 0.76, 0.97, 0.8)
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

    local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", 10, -28)
    status:SetWidth(WIDTH - 20)
    status:SetJustifyH("LEFT")
    f.status = status

    f.rows = {}
    for i = 1, ROWS do
        local name = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        name:SetPoint("TOPLEFT", 12, -50 - (i - 1) * 28)
        name:SetWidth(WIDTH - 24)
        name:SetJustifyH("LEFT")
        local info = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        info:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 8, -1)
        info:SetWidth(WIDTH - 32)
        info:SetJustifyH("LEFT")
        f.rows[i] = { name = name, info = info }
    end

    local summary = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    summary:SetPoint("BOTTOMLEFT", 10, 36)
    summary:SetWidth(WIDTH - 20)
    summary:SetJustifyH("LEFT")
    f.summary = summary

    f.start = button(f, L.START, function() ns.StartPlan() end)
    f.start:SetPoint("BOTTOMLEFT", 10, 8)
    f.refresh = button(f, L.REFRESH, function() ns.Refresh(true) end)
    f.refresh:SetPoint("BOTTOMRIGHT", -10, 8)

    f:Hide()
    UI.frame = f
    return f
end

local function distText(c)
    local L = ns.L
    if c.dist then return string.format(L.DIST_YD, math.floor(c.dist + 0.5)) end
    return L.DIST_UNKNOWN
end

-- state = { message, picks, total, missing }
function UI.Render(state)
    local f = UI.Create()
    local L = ns.L
    f.status:SetText(state.message or "")
    local picks = state.picks or {}
    for i, row in ipairs(f.rows) do
        local c = picks[i]
        if c then
            row.name:SetText(string.format(L.ROW, c.level or 0, c.name))
            row.info:SetText(string.format(L.ROW_INFO, ns.FormatNumber(c.xp), distText(c),
                ns.FormatNumber(c.perMinute or 0)))
            row.name:Show(); row.info:Show()
        else
            row.name:SetText(""); row.info:SetText("")
        end
    end
    if #picks > 0 then
        if state.missing then
            f.summary:SetText(string.format(L.COVERS, #picks, ns.FormatNumber(state.total), ns.FormatNumber(state.missing)))
        else
            f.summary:SetText(string.format(L.COVERS_FREE, #picks, ns.FormatNumber(state.total)))
        end
        f.start:Enable()
    else
        f.summary:SetText("")
        f.start:Disable()
    end
end

function UI.Show() UI.Create():Show() end
function UI.Hide() if UI.frame then UI.frame:Hide() end end
function UI.IsShown() return UI.frame and UI.frame:IsShown() end
function UI.Toggle() if UI.IsShown() then UI.Hide() else UI.Show() end end
