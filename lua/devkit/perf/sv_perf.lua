-- Server performance numbers for the perf HUD and devkit_perf_sv.

local DK = DEVKIT

-- Measures the real time between ticks over the last second.
local last, samples, sum, worst = SysTime(), 0, 0, 0
local stats = { avg = 0, max = 0 }

hook.Add("Tick", "devkit_Perf", function()
    local now = SysTime()
    local d = now - last
    last = now
    samples, sum = samples + 1, sum + d
    if d > worst then worst = d end
    if sum >= 1 then
        stats.avg, stats.max = sum / samples, worst
        samples, sum, worst = 0, 0, 0
    end
end)

function DK.ServerPerf()
    return {
        tickrate = 1 / engine.TickInterval(),
        tickAvg = stats.avg * 1000,
        tickMax = stats.max * 1000,
        luaMem = collectgarbage("count") / 1024,
        ents = ents.GetCount(),
        edicts = ents.GetEdictCount(),
        players = player.GetCount(),
        uptime = SysTime(),
        curtime = CurTime(),
        map = game.GetMap(),
    }
end

DK.Receive("devkit_PerfReq", "view", 0.5, function(len, ply)
    local p = DK.ServerPerf()
    net.Start("devkit_PerfData")
    net.WriteFloat(p.tickrate)
    net.WriteFloat(p.tickAvg)
    net.WriteFloat(p.tickMax)
    net.WriteFloat(p.luaMem)
    net.WriteUInt(p.ents, 16)
    net.WriteUInt(p.edicts, 16)
    net.Send(ply)
end)

DK.ServerCommand("devkit_perf_sv", "view", "Print server performance numbers", function(ply)
    local p = DK.ServerPerf()
    DK.Reply(ply, string.format(
        "Map %s | tickrate %.0f | tick interval avg %.2f ms, worst %.2f ms | Lua memory %.1f MB | %d entities, %d edicts | %d players | up %.0f min",
        p.map, p.tickrate, p.tickAvg, p.tickMax, p.luaMem, p.ents, p.edicts, p.players, p.uptime / 60))
end)
