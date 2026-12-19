-- Performance HUD: FPS, frame time graph, Lua memory, entity counts and,
-- with view permission, the server's tick timing and memory.
-- Toggle: devkit_perf 1/0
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

local BG = Color(14, 16, 20, 220)
local BORDER = Color(255, 255, 255, 24)
local DIVIDER = Color(255, 255, 255, 18)
local TEXT_MAIN = Color(235, 238, 242)
local TEXT_DIM = Color(150, 158, 168)
local GRAPH_BG = Color(8, 10, 13, 107)
local GRAPH_GRID = Color(255, 255, 255, 16)
local GRAPH_GOOD = Color(110, 210, 140)
local GRAPH_WARN = Color(235, 190, 90)
local GRAPH_BAD = Color(235, 95, 85)

local function frameColor(ft)
    if ft > 0.0333 then return GRAPH_BAD end  -- above 30 fps
    if ft > 0.0167 then return GRAPH_WARN end -- above 60 fps
    return GRAPH_GOOD                         -- 60 fps or better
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

local function buildRows(fps, avg, worst)
    local rows = {
        { string.format("FPS %d", fps),                                    string.format("%.1f ms (max %.1f)", avg * 1000, worst * 1000) },
        { string.format("Client %.1f MB", collectgarbage("count") / 1024), string.format("%d ents  %d ms", ents.GetCount(), LocalPlayer():Ping()) },
    }

    if server and RealTime() - server.at < 3 then
        rows[#rows + 1] = {} -- divider
        rows[#rows + 1] = { string.format("Server %.0f/s", server.tickrate), string.format("%.1f ms (max %.1f)",
            server.tickAvg, server.tickMax) }
        rows[#rows + 1] = { string.format("Server %.1f MB", server.luaMem), string.format("%d ents  %d edicts",
            server.ents, server.edicts) }
    end

    return rows
end

local function drawRows(rows, x, y, w, pad, lh)
    local cy = y + pad
    for _, r in ipairs(rows) do
        if #r > 0 then
            draw.SimpleText(r[1], "DevKit_HUD", x + pad, cy, TEXT_MAIN, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            draw.SimpleText(r[2], "DevKit_HUD", x + w - pad, cy, TEXT_DIM, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
            cy = cy + lh
        else
            surface.SetDrawColor(DIVIDER)
            surface.DrawRect(x + pad, cy + 3, w - pad * 2, 1)
            cy = cy + 7
        end
    end
    return cy
end

-- Frame time graph: 33.3 ms (30 fps) top, 16.7 ms (60 fps) mid.
local function drawGraph(gx, gy, gw, gh)
    surface.SetDrawColor(GRAPH_BG)
    surface.DrawRect(gx, gy, gw, gh)

    local midY = gy + math.floor(gh * 0.5)
    surface.SetDrawColor(GRAPH_GRID)
    surface.DrawLine(gx, midY, gx + gw, midY)

    local step = (gw - 2) / (SAMPLES - 1)
    local prevX, prevY

    for i = 1, SAMPLES do
        local idx = (head + i - 1) % SAMPLES + 1
        local ft = frames[idx]
        if ft then
            local ratio = math.min(ft / 0.0333, 1)
            local px = gx + 1 + (i - 1) * step
            local py = gy + gh - 1 - ratio * (gh - 2)
            local col = frameColor(ft)

            if prevX then
                local rx = math.floor(prevX)
                local rw = math.floor(px) - rx
                local ry = math.floor(py)
                if rw > 0 then
                    surface.SetDrawColor(col.r, col.g, col.b, 35)
                    surface.DrawRect(rx, ry, rw, gy + gh - 1 - ry)
                end

                surface.SetDrawColor(col)
                surface.DrawLine(prevX, prevY, px, py)
            end
            prevX, prevY = px, py
        else
            prevX, prevY = nil, nil
        end
    end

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

    local w, pad, lh, gh = 300, 8, 16, 44
    local textH = 0
    for _, r in ipairs(rows) do
        textH = textH + (#r > 0 and lh or 7)
    end

    local h = pad * 2 + textH + (showGraph and (6 + gh) or 0)
    local x, y = 10, 10

    surface.SetDrawColor(BG)
    surface.DrawRect(x, y, w, h)
    surface.SetDrawColor(BORDER)
    surface.DrawOutlinedRect(x, y, w, h)

    local cy = drawRows(rows, x, y, w, pad, lh)
    if showGraph then
        drawGraph(x + pad, cy + 4, w - pad * 2, gh)
    end

    DK.PerfHUDHeight = h + 10
end)

cvars.AddChangeCallback("devkit_perf",
    function(_, _, new) if new == "0" then frames, head, DK.PerfHUDHeight = {}, 0, 0 end end, "devkit_perf")
