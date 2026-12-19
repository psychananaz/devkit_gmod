-- Flat dark Derma skin for the DevKit window and the menus and dialogs it
-- opens. Anything not overridden here falls back to the Default skin.

local DK = DEVKIT

local function mix(a, b, t)
    return Color(
        Lerp(t, a.r, b.r),
        Lerp(t, a.g, b.g),
        Lerp(t, a.b, b.b),
        Lerp(t, a.a or 255, b.a or 255)
    )
end

local C         = {}
C.Window        = Color(22, 23, 26)
C.Title         = Color(28, 29, 33)
C.Surface       = Color(30, 32, 36)
C.Input         = Color(17, 18, 21)
C.Control       = Color(42, 45, 51)
C.Hover         = Color(52, 56, 63)
C.Down          = Color(34, 36, 41)
C.Border        = Color(48, 51, 57)
C.Accent        = DK.Color
C.Selected      = mix(C.Control, C.Accent, 0.4)
C.Text          = Color(214, 217, 223)
C.TextDim       = Color(138, 143, 151)
C.TextOff       = Color(88, 92, 99)
C.TextOn        = Color(255, 255, 255)
C.Danger        = Color(196, 58, 58)
DK.Theme        = C

local SHADOW    = Color(0, 0, 0, 22)
local ROW_HOVER = Color(255, 255, 255, 8)
local ROW_ALT   = Color(255, 255, 255, 3)

local function rect(col, x, y, w, h)
    surface.SetDrawColor(col)
    surface.DrawRect(x, y, w, h)
end

local function outline(col, x, y, w, h)
    surface.SetDrawColor(col)
    surface.DrawOutlinedRect(x, y, w, h)
end

local function framed(radius, fill, border, w, h)
    draw.RoundedBox(radius, 0, 0, w, h, border)
    draw.RoundedBox(radius, 1, 1, w - 2, h - 2, fill)
end

-- DrawPoly wants clockwise points in screen space.
local function arrow(col, cx, cy, s, dir)
    local pts
    if dir == "up" then
        pts = { { x = cx, y = cy - s / 2 }, { x = cx + s, y = cy + s / 2 }, { x = cx - s, y = cy + s / 2 } }
    elseif dir == "down" then
        pts = { { x = cx - s, y = cy - s / 2 }, { x = cx + s, y = cy - s / 2 }, { x = cx, y = cy + s / 2 } }
    elseif dir == "left" then
        pts = { { x = cx + s / 2, y = cy + s }, { x = cx - s / 2, y = cy }, { x = cx + s / 2, y = cy - s } }
    else
        pts = { { x = cx - s / 2, y = cy - s }, { x = cx + s / 2, y = cy }, { x = cx - s / 2, y = cy + s } }
    end
    draw.NoTexture()
    surface.SetDrawColor(col)
    surface.DrawPoly(pts)
end

local function stateColor(panel, normal, hover, down, disabled)
    if not panel:IsEnabled() then return disabled end
    if panel.Depressed then return down end
    if panel.Hovered then return hover end
    return normal
end

local SKIN                       = {}
SKIN.PrintName                   = "DevKit"
SKIN.Author                      = "DevKit"
SKIN.DermaVersion                = 1

SKIN.text_bright                 = C.TextOn
SKIN.text_normal                 = C.Text
SKIN.text_dark                   = C.Text

SKIN.colTextEntryText            = C.Text
SKIN.colTextEntryTextHighlight   = Color(C.Accent.r, C.Accent.g, C.Accent.b, 110)
SKIN.colTextEntryTextCursor      = C.Text
SKIN.colTextEntryTextPlaceholder = C.TextOff
SKIN.colNumSliderNotch           = C.Border

local function catLine(button)
    return {
        Text = C.Text,
        Text_Hover = C.TextOn,
        Text_Selected = C.TextOn,
        Text_Disabled = C.TextOff,
        Button = button,
        Button_Hover = C.Hover,
        Button_Selected = C.Selected,
        Button_Disabled = C.Down,
    }
end

SKIN.Colours = {
    Window = { TitleActive = C.Text, TitleInactive = C.TextDim },
    Button = { Normal = C.Text, Hover = C.TextOn, Down = C.TextOn, Disabled = C.TextOff },
    Tab = {
        Active = { Normal = C.TextOn, Hover = C.TextOn, Down = C.TextOn, Disabled = C.TextOff },
        Inactive = { Normal = C.TextDim, Hover = C.Text, Down = C.Text, Disabled = C.TextOff },
    },
    Label = { Default = C.Text, Bright = C.TextOn, Dark = C.Text, Highlight = C.Accent },
    Tree = { Lines = C.Border, Normal = C.Text, Hover = C.TextOn, Selected = C.TextOn },
    Properties = {
        Line_Normal = C.Surface,
        Line_Selected = C.Selected,
        Line_Hover = C.Hover,
        Title = C.Text,
        Column_Normal = C.Surface,
        Column_Selected = C.Selected,
        Column_Hover = C.Hover,
        Column_Disabled = C.Down,
        Border = C.Border,
        Label_Normal = C.Text,
        Label_Selected = C.TextOn,
        Label_Hover = C.TextOn,
        Label_Disabled = C.TextOff,
    },
    Category = {
        Header = C.Text,
        Header_Closed = C.TextDim,
        Line = catLine(C.Surface),
        LineAlt = catLine(C.Window),
    },
    TooltipText = C.Text,
}

function SKIN:PaintPanel(panel, w, h)
    if not panel.m_bBackground then return end
    rect(panel.m_bgColor or C.Surface, 0, 0, w, h)
end

function SKIN:PaintShadow(panel, w, h)
    for i = 1, 4 do rect(SHADOW, -i, -i + 2, w + i * 2, h + i * 2) end
end

function SKIN:PaintFrame(panel, w, h)
    if panel.m_bPaintShadow then
        local was = DisableClipping(true)
        self:PaintShadow(panel, w, h)
        DisableClipping(was)
    end

    rect(C.Window, 0, 0, w, h)
    rect(C.Title, 0, 0, w, 24)
    outline(C.Border, 0, 0, w, h)
    rect(panel:HasHierarchicalFocus() and C.Accent or C.Border, 0, 0, w, 1)
end

function SKIN:PaintButton(panel, w, h)
    if not panel.m_bBackground then return end

    local parent = panel:GetParent()
    if IsValid(parent) and parent.Header == panel then
        rect(panel.Hovered and C.Control or C.Title, 0, 0, w, h)
        rect(C.Border, w - 1, 0, 1, h)
        rect(C.Border, 0, h - 1, w, 1)
        return
    end

    local col
    if panel.Depressed then
        col = C.Down
    elseif panel:IsSelected() or panel:GetToggle() then
        col = C.Selected
    elseif not panel:IsEnabled() then
        col = C.Down
    elseif panel.Hovered then
        col = C.Hover
    else
        col = C.Control
    end
    draw.RoundedBox(3, 0, 0, w, h, col)
end

function SKIN:PaintTree(panel, w, h)
    if not panel.m_bBackground then return end
    rect(C.Input, 0, 0, w, h)
    outline(C.Border, 0, 0, w, h)
end

function SKIN:PaintCheckBox(panel, w, h)
    framed(3, C.Input, panel.Hovered and C.TextOff or C.Border, w, h)
    if panel:GetChecked() then
        draw.RoundedBox(2, 3, 3, w - 6, h - 6, panel:IsEnabled() and C.Accent or C.TextOff)
    end
end

function SKIN:PaintRadioButton(panel, w, h)
    local r = math.floor(h / 2)
    framed(r, C.Input, panel.Hovered and C.TextOff or C.Border, w, h)
    if panel:GetChecked() then
        draw.RoundedBox(r - 3, 3, 3, w - 6, h - 6, panel:IsEnabled() and C.Accent or C.TextOff)
    end
end

function SKIN:PaintExpandButton(panel, w, h)
    local cx, cy = math.floor(w / 2), math.floor(h / 2)
    rect(C.TextDim, cx - 3, cy, 7, 1)
    if not panel:GetExpanded() then rect(C.TextDim, cx, cy - 3, 1, 7) end
end

function SKIN:PaintTextEntry(panel, w, h)
    if panel.m_bBackground then
        local border = C.Border
        if not panel:IsEnabled() then
            border = C.Down
        elseif panel:HasFocus() then
            border = C.Accent
        end
        framed(3, C.Input, border, w, h)
    end

    -- Same placeholder trick as the Default skin: swap the text in, draw, swap it back.
    local placeholder = panel.GetPlaceholderText and panel:GetPlaceholderText()
    if placeholder and placeholder:Trim() ~= "" and (not panel:GetText() or panel:GetText() == "") then
        local old = panel:GetText()
        if placeholder:StartsWith("#") then placeholder = placeholder:sub(2) end
        panel:SetText(language.GetPhrase(placeholder))
        panel:DrawTextEntryText(panel:GetPlaceholderColor(), panel:GetHighlightColor(), panel:GetCursorColor())
        panel:SetText(old)
        return
    end

    panel:DrawTextEntryText(panel:GetTextColor(), panel:GetHighlightColor(), panel:GetCursorColor())
end

function SKIN:PaintMenu(panel, w, h)
    rect(C.Surface, 0, 0, w, h)
    outline(C.Border, 0, 0, w, h)
end

function SKIN:PaintMenuSpacer(panel, w, h)
    rect(C.Border, 0, 0, w, h)
end

function SKIN:PaintMenuOption(panel, w, h)
    if panel.m_bBackground and panel:IsEnabled() and (panel.Hovered or panel.Highlight) then
        rect(C.Hover, 0, 0, w, h)
    end

    local radio = panel:GetRadio()
    if panel:GetChecked() then
        draw.RoundedBox(radio and 4 or 2, 8, h / 2 - 4, 8, 8, panel:IsEnabled() and C.Accent or C.TextOff)
    elseif radio then
        outline(C.TextOff, 8, h / 2 - 4, 8, 8)
    end
end

function SKIN:PaintMenuRightArrow(panel, w, h)
    arrow(C.TextDim, w / 2, h / 2, 3, "right")
end

function SKIN:PaintPropertySheet(panel, w, h)
    local active = panel:GetActiveTab()
    local offset = active and active:GetTall() - 8 or 0
    rect(C.Surface, 0, offset, w, h - offset)
    outline(C.Border, 0, offset, w, h - offset)
end

function SKIN:PaintTab(panel, w, h)
    if panel:IsActive() then return self:PaintActiveTab(panel, w, h) end
    if panel.Hovered then rect(ROW_HOVER, 0, 0, w, h) end
end

function SKIN:PaintActiveTab(panel, w, h)
    rect(C.Surface, 0, 0, w, h)
    rect(C.Border, 0, 0, 1, h)
    rect(C.Border, w - 1, 0, 1, h)
    rect(C.Accent, 0, 0, w, 2)
end

local function crossGlyph(col, w, h)
    local cx, cy = math.floor(w / 2), math.floor(h / 2)
    surface.SetDrawColor(col)
    for o = 0, 1 do
        surface.DrawLine(cx - 4 + o, cy - 4, cx + 4 + o, cy + 4)
        surface.DrawLine(cx + 4 + o, cy - 4, cx - 4 + o, cy + 4)
    end
end

function SKIN:PaintWindowCloseButton(panel, w, h)
    if not panel.m_bBackground then return end
    if not panel:IsEnabled() then return crossGlyph(C.TextOff, w, h) end
    if panel.Hovered or panel.Depressed then
        rect(panel.Depressed and mix(C.Danger, C.Window, 0.3) or C.Danger, 0, 1, w, h - 1)
        return crossGlyph(C.TextOn, w, h)
    end
    crossGlyph(C.TextDim, w, h)
end

-- DFrame keeps these two around but disabled unless a caller enables them.
function SKIN:PaintWindowMaximizeButton(panel, w, h)
    if not panel.m_bBackground or not panel:IsEnabled() then return end
    if panel.Hovered then rect(C.Hover, 0, 1, w, h - 1) end
    outline(panel.Hovered and C.TextOn or C.TextDim, w / 2 - 4, h / 2 - 4, 9, 9)
end

function SKIN:PaintWindowMinimizeButton(panel, w, h)
    if not panel.m_bBackground or not panel:IsEnabled() then return end
    if panel.Hovered then rect(C.Hover, 0, 1, w, h - 1) end
    rect(panel.Hovered and C.TextOn or C.TextDim, w / 2 - 4, h / 2, 9, 1)
end

function SKIN:PaintVScrollBar(panel, w, h)
    rect(C.Input, 0, 0, w, h)
end

function SKIN:PaintHScrollBar(panel, w, h)
    rect(C.Input, 0, 0, w, h)
end

function SKIN:PaintScrollBarGrip(panel, w, h)
    local col = stateColor(panel, C.Control, C.Hover, C.TextOff, C.Down)
    if w <= h then
        draw.RoundedBox(3, 3, 0, w - 6, h, col)
    else
        draw.RoundedBox(3, 0, 3, w, h - 6, col)
    end
end

local function scrollArrow(panel, w, h, dir)
    if not panel.m_bBackground then return end
    arrow(stateColor(panel, C.TextDim, C.Text, C.TextOn, C.TextOff), w / 2, h / 2, 3, dir)
end

function SKIN:PaintButtonUp(panel, w, h) scrollArrow(panel, w, h, "up") end

function SKIN:PaintButtonDown(panel, w, h) scrollArrow(panel, w, h, "down") end

function SKIN:PaintButtonLeft(panel, w, h) scrollArrow(panel, w, h, "left") end

function SKIN:PaintButtonRight(panel, w, h) scrollArrow(panel, w, h, "right") end

function SKIN:PaintComboDownArrow(panel, w, h)
    local combo = panel.ComboBox
    local col = C.TextDim
    if not combo:IsEnabled() then
        col = C.TextOff
    elseif combo.Hovered or combo:IsMenuOpen() then
        col = C.Text
    end
    arrow(col, w / 2, h / 2, 3, "down")
end

function SKIN:PaintComboBox(panel, w, h)
    local fill = C.Control
    if not panel:IsEnabled() then
        fill = C.Down
    elseif panel.Hovered then
        fill = C.Hover
    end
    if panel.Depressed or panel:IsMenuOpen() then
        framed(3, fill, C.Accent, w, h)
    else
        draw.RoundedBox(3, 0, 0, w, h, fill)
    end
end

function SKIN:PaintListBox(panel, w, h)
    rect(C.Input, 0, 0, w, h)
    outline(C.Border, 0, 0, w, h)
end

function SKIN:PaintNumberUp(panel, w, h)
    arrow(stateColor(panel, C.TextDim, C.Text, C.TextOn, C.TextOff), w / 2, h / 2, 2, "up")
end

function SKIN:PaintNumberDown(panel, w, h)
    arrow(stateColor(panel, C.TextDim, C.Text, C.TextOn, C.TextOff), w / 2, h / 2, 2, "down")
end

function SKIN:PaintTreeNodeButton(panel, w, h)
    if not panel.m_bSelected then return end
    local tw = panel:GetTextSize()
    rect(C.Selected, 38, 0, tw + 6, h)
end

function SKIN:PaintSelection(panel, w, h)
    rect(C.Selected, 0, 0, w, h)
end

function SKIN:PaintSliderKnob(panel, w, h)
    local col = stateColor(panel, C.Accent, mix(C.Accent, C.TextOn, 0.25), C.TextOn, C.TextOff)
    draw.RoundedBox(math.floor((h - 4) / 2), 2, 2, w - 4, h - 4, col)
end

function SKIN:PaintNumSlider(panel, w, h)
    rect(panel:GetNotchColor(), 8, h / 2 - 1, w - 15, 2)
end

function SKIN:PaintProgress(panel, w, h)
    rect(C.Input, 0, 0, w, h)
    rect(C.Accent, 0, 0, w * panel:GetFraction(), h)
end

function SKIN:PaintCollapsibleCategory(panel, w, h)
    local hh = panel:GetHeaderHeight()
    rect(C.Control, 0, 0, w, math.min(h, hh))
    if h > hh then rect(C.Surface, 0, hh, w, h - hh) end
    outline(C.Border, 0, 0, w, h)
    if h <= hh and not panel:GetExpanded() then arrow(C.TextDim, w - 10, h / 2, 3, "down") end
end

function SKIN:PaintCategoryList(panel, w, h)
    rect(C.Input, 0, 0, w, h)
end

function SKIN:PaintListViewLine(panel, w, h)
    if panel:IsSelected() then
        rect(C.Selected, 0, 0, w, h)
    elseif panel.Hovered then
        rect(ROW_HOVER, 0, 0, w, h)
    elseif panel.m_bAlt then
        rect(ROW_ALT, 0, 0, w, h)
    end
end

function SKIN:PaintListView(panel, w, h)
    if not panel.m_bBackground then return end
    rect(C.Input, 0, 0, w, h)
    outline(C.Border, 0, 0, w, h)
end

function SKIN:PaintTooltip(panel, w, h)
    rect(C.Title, 0, 0, w, h)
    outline(C.Border, 0, 0, w, h)
end

function SKIN:PaintMenuBar(panel, w, h)
    rect(C.Title, 0, 0, w, h)
end

derma.DefineSkin("DevKit", "Flat dark skin used by DevKit", SKIN)

-- Popups like DermaMenu() and Derma_Query() have no parent to inherit the
-- skin from, so DevKit passes them through here.
function DK.Skin(panel)
    if IsValid(panel) then panel:SetSkin("DevKit") end
    return panel
end
