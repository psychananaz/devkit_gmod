-- Performance HUD for DevKit. (client-side)
local DK = DEVKIT
local cvPerf = CreateClientConVar("devkit_perf", "0", true, false, "Show the DevKit performance HUD", 0, 1)
local cvPerfGraph = CreateClientConVar("devkit_perf_graph", "1", true, false,
    "Show the frame time graph on the DevKit performance HUD", 0, 1)
local SAMPLES = 150
local frames, head = {}, 0
local server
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

local BG = Color(14, 14, 14, 215)
local BORDER = Color(64, 64, 64, 220)
local DIVIDER = Color(52, 52, 52, 200)
local ROW_ALT = Color(255, 255, 255, 8)
local TEXT_MAIN = Color(230, 230, 230)
local TEXT_DIM = Color(145, 145, 145)
local TEXT_SEC = Color(180, 180, 180)
local GRAPH_BG = Color(8, 8, 8, 200)
local GRAPH_GRID = Color(255, 255, 255, 24)
local GRAPH_GOOD = Color(85, 200, 100)
local GRAPH_WARN = Color(225, 180, 60)
local GRAPH_BAD = Color(220, 70, 70)

local function frameColor(ft)
    if ft > 0.0333 then return GRAPH_BAD end  -- below 30 fps
    if ft > 0.0167 then return GRAPH_WARN end -- below 60 fps
    return GRAPH_GOOD                         -- 60 fps or better
end

local function pingColor(ping)
    if ping > 150 then return GRAPH_BAD end
    if ping > 80 then return GRAPH_WARN end
    return TEXT_MAIN
end

local function tickColor(avgMs, tickrate)
    if tickrate <= 0 then return TEXT_MAIN end
    local budget = 1000 / tickrate
    if avgMs > budget then return GRAPH_BAD end
    if avgMs > budget * 0.75 then return GRAPH_WARN end
    return TEXT_MAIN
end

local function recordFrame()
    head = head % SAMPLES + 1
    frames[head] = RealFrameTime()
end

local function requestServerPerf()
    if RealTime() > nextReq and DK.Can(LocalPlayer(), "view") then
        nextReq = RealTime() + 1
        net.Start("devkit_PerfReq")
        net.SendToServer()
    end
end

local function calcFrameStats()
    local sum, worst, n = 0, 0, 0
    for _, ft in pairs(frames) do
        sum = sum + ft
        n = n + 1
        if ft > worst then worst = ft end
    end

    local avg = n > 0 and sum / n or 0
    local fps = avg > 0 and math.Round(1 / avg) or 0
    return fps, avg, worst
end

-- Row format: { label, value, valueColor } or { section = "TITLE" }.
local function buildRows(fps, avg, worst)
    local ping = LocalPlayer():Ping()
    local rows = {
        { section = "CLIENT" },
        { "FPS / Ping",        string.format("%d / %d ms", fps, ping),                    frameColor(avg) },
        { "Frame (avg / max)", string.format("%.1f / %.1f ms", avg * 1000, worst * 1000), TEXT_MAIN },
        { "Lua Mem",           string.format("%.1f MB", collectgarbage("count") / 1024),  TEXT_MAIN },
        { "Ents",              tostring(ents.GetCount()),                                 TEXT_MAIN },
    }

    if server and RealTime() - server.at < 3 then
        rows[#rows + 1] = { section = "SERVER" }
        rows[#rows + 1] = { "Tickrate", string.format("%.0f Hz", server.tickrate), TEXT_MAIN }
        rows[#rows + 1] = { "Tick (avg / max)", string.format("%.1f / %.1f ms", server.tickAvg, server.tickMax),
            tickColor(server.tickAvg, server.tickrate) }
        rows[#rows + 1] = { "Lua Mem", string.format("%.1f MB", server.luaMem), TEXT_MAIN }
        rows[#rows + 1] = { "Ents / Edicts", string.format("%d / %d", server.ents, server.edicts), TEXT_MAIN }
    end

    return rows
end

local function drawRows(rows, x, y, w, pad, lh, secH)
    local cy = y + pad
    local rowIdx = 0

    for _, r in ipairs(rows) do
        if r.section then
            if cy > y + pad then cy = cy + 4 end
            draw.SimpleText(r.section, "DevKit_HUD", x + pad, cy, TEXT_SEC, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            surface.SetDrawColor(DIVIDER)
            surface.DrawRect(x + pad, cy + secH - 2, w - pad * 2, 1)
            cy = cy + secH + 2
            rowIdx = 0
        else
            rowIdx = rowIdx + 1
            if rowIdx % 2 == 0 then
                surface.SetDrawColor(ROW_ALT)
                surface.DrawRect(x + pad - 2, cy, w - pad * 2 + 4, lh)
            end
            draw.SimpleText(r[1], "DevKit_HUD", x + pad + 2, cy + 2, TEXT_DIM, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            draw.SimpleText(r[2], "DevKit_HUD", x + w - pad - 2, cy + 2, r[3], TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
            cy = cy + lh
        end
    end

    return cy
end

-- Frame time bar graph: 33.3 ms (30 fps) top, 16.7 ms (60 fps) mid.
local function drawGraph(gx, gy, gw, gh)
    surface.SetDrawColor(GRAPH_BG)
    surface.DrawRect(gx, gy, gw, gh)

    local innerW = gw - 2
    local innerH = gh - 2
    local bottom = gy + gh - 1
    local barW = innerW / SAMPLES

    for i = 1, SAMPLES do
        local idx = (head + i - 1) % SAMPLES + 1
        local ft = frames[idx]
        if ft then
            local ratio = math.min(ft / 0.0333, 1)
            local bh = math.max(1, math.floor(ratio * innerH))
            local bx = math.floor(gx + 1 + (i - 1) * barW)
            local nx = math.floor(gx + 1 + i * barW)
            local bw = math.max(1, nx - bx)
            local col = frameColor(ft)

            surface.SetDrawColor(col.r, col.g, col.b, 170)
            surface.DrawRect(bx, bottom - bh, bw, bh)
            surface.SetDrawColor(col)
            surface.DrawRect(bx, bottom - bh, bw, 1)
        end
    end

    local midY = gy + math.floor(gh * 0.5)
    surface.SetDrawColor(GRAPH_GRID)
    surface.DrawLine(gx + 1, midY, gx + gw - 1, midY)

    surface.SetDrawColor(BORDER)
    surface.DrawOutlinedRect(gx, gy, gw, gh)
end

hook.Add("HUDPaint", "devkit_Perf", function()
    if not cvPerf:GetBool() then return end

    recordFrame()
    requestServerPerf()

    local fps, avg, worst = calcFrameStats()
    local rows = buildRows(fps, avg, worst)
    local showGraph = cvPerfGraph:GetBool()

    local w, pad, lh, secH, gh = 280, 8, 20, 16, 40
    local textH = 0
    for i, r in ipairs(rows) do
        if r.section then
            textH = textH + (i > 1 and 4 or 0) + secH + 2
        else
            textH = textH + lh
        end
    end

    local h = pad * 2 + textH + (showGraph and (6 + gh) or 0)
    local x, y = 10, 10

    surface.SetDrawColor(BG)
    surface.DrawRect(x, y, w, h)
    surface.SetDrawColor(BORDER)
    surface.DrawOutlinedRect(x, y, w, h)

    local cy = drawRows(rows, x, y, w, pad, lh, secH)
    if showGraph then
        drawGraph(x + pad, cy + 5, w - pad * 2, gh)
    end

    DK.PerfHUDHeight = h + 10
end)

cvars.AddChangeCallback("devkit_perf",
    function(_, _, new) if new == "0" then frames, head, DK.PerfHUDHeight = {}, 0, 0 end end, "devkit_perf")
