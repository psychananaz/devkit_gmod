-- Hook and net receiver profiler. For a few seconds it wraps every hook
-- function and net receiver in this realm with a timer, then puts the
-- originals back and reports which ones cost the most.
-- DEVKIT.Profiler.Start( seconds, callback( rows ) )

local DK = DEVKIT
DK.Profiler = DK.Profiler or {}
local P = DK.Profiler

local function finish(rec, start, ...)
    local d = SysTime() - start
    rec.calls = rec.calls + 1
    rec.total = rec.total + d
    if d > rec.max then rec.max = d end
    return ...
end

local function wrap(rec, fn)
    return function(...) return finish(rec, SysTime(), fn(...)) end
end

function P.IsRunning() return P.Running == true end

function P.Start(seconds, callback)
    if P.Running then return false end
    P.Running = true
    P.Records, P.Wrapped = {}, {}
    seconds = math.Clamp(seconds or 5, 1, 60)

    for event, hooks in pairs(hook.GetTable()) do
        for id, fn in pairs(hooks) do
            if isfunction(fn) and (isstring(id) or IsValid(id)) then
                local rec = { kind = "hook", event = event, id = isstring(id) and id or DK.Format(id, 60), src = DK
                .FuncSource(fn), calls = 0, total = 0, max = 0 }
                local w = wrap(rec, fn)
                P.Records[#P.Records + 1] = rec
                P.Wrapped[#P.Wrapped + 1] = { "hook", event, id, fn, w }
                hook.Add(event, id, w)
            end
        end
    end

    for name, fn in pairs(net.Receivers) do
        local rec = { kind = "net", event = "net.Receive", id = name, src = DK.FuncSource(fn), calls = 0, total = 0, max = 0 }
        local w = wrap(rec, fn)
        P.Records[#P.Records + 1] = rec
        P.Wrapped[#P.Wrapped + 1] = { "net", nil, name, fn, w }
        net.Receivers[name] = w
    end

    P.StartTime = SysTime()
    timer.Create("devkit_Profiler", seconds, 1, function()
        local rows = P.Stop()
        if callback then callback(rows) end
    end)
    return true
end

-- Puts the original functions back (only where nothing replaced our wrapper
-- meanwhile) and returns the result rows, slowest total first:
-- { kind, event, id, calls, totalMs, avgMs, maxMs, source }
function P.Stop()
    if not P.Running then return {} end
    P.Running = false
    timer.Remove("devkit_Profiler")

    local hooks = hook.GetTable()
    for _, w in ipairs(P.Wrapped) do
        local kind, event, id, orig, wrapper = w[1], w[2], w[3], w[4], w[5]
        if kind == "hook" then
            if hooks[event] and hooks[event][id] == wrapper and (isstring(id) or IsValid(id)) then
                hook.Add(event, id, orig)
            end
        elseif net.Receivers[id] == wrapper then
            net.Receivers[id] = orig
        end
    end

    local elapsed = SysTime() - (P.StartTime or SysTime())
    local rows = {}
    for _, r in ipairs(P.Records) do
        if r.calls > 0 then
            rows[#rows + 1] = { r.kind, r.event, r.id, r.calls, r.total * 1000, r.total * 1000 / r.calls, r.max * 1000, r
                .src }
        end
    end
    table.sort(rows, function(a, b) return a[5] > b[5] end)
    P.Records, P.Wrapped = nil, nil
    P.LastElapsed = elapsed
    return rows, elapsed
end
