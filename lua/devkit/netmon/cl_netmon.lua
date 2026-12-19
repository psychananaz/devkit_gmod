-- Net tab: counts of net messages sent and received on your client and
-- the server while the monitor runs.
-- Console: devkit_netmon_cl start|stop|reset|print|log
-- (devkit_netmon_sv lives on the server).

local DK = DEVKIT
local M = DK.NetMon

DK.ServerNet = DK.ServerNet or { active = false, elapsed = 0, rows = {} }

local FETCH, START, STOP, RESET = 0, 1, 2, 3

local function serverReq(action)
    if not DK.Can(LocalPlayer(), "view") then return end
    net.Start("devkit_NetReq")
    net.WriteUInt(action, 2)
    net.SendToServer()
end

net.Receive("devkit_NetStats", function()
    DK.ServerNet.active = net.ReadBool()
    DK.ServerNet.elapsed = net.ReadFloat()
    DK.ServerNet.rows = DK.ReadTable()
    if DK.RefreshNet then DK.RefreshNet() end
end)

concommand.Add("devkit_netmon_cl", function(_, _, args)
    local a = args[1] or "print"
    if a == "start" then
        M.Start()
        print("Client net monitor started.")
    elseif a == "stop" then
        M.Stop()
        M.Log = false
        print("Client net monitor stopped.")
    elseif a == "reset" then
        M.Reset()
        print("Client net stats reset.")
    elseif a == "log" then
        M.Log = not M.Log
        print("Client console net log " .. (M.Log and "on" or "off") .. " (needs the monitor running).")
    else
        local rows, elapsed = M.Snapshot()
        print(string.format("%-4s %-40s %8s %10s %8s", "dir", "name", "count", "bytes", "max"))
        for _, r in ipairs(rows) do print(string.format("%-4s %-40s %8d %10d %8d", r[1], r[2], r[3], r[4], r[5])) end
        print(string.format("Monitor %s, %.0f s of data", M.Active and "running" or "stopped", elapsed))
    end
end, nil, "Client net monitor: devkit_netmon_cl start|stop|reset|print|log")

DK.AddTab("net", "Net", "icon16/transmit.png", 40, function(p)
    local filter = ""

    local bar = DK.Toolbar(p)
    DK.Button(bar, "Start", "icon16/control_play_blue.png", function()
        M.Start()
        serverReq(START)
        DK.RefreshNet()
    end, 66)
    DK.Button(bar, "Stop", "icon16/control_stop_blue.png", function()
        M.Stop()
        serverReq(STOP)
        DK.RefreshNet()
    end, 62)
    DK.Button(bar, "Reset", "icon16/arrow_undo.png", function()
        M.Reset()
        serverReq(RESET)
        DK.RefreshNet()
    end, 66)

    local logBox = vgui.Create("DCheckBoxLabel", bar)
    logBox:Dock(LEFT)
    logBox:SetText("Log each client message to console")
    logBox:SetDark(true)
    logBox:SizeToContents()
    logBox:DockMargin(6, 5, 8, 0)
    logBox:SetValue(M.Log)
    logBox.OnChange = function(_, v) M.Log = v end

    local status = vgui.Create("DLabel", bar)
    status:Dock(RIGHT)
    status:SetWide(300)
    status:SetContentAlignment(6)
    status:SetDark(true)

    DK.FilterBox(bar, "Filter messages…", function(v)
        filter = v
        DK.RefreshNet()
    end)

    local lv = DK.List(p,
        { { "Realm", 54 }, { "Dir", 40 }, { "Message" }, { "Count", 70 }, { "Bytes", 80 }, { "Largest", 70 }, { "Bytes/s", 70 }, { "Last (s ago)", 80 }, { "Last sender", 140 } })

    function DK.RefreshNet()
        if not IsValid(lv) then return end
        lv:Clear()
        local function add(realm, rows, elapsed)
            for _, r in ipairs(rows) do
                if DK.Matches(filter, r[2], r[7]) then
                    local rate = elapsed > 0 and math.Round(r[4] / elapsed) or 0
                    local line = lv:AddLine(realm, r[1], r[2], r[3], r[4], r[5], rate, r[6], r[7])
                    line:SetSortValue(4, r[3])
                    line:SetSortValue(5, r[4])
                    line:SetSortValue(6, r[5])
                    line:SetSortValue(7, rate)
                    line:SetSortValue(8, r[6])
                end
            end
        end
        local rows, elapsed = M.Snapshot()
        add("client", rows, elapsed)
        add("server", DK.ServerNet.rows or {}, DK.ServerNet.elapsed or 0)
        status:SetText(string.format("Client %s · Server %s", M.Active and "monitoring" or "stopped",
            DK.ServerNet.active and "monitoring" or "stopped"))
    end

    local nextPoll = 0
    p.Think = function()
        if not p:IsVisible() or RealTime() < nextPoll then return end
        nextPoll = RealTime() + 1
        if M.Active or DK.ServerNet.active then
            serverReq(FETCH)
            DK.RefreshNet()
        end
    end

    serverReq(FETCH)
    DK.RefreshNet()
end)
