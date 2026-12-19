-- Inspector tab: everything about one entity from both realms, with edits.
-- Open it with devkit_inspect [entindex], the inspector toolgun, or the
-- "Inspect (DevKit)" context menu entry.

local DK = DEVKIT

DK.InspectTarget = DK.InspectTarget or NULL
DK.InspectServer = DK.InspectServer or {}

local EDIT_ACTIONS = {
    { "pos",       "Position (x y z)" },
    { "ang",       "Angles (p y r)" },
    { "color",     "Color (r g b a)" },
    { "material",  "Material path" },
    { "model",     "Model path" },
    { "skin",      "Skin number" },
    { "bodygroup", "Bodygroup (id value)" },
    { "health",    "Health" },
    { "mass",      "Mass" },
    { "keyvalue",  "Key value (key value)" },
    { "fire",      "Fire input (input param)" },
}

-- Keyed by section as well as key because names repeat: the Physics "Material" is a surface property, not a material path.
local ROW_ACTION = {
    ["Transform/Pos"] = "pos",
    ["Transform/Angles"] = "ang",
    ["General/Color"] = "color",
    ["General/Material"] = "material",
    ["General/Model"] = "model",
    ["General/Skin"] = "skin",
    ["General/Health"] = "health",
    ["Physics/Mass"] = "mass",
}

local function numbersOnly(s)
    local nums = {}
    for n in s:gmatch("-?[%d%.]+") do
        nums[#nums + 1] = n
    end
    return table.concat(nums, " ")
end

-- Returns the edit action and the value to prefill for an inspector row, or nil.
local function rowEdit(section, key, v)
    if section == "KeyValues" then
        return "keyvalue", key .. " " .. v
    end
    if section == "Model" then
        local id = key:match("^Bodygroup (%d+)")
        if id then
            return "bodygroup", id .. " " .. (v:match("^%d+") or "0")
        end
        return
    end
    local act = ROW_ACTION[section .. "/" .. key]
    if not act then
        return
    end
    if act == "pos" or act == "ang" or act == "color" then
        v = numbersOnly(v)
    elseif act == "health" then
        v = v:match("^%-?%d+") or v
    end
    return act, v
end

function DK.RequestInspect(ent)
    if not DK.Can(LocalPlayer(), "view") then
        return
    end
    net.Start("devkit_Inspect")
    net.WriteEntity(ent)
    net.SendToServer()
end

function DK.SendEdit(ent, action, value)
    if not IsValid(ent) then
        return
    end
    net.Start("devkit_EntEdit")
    net.WriteEntity(ent)
    net.WriteString(action)
    net.WriteString(value or "")
    net.SendToServer()
end

function DK.OpenInspector(ent)
    DK.InspectTarget = ent or NULL
    DK.InspectServer = {}
    DK.OpenMenu("inspect")
    DK.RequestInspect(DK.InspectTarget)
    if DK.RefreshInspector then
        DK.RefreshInspector()
    end
end

net.Receive("devkit_InspectData", function()
    local ent = net.ReadEntity()
    local data = DK.ReadTable()
    if ent ~= DK.InspectTarget then
        return
    end
    DK.InspectServer = data
    if DK.RefreshInspector then
        DK.RefreshInspector()
    end
end)

concommand.Add("devkit_inspect", function(_, _, args)
    local ent = tonumber(args[1]) and Entity(tonumber(args[1])) or DK.EyeEnt()
    DK.OpenInspector(ent)
end, nil, "Open the inspector on an entity: devkit_inspect [entindex] (default: what you look at)")

-- Prints a summary of the entity you look at (client view) to the console.
concommand.Add("devkit_lookat", function()
    local tr = LocalPlayer():GetEyeTrace()
    local ent = tr.Entity
    print(
        "Hit position: "
        .. DK.Vec(tr.HitPos)
        .. "   normal: "
        .. DK.Vec(tr.HitNormal)
        .. "   distance: "
        .. DK.Num(tr.StartPos:Distance(tr.HitPos))
    )
    print(
        "Texture: " .. tostring(tr.HitTexture) .. "   surface: " .. tostring(util.GetSurfacePropName(tr.SurfaceProps))
    )
    if IsValid(ent) then
        print("Entity: " .. DK.EntString(ent) .. "   model: " .. tostring(ent:GetModel()))
        print("Pos: " .. DK.Vec(ent:GetPos()) .. "   Angles: " .. DK.Ang(ent:GetAngles()))
    end
end, nil, "Print what you are looking at to the console")

------------------------------------------------------------------------
-- Tab
------------------------------------------------------------------------

DK.AddTab("inspect", "Inspector", "icon16/magnifier.png", 20, function(p)
    local filter = ""

    local bar = DK.Toolbar(p)

    DK.Button(bar, "Look at", "icon16/eye.png", function()
        DK.OpenInspector(DK.EyeEnt())
    end, 80)

    local idx = vgui.Create("DNumberWang", bar)
    idx:Dock(LEFT)
    idx:SetWide(60)
    idx:SetMinMax(0, 8192)
    idx:DockMargin(0, 0, 4, 0)
    DK.Button(bar, "Go", nil, function()
        DK.OpenInspector(Entity(idx:GetValue()))
    end, 34)

    DK.Button(bar, "Refresh", "icon16/arrow_refresh.png", function()
        DK.RequestInspect(DK.InspectTarget)
        DK.RefreshInspector()
    end, 80)

    local auto = vgui.Create("DCheckBoxLabel", bar)
    auto:Dock(LEFT)
    auto:SetText("Auto")
    auto:SetDark(true)
    auto:DockMargin(4, 5, 8, 0)
    auto:SetWide(50)

    local title = vgui.Create("DLabel", bar)
    title:Dock(RIGHT)
    title:SetWide(320)
    title:SetContentAlignment(6)
    title:SetFont("DevKit_Small")
    title:SetDark(true)

    DK.FilterBox(bar, "Filter rows…", function(v)
        filter = v
        DK.RefreshInspector()
    end)

    -- Edit area
    local edit = vgui.Create("DPanel", p)
    edit:Dock(BOTTOM)
    edit:SetTall(60)
    edit:DockMargin(0, 4, 0, 0)
    edit:SetPaintBackground(false)

    local row1 = DK.Toolbar(edit)
    local row2 = DK.Toolbar(edit)

    local action = vgui.Create("DComboBox", row1)
    action:Dock(LEFT)
    action:SetWide(190)
    action:DockMargin(0, 0, 4, 0)
    for i, a in ipairs(EDIT_ACTIONS) do
        action:AddChoice(a[2], a[1], i == 1)
    end

    local value = vgui.Create("DTextEntry", row1)
    value:Dock(FILL)
    value:SetPlaceholderText("New value. Double-click a row to fill this in.")

    local function apply()
        local _, act = action:GetSelected()
        DK.SendEdit(DK.InspectTarget, act, value:GetValue())
    end
    value.OnEnter = apply

    local applyBtn = DK.Button(row1, "Apply", "icon16/accept.png", apply, 70)
    applyBtn:Dock(RIGHT)
    applyBtn:DockMargin(4, 0, 0, 0)

    DK.Button(row2, "Freeze", "icon16/lock.png", function()
        DK.SendEdit(DK.InspectTarget, "freeze", "1")
    end, 70)
    DK.Button(row2, "Unfreeze", "icon16/lock_open.png", function()
        DK.SendEdit(DK.InspectTarget, "freeze", "0")
    end, 84)
    DK.Button(row2, "No collide", "icon16/shape_ungroup.png", function()
        DK.SendEdit(DK.InspectTarget, "collide", "0")
    end, 90)
    DK.Button(row2, "Collide", "icon16/shape_group.png", function()
        DK.SendEdit(DK.InspectTarget, "collide", "1")
    end, 72)
    DK.Button(row2, "Gravity off", "icon16/arrow_up.png", function()
        DK.SendEdit(DK.InspectTarget, "gravity", "0")
    end, 92)
    DK.Button(row2, "Gravity on", "icon16/arrow_down.png", function()
        DK.SendEdit(DK.InspectTarget, "gravity", "1")
    end, 90)
    DK.Button(row2, "Draw", "icon16/shape_square.png", function()
        DK.Draw.Entity(DK.InspectTarget, 10)
    end, 62)
    DK.Button(row2, "Copy pos/ang", "icon16/page_copy.png", function()
        local e = DK.InspectTarget
        if IsValid(e) then
            SetClipboardText(DK.Vec(e:GetPos()) .. ", " .. DK.Ang(e:GetAngles()))
        end
    end, 104)
    DK.Button(row2, "Go to", "icon16/arrow_right.png", function()
        if IsValid(DK.InspectTarget) then
            RunConsoleCommand("devkit_goto", DK.InspectTarget:EntIndex())
        end
    end, 64)
    local removeBtn = DK.Button(row2, "Remove", "icon16/delete.png", function()
        local e = DK.InspectTarget
        DK.Skin(Derma_Query("Remove " .. DK.EntString(e) .. "?", "DevKit", "Remove", function()
            DK.SendEdit(e, "remove", "")
        end, "Cancel"))
    end, 76)
    removeBtn:Dock(RIGHT)

    local lv = DK.List(p, { { "Realm", 54 }, { "Section", 100 }, { "Key", 200 }, { "Value" } })
    lv.DoDoubleClick = function(_, _, line)
        local act, v = rowEdit(line:GetColumnText(2), line:GetColumnText(3), line:GetColumnText(4))
        if not act then
            return
        end
        for i, a in ipairs(EDIT_ACTIONS) do
            if a[1] == act then
                action:ChooseOptionID(i)
            end
        end
        value:SetValue(v)
        value:RequestFocus()
    end
    lv.ExtraMenu = function(m, line)
        m:AddOption('Copy as "key = value"', function()
            SetClipboardText(line:GetColumnText(3) .. " = " .. line:GetColumnText(4))
        end):SetIcon("icon16/page_white_code.png")
    end

    function DK.RefreshInspector()
        if not IsValid(lv) then
            return
        end
        local ent = DK.InspectTarget
        title:SetText(DK.EntString(ent))
        edit:SetVisible(DK.Can(LocalPlayer(), "edit") and IsValid(ent))

        local scroll = lv.VBar and lv.VBar:GetScroll() or 0
        lv:Clear()

        local function addRows(realm, sections)
            for _, s in ipairs(sections) do
                for _, r in ipairs(s.rows or {}) do
                    if DK.Matches(filter, s.name, r[1], r[2]) then
                        lv:AddLine(realm, s.name, r[1], r[2])
                    end
                end
            end
        end

        if ent ~= NULL and (IsValid(ent) or DK.IsWorld(ent)) then
            addRows("client", DK.Inspect(ent))
        end
        addRows("server", DK.InspectServer or {})
        if lv.VBar then
            lv.VBar:SetScroll(scroll)
        end
    end

    -- Auto refresh once a second while the tab is visible.
    local nextAuto = 0
    p.Think = function()
        if not auto:GetChecked() or not p:IsVisible() or RealTime() < nextAuto then
            return
        end
        nextAuto = RealTime() + 1
        DK.RequestInspect(DK.InspectTarget)
        DK.RefreshInspector()
    end

    DK.RefreshInspector()
end)
