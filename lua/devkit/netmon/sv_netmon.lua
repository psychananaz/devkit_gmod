-- Server side of the Net tab.

local DK = DEVKIT
local M = DK.NetMon

local FETCH, START, STOP, RESET = 0, 1, 2, 3

local function sendStats(ply)
    local rows, elapsed = M.Snapshot()
    net.Start("devkit_NetStats")
    net.WriteBool(M.Active)
    net.WriteFloat(elapsed)
    DK.WriteTable(rows)
    net.Send(ply)
end

DK.Receive("devkit_NetReq", "view", 0.25, function(len, ply)
    local action = net.ReadUInt(2)
    if action ~= FETCH then
        if not DK.Can(ply, "edit") then return end
        if action == START then
            M.Start()
            DK.Log(ply, "started the server net monitor")
        elseif action == STOP then
            M.Stop()
            DK.Log(ply, "stopped the server net monitor")
        elseif action == RESET then
            M.Reset()
        end
    end
    sendStats(ply)
end)

DK.ServerCommand("devkit_netmon_sv", "edit", "Server net monitor: devkit_netmon_sv start|stop|reset|print|log",
    function(ply, args)
        local a = args[1] or "print"
        if a == "start" then
            M.Start()
            DK.Reply(ply, "Server net monitor started.")
        elseif a == "stop" then
            M.Stop()
            M.Log = false
            DK.Reply(ply, "Server net monitor stopped.")
        elseif a == "reset" then
            M.Reset()
            DK.Reply(ply, "Server net stats reset.")
        elseif a == "log" then
            M.Log = not M.Log
            DK.Reply(ply, "Server console net log " .. (M.Log and "on" or "off") .. " (needs the monitor running).")
        else
            local rows, elapsed = M.Snapshot()
            local lines = { string.format("%-4s %-40s %8s %10s %8s  %s", "dir", "name", "count", "bytes", "max",
                "last sender") }
            for _, r in ipairs(rows) do
                lines[#lines + 1] = string.format("%-4s %-40s %8d %10d %8d  %s", r[1], r[2], r[3], r[4], r[5], r[7])
            end
            lines[#lines + 1] = string.format("Monitor %s, %.0f s of data", M.Active and "running" or "stopped", elapsed)
            DK.Reply(ply, table.concat(lines, "\n"))
        end
    end)
