-- Server side of the Profiler tab.

local DK = DEVKIT
local P = DK.Profiler

local function sendResult(ply, rows, elapsed)
    if not IsValid(ply) then return end
    local top = {}
    for i = 1, math.min(#rows, 200) do top[i] = rows[i] end
    net.Start("devkit_ProfResult")
    net.WriteFloat(elapsed or 0)
    DK.WriteTable(top)
    net.Send(ply)
end

local function formatRows(rows, elapsed)
    local lines = { string.format("Profiled %.1f s. Slowest by total time:", elapsed or 0),
        string.format("%-14s %-36s %-30s %8s %10s %9s %9s  %s", "kind", "event", "id", "calls", "total ms", "avg ms",
            "max ms", "source") }
    for i = 1, math.min(#rows, 40) do
        local r = rows[i]
        lines[#lines + 1] = string.format("%-14s %-36s %-30s %8d %10.3f %9.4f %9.3f  %s", r[1], r[2], r[3], r[4], r[5],
            r[6], r[7], r[8])
    end
    return table.concat(lines, "\n")
end
DK.FormatProfile = formatRows

DK.Receive("devkit_ProfReq", "edit", 1, function(len, ply)
    local seconds = net.ReadUInt(6)
    if seconds < 1 or seconds > 60 then return end
    if P.IsRunning() then
        DK.Reply(ply, "[DevKit] The server profiler is already running.")
        return
    end
    DK.Log(ply, "started the server profiler for " .. seconds .. " s")
    P.Start(seconds, function(rows) sendResult(ply, rows, P.LastElapsed) end)
end)

DK.ServerCommand("devkit_profile_sv", "edit", "Profile server hooks and net receivers: devkit_profile_sv [seconds]",
    function(ply, args)
        local seconds = math.Clamp(tonumber(args[1]) or 5, 1, 60)
        if P.IsRunning() then
            DK.Reply(ply, "Already running.")
            return
        end
        DK.Log(ply, "started the server profiler for " .. seconds .. " s")
        DK.Reply(ply, "Profiling the server for " .. seconds .. " s...")
        P.Start(seconds, function(rows) DK.Reply(ply, formatRows(rows, P.LastElapsed)) end)
    end)
