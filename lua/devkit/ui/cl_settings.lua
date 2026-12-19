-- Overlays & settings: a tab in the DevKit window and the same controls
-- under Utilities > DevKit in the spawn menu.

local DK = DEVKIT

-- Fills a DForm (or the spawn menu's control panel, which is one).
function DK.BuildSettings(form)
    form:Help("Overlays (also toggled with their convars, see the README)")
    for _, o in ipairs(DK.Overlays) do form:CheckBox(o[2], o[1]) end
    form:NumSlider("Nearby range", "devkit_ov_radius", 64, 8192, 0)
    form:NumSlider("Grid spacing", "devkit_ov_grid_size", 1, 256, 0)
    form:Button("All overlays off", "devkit_overlays_off")

    form:Help("HUD")
    form:CheckBox("Performance HUD", "devkit_perf")
    form:CheckBox("Show server debug shapes (DEVKIT.Draw)", "devkit_draw")
    form:CheckBox("Receive server Lua errors", "devkit_errors_forward")
    form:CheckBox("On-screen error notes", "devkit_errors_toast")
    form:Button("Clear debug shapes", "devkit_draw_clear")

    form:Help("Watches (convars, or =lua expressions)")
    local list = vgui.Create("DListView", form)
    list:SetTall(110)
    list:AddColumn("Watching")
    list:SetMultiSelect(false)
    local function refresh()
        list:Clear()
        for _, w in ipairs(DK.Watches) do list:AddLine(w) end
    end
    refresh()
    form:AddItem(list)

    local entry = vgui.Create("DTextEntry", form)
    entry:SetPlaceholderText("sv_gravity   or   =me:GetVelocity():Length()")
    entry.OnEnter = function(s)
        DK.AddWatch(s:GetValue())
        s:SetValue("")
        refresh()
    end
    form:AddItem(entry)

    local remove = form:Button("Remove selected watch")
    remove.DoClick = function()
        local id = list:GetSelectedLine()
        if id then
            DK.RemoveWatch(id)
            refresh()
        end
    end

    form:Help("Server access (superadmins can change these)")
    local access = form:Help("")
    access.Think = function(s)
        s:SetText(string.format("View server info: %s · Edit: %s · Lua: %s",
            DK.LevelNames[DK.cvView:GetInt()] or "?", DK.LevelNames[DK.cvEdit:GetInt()] or "?",
            DK.cvLua:GetBool() and "superadmins" or "off"))
    end
end

DK.AddTab("settings", "Overlays & settings", "icon16/cog.png", 70, function(p)
    local scroll = vgui.Create("DScrollPanel", p)
    scroll:Dock(FILL)
    local form = vgui.Create("DForm", scroll)
    form:Dock(TOP)
    form:SetName("DevKit")
    DK.BuildSettings(form)
end)

hook.Add("PopulateToolMenu", "devkit_Settings", function()
    spawnmenu.AddToolMenuOption("Utilities", "DevKit", "devkit_settings", "Settings", "", "", function(panel)
        panel:ClearControls()
        DK.BuildSettings(panel)
    end)
end)
