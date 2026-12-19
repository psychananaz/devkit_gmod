-- Hooks tab: every hook and net receiver on your client and the server,
-- where each was defined, and a way to remove them.
-- Console: devkit_hooks_cl [filter], devkit_hook_remove_cl <event> <id>
-- (devkit_hooks_sv and devkit_hook_remove_sv live on the server).

local DK = DEVKIT

DK.ServerHooks = DK.ServerHooks or { hooks = {}, receivers = {} }

net.Receive("devkit_HookList", function()
    DK.ServerHooks = DK.ReadTable()
    if DK.RefreshHooks then DK.RefreshHooks() end
end)

concommand.Add("devkit_hooks_cl", function(_, _, _, argStr)
    local filter = argStr:lower()
    local n = 0
    for _, r in ipairs(DK.HookList()) do
        local line = string.format("%-32s %-40s %s", r[1], r[2], r[4])
        if filter == "" or line:lower():find(filter, 1, true) then
            print(line)
            n = n + 1
        end
    end
    print(n .. " client hook(s)")
end, nil, "Print client hooks: devkit_hooks_cl [filter]")

concommand.Add("devkit_hook_remove_cl", function(_, _, args)
    if not args[1] or not args[2] then
        print("Usage: devkit_hook_remove_cl <event> <id>")
        return
    end
    print(DK.RemoveHook(args[1], args[2]) and "Removed." or "No such hook.")
end, nil, "Remove a client hook: devkit_hook_remove_cl <event> <id>")

DK.AddTab("hooks", "Hooks", "icon16/connect.png", 30, function(p)
    local filter, showClient, showServer, showNet = "", true, true, true

    local bar = DK.Toolbar(p)
    DK.Button(bar, "Refresh", "icon16/arrow_refresh.png", function()
        if DK.Can(LocalPlayer(), "view") then
            net.Start("devkit_HooksReq")
            net.SendToServer()
        end
        DK.RefreshHooks()
    end, 80)

    local function check(label, get, set)
        local c = vgui.Create("DCheckBoxLabel", bar)
        c:Dock(LEFT)
        c:SetText(label)
        c:SetDark(true)
        c:SetValue(get())
        c:SizeToContents()
        c:DockMargin(4, 5, 8, 0)
        c.OnChange = function(_, v)
            set(v)
            DK.RefreshHooks()
        end
    end
    check("Client", function() return showClient end, function(v) showClient = v end)
    check("Server", function() return showServer end, function(v) showServer = v end)
    check("Net receivers", function() return showNet end, function(v) showNet = v end)

    local count = vgui.Create("DLabel", bar)
    count:Dock(RIGHT)
    count:SetWide(160)
    count:SetContentAlignment(6)
    count:SetDark(true)

    DK.FilterBox(bar, "Filter by event, id or file…", function(v)
        filter = v
        DK.RefreshHooks()
    end)

    local lv = DK.List(p, { { "Realm", 54 }, { "Event" }, { "Identifier" }, { "Defined in" } })
    lv.ExtraMenu = function(m, line)
        if not line.Removable then return end
        m:AddSpacer()
        m:AddOption("Remove this hook", function()
            if line.Realm == "client" then
                DK.RemoveHook(line.Event, line.Id)
            elseif DK.Can(LocalPlayer(), "edit") then
                net.Start("devkit_HookRemove")
                net.WriteString(line.Event)
                net.WriteString(line.Id)
                net.SendToServer()
                timer.Simple(0.2, function()
                    net.Start("devkit_HooksReq")
                    net.SendToServer()
                end)
            end
            lv:RemoveLine(line:GetID())
        end):SetIcon("icon16/delete.png")
    end

    function DK.RefreshHooks()
        if not IsValid(lv) then return end
        lv:Clear()
        local n = 0
        local function add(realm, rows, isNet)
            for _, r in ipairs(rows or {}) do
                local event, id, src = isNet and "net.Receive" or r[1], isNet and r[1] or r[2],
                    isNet and r[2] or r[4]
                if DK.Matches(filter, event, id, src) then
                    local line = lv:AddLine(realm, event, id, src)
                    line.Realm, line.Event, line.Id = realm, event, id
                    line.Removable = not isNet and r[3] == true
                    n = n + 1
                end
            end
        end
        if showClient then add("client", DK.HookList()) end
        if showServer then add("server", DK.ServerHooks.hooks) end
        if showNet and showClient then add("client", DK.NetReceiverList(), true) end
        if showNet and showServer then add("server", DK.ServerHooks.receivers, true) end
        count:SetText(n .. " shown")
    end

    DK.RefreshHooks()
    if DK.Can(LocalPlayer(), "view") then
        net.Start("devkit_HooksReq")
        net.SendToServer()
    end
end)
