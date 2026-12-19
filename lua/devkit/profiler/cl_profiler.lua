-- Profiler tab: time every hook and net receiver on your client or the
-- server for a few seconds and list the most expensive.
-- Console: devkit_profile_cl [seconds] (devkit_profile_sv lives on the server).

local DK = DEVKIT
local P = DK.Profiler

DK.ProfileRows = DK.ProfileRows or {}

local function show(realm, rows, elapsed)
    DK.ProfileRows = { realm = realm, rows = rows, elapsed = elapsed }
    if DK.RefreshProfiler then DK.RefreshProfiler() end
end

net.Receive("devkit_ProfResult", function()
    local elapsed = net.ReadFloat()
    show("server", DK.ReadTable(), elapsed)
end)

local function printRows(rows, elapsed)
    print(string.format("Profiled %.1f s. Slowest by total time:", elapsed or 0))
    print(string.format("%-14s %-36s %-30s %8s %10s %9s %9s  %s", "kind", "event", "id", "calls", "total ms", "avg ms",
        "max ms", "source"))
    for i = 1, math.min(#rows, 40) do
        local r = rows[i]
        print(string.format("%-14s %-36s %-30s %8d %10.3f %9.4f %9.3f  %s", r[1], r[2], r[3], r[4], r[5], r[6], r[7],
            r[8]))
    end
end

function DK.ProfileClient(seconds)
    if P.IsRunning() then return false end
    return P.Start(seconds, function(rows)
        printRows(rows, P.LastElapsed)
        show("client", rows, P.LastElapsed)
    end)
end

concommand.Add("devkit_profile_cl", function(_, _, args)
    local seconds = math.Clamp(tonumber(args[1]) or 5, 1, 60)
    if DK.ProfileClient(seconds) then print("Profiling your client for " .. seconds .. " s...") else print(
        "Already running.") end
end, nil, "Profile client hooks and net receivers: devkit_profile_cl [seconds]")

DK.AddTab("profiler", "Profiler", "icon16/chart_bar.png", 50, function(p)
    local seconds = 5

    local bar = DK.Toolbar(p)

    local secs = vgui.Create("DNumSlider", bar)
    secs:Dock(LEFT)
    secs:SetWide(220)
    secs:SetText("Seconds")
    secs:SetMinMax(1, 30)
    secs:SetDecimals(0)
    secs:SetValue(seconds)
    secs:SetDark(true)
    secs.OnValueChanged = function(_, v) seconds = math.Round(v) end

    local status

    DK.Button(bar, "Profile client", "icon16/monitor.png", function()
        if DK.ProfileClient(seconds) then status:SetText("Profiling client for " .. seconds .. " s…") end
    end, 110)
    DK.Button(bar, "Profile server", "icon16/server.png", function()
        if not DK.Can(LocalPlayer(), "edit") then
            status:SetText("No permission to profile the server")
            return
        end
        net.Start("devkit_ProfReq")
        net.WriteUInt(seconds, 6)
        net.SendToServer()
        status:SetText("Profiling server for " .. seconds .. " s…")
    end, 112)

    status = vgui.Create("DLabel", bar)
    status:Dock(FILL)
    status:SetDark(true)
    status:DockMargin(8, 0, 0, 0)
    status:SetText("Wraps every hook and net receiver with a timer, then restores them.")

    local lv = DK.List(p,
        { { "Kind", 50 }, { "Event" }, { "Identifier" }, { "Calls", 64 }, { "Total ms", 76 }, { "Avg ms", 70 }, { "Max ms", 70 }, { "Defined in" } })

    function DK.RefreshProfiler()
        if not IsValid(lv) then return end
        lv:Clear()
        local d = DK.ProfileRows
        if not d.rows then return end
        for _, r in ipairs(d.rows) do
            local line = lv:AddLine(r[1], r[2], r[3], r[4], string.format("%.3f", r[5]), string.format("%.4f", r[6]),
                string.format("%.3f", r[7]), r[8])
            line:SetSortValue(5, r[5])
            line:SetSortValue(6, r[6])
            line:SetSortValue(7, r[7])
        end
        status:SetText(string.format("%s result: %.1f s, %d functions called", d.realm, d.elapsed or 0, #d.rows))
    end

    DK.RefreshProfiler()
end)
