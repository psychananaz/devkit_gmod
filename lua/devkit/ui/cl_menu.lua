-- The DevKit window: one frame with a tab per tool. Other cl_ files add
-- their tabs with DEVKIT.AddTab. Open it with devkit_menu [tab], from the
-- context menu (hold C) or from the toolgun panels.

local DK = DEVKIT

surface.CreateFont("DevKit_Mono", { font = "Consolas", size = 16, weight = 500, extended = true })
surface.CreateFont("DevKit_Small", { font = "Roboto", size = 16, weight = 600, extended = true })
surface.CreateFont("DevKit_HUD", { font = "Consolas", size = 18, weight = 600, extended = true })
surface.CreateFont("DevKit_Title", { font = "Roboto", size = 21, weight = 700, extended = true })

DK.Tabs = DK.Tabs or {}

-- build( parent ) fills the given panel. order sorts the tabs left to right.
function DK.AddTab(id, label, icon, order, build)
    DK.Tabs[id] = { id = id, label = label, icon = icon, order = order, build = build }
end

-- Shared small UI helpers ------------------------------------------------

-- A row of controls docked to the top of parent.
function DK.Toolbar(parent)
    local bar = vgui.Create("DPanel", parent)
    bar:Dock(TOP)
    bar:SetTall(26)
    bar:DockMargin(0, 0, 0, 4)
    bar:SetPaintBackground(false)
    return bar
end

function DK.Button(parent, text, icon, onClick, width)
    local b = vgui.Create("DButton", parent)
    b:SetText(text)
    if icon then b:SetIcon(icon) end
    b:Dock(LEFT)
    b:DockMargin(0, 0, 4, 0)
    b:SetWide(width or (34 + #text * 7))
    b.DoClick = onClick
    return b
end

-- DListView with a right-click menu that copies cells.
function DK.List(parent, columns)
    local lv = vgui.Create("DListView", parent)
    lv:Dock(FILL)
    lv:SetMultiSelect(false)
    for _, c in ipairs(columns) do
        local col = lv:AddColumn(c[1])
        if c[2] then col:SetFixedWidth(c[2]) end
    end
    lv.OnRowRightClick = function(_, _, line)
        local m = DK.Skin(DermaMenu())
        for i, c in ipairs(columns) do
            local text = tostring(line:GetColumnText(i))
            m:AddOption("Copy " .. c[1]:lower(), function() SetClipboardText(text) end):SetIcon("icon16/page_copy.png")
        end
        if lv.ExtraMenu then lv.ExtraMenu(m, line) end
        m:Open()
    end
    return lv
end

-- Text filter box; onChange( lowercase text ).
function DK.FilterBox(parent, placeholder, onChange)
    local e = vgui.Create("DTextEntry", parent)
    e:Dock(FILL)
    e:SetPlaceholderText(placeholder or "Filter…")
    e:SetUpdateOnType(true)
    e.OnValueChange = function(_, v) onChange(v:lower()) end
    return e
end

function DK.Matches(filter, ...)
    if filter == "" then return true end
    for i = 1, select("#", ...) do
        if tostring(select(i, ...)):lower():find(filter, 1, true) then return true end
    end
    return false
end

-- Frame -------------------------------------------------------------------

local function build()
    local f = vgui.Create("DFrame")
    f:SetSkin("DevKit")
    f:SetTitle("DevKit " .. DK.Version)
    f:SetSize(math.min(ScrW() * 0.7, 1200), math.min(ScrH() * 0.75, 800))
    f:SetMinWidth(600)
    f:SetMinHeight(400)
    f:SetSizable(true)
    f:Center()
    f:SetDeleteOnClose(false)
    f:SetIcon("icon16/wrench.png")

    local sheet = vgui.Create("DPropertySheet", f)
    sheet:Dock(FILL)
    f.Sheet = sheet
    f.Sheets = {}

    local list = {}
    for _, t in pairs(DK.Tabs) do list[#list + 1] = t end
    table.sort(list, function(a, b) return a.order < b.order end)

    for _, t in ipairs(list) do
        local panel = vgui.Create("DPanel", sheet)
        panel:DockPadding(4, 4, 4, 4)
        panel:SetPaintBackground(false)
        local ok, err = pcall(t.build, panel)
        if not ok then
            local l = vgui.Create("DLabel", panel)
            l:Dock(TOP)
            l:SetText("This tab failed to build: " .. tostring(err))
            l:SetTextColor(DK.ColorError)
        end
        f.Sheets[t.id] = sheet:AddSheet(t.label, panel, t.icon)
        f.Sheets[t.id].Built = panel
    end

    return f
end

function DK.OpenMenu(tab)
    if not IsValid(DK.Frame) then DK.Frame = build() end
    local f = DK.Frame
    f:SetVisible(true)
    f:MakePopup()
    if tab and f.Sheets[tab] then
        f.Sheet:SetActiveTab(f.Sheets[tab].Tab)
    end
    return f
end

-- Rebuilds the window (after a reload of DevKit itself).
function DK.ResetMenu()
    if IsValid(DK.Frame) then DK.Frame:Remove() end
    DK.Frame = nil
end

DK.ResetMenu()

concommand.Add("devkit_menu", function(_, _, args) DK.OpenMenu(args[1]) end, function(cmd)
    local out = {}
    for id in SortedPairs(DK.Tabs) do out[#out + 1] = cmd .. " " .. id end
    return out
end, "Open the DevKit window: devkit_menu [tab]")

-- Context menu (C) icon
list.Set("DesktopWindows", "DevKit", {
    title = "DevKit",
    icon = "icon64/tool.png",
    init = function(icon, window)
        window:Remove()
        DK.OpenMenu()
    end,
})
