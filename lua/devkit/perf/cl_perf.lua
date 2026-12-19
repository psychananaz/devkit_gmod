-- Performance HUD: FPS, frame time graph, Lua memory, entity counts and,
-- with view permission, the server's tick timing and memory.
-- Toggle: devkit_perf 1/0
local DK = DEVKIT
local cvPerf = CreateClientConVar("devkit_perf", "0", true, false, "Show the DevKit performance HUD", 0, 1)
local SAMPLES = 100
local frames, head = {}, 0
local server = nil
local nextReq = 0
net.Receive("devkit_PerfData", function()
    server = {
        tickrate = net.ReadFloat(),
        tickAvg = net.ReadFloat(),
        tickMax = net.ReadFloat(),
        luaMem = net.ReadFloat(),
        ents = net.ReadUInt(16),
        edicts = net.ReadUInt(16),
        at = RealTime(),
    }
end)

local BG = Color(12, 12, 12, 230)
local GRAPH = Color(120, 220, 120)
local GRAPH_BAD = Color(255, 110, 90)
hook.Add("HUDPaint", "devkit_Perf", function()
    if not cvPerf:GetBool() then return end
    head = head % SAMPLES + 1
    frames[head] = RealFrameTime()
    if RealTime() > nextReq and DK.Can(LocalPlayer(), "view") then
        nextReq = RealTime() + 1
        net.Start("devkit_PerfReq")
        net.SendToServer()
    end

    local sum, worst, n = 0, 0, 0
    for _, ft in pairs(frames) do
        sum = sum + ft
        n = n + 1
        if ft > worst then worst = ft end
    end

    local avg = n > 0 and sum / n or 0

    local lines = { string.format("FPS %d   frame %.1f ms (worst %.1f)", avg > 0 and math.Round(1 / avg) or 0, avg * 1000,
        worst * 1000), string.format("Client Lua %.1f MB   entities %d", collectgarbage("count") / 1024, ents.GetCount()),
        string.format("Ping %d ms", LocalPlayer():Ping()), }

    if server and RealTime() - server.at < 3 then
        lines[#lines + 1] = string.format("Server tick %.0f/s  interval %.1f ms (worst %.1f)", server.tickrate,
            server.tickAvg, server.tickMax)

        lines[#lines + 1] = string.format("Server Lua %.1f MB\nents %d\nedicts %d", server.luaMem, server.ents,
            server.edicts)
    end

    local w, lh = 330, 17
    local gh = 50
    local h = #lines * lh + gh + 16
    local x, y = ScrW() - w - 10, 10
    draw.RoundedBox(4, x, y, w, h, BG)
    for i, l in ipairs(lines) do
        draw.SimpleText(l, "DevKit_HUD", x + 8, y + 6 + (i - 1) * lh, color_white)
    end

    -- Frame time graph: 33 ms (30 fps) is the top line.
    local gx, gy = x + 8, y + h - gh - 6
    local gw = w - 16
    surface.SetDrawColor(255, 255, 255, 30)
    surface.DrawOutlinedRect(gx, gy, gw, gh)
    local bw = gw / SAMPLES
    for i = 1, SAMPLES do
        local idx = (head + i - 1) % SAMPLES + 1
        local ft = frames[idx]
        if ft then
            local bh = math.min(ft / 0.0333, 1) * gh
            surface.SetDrawColor(ft > 0.0333 and GRAPH_BAD or GRAPH)
            surface.DrawRect(gx + (i - 1) * bw, gy + gh - bh, math.max(bw, 1), bh)
        end
    end

    DK.PerfHUDHeight = h + 10
end)

cvars.AddChangeCallback("devkit_perf",
    function(_, _, new) if new == "0" then frames, head, DK.PerfHUDHeight = {}, 0, 0 end end, "devkit_perf")
