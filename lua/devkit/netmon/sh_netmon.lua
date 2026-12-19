-- Net message monitor. While active it counts every net message sent and
-- received in this realm, with bytes and the last sender.
-- DEVKIT.NetMon.Start() / .Stop() / .Reset() / .Snapshot()

local DK = DEVKIT
DK.NetMon = DK.NetMon or { Active = false, Log = false }
local M = DK.NetMon

M.In = M.In or {}
M.Out = M.Out or {}
M.Started = M.Started or 0

-- The tabs poll these once a second, which would otherwise dominate the stats.
local IGNORE = {
    devkit_netreq = true,
    devkit_netstats = true,
    devkit_perfreq = true,
    devkit_perfdata = true,
}

local function record(tbl, name, bits, who)
    if not M.Active or IGNORE[name:lower()] then return end
    local s = tbl[name]
    if not s then
        s = { count = 0, bytes = 0, max = 0 }
        tbl[name] = s
    end
    local bytes = math.ceil(bits / 8)
    s.count = s.count + 1
    s.bytes = s.bytes + bytes
    if bytes > s.max then s.max = bytes end
    s.last = CurTime()
    if who then s.who = who end
    if M.Log then
        MsgC(DK.Color, "[DevKit net] ", color_white, (tbl == M.In and "IN  " or "OUT "), name, "  ", bytes, " bytes",
            who and ("  " .. who) or "", "\n")
    end
end

-- Originals captured at install, and our replacements, kept across reloads so we never wrap twice.
M.Orig = M.Orig or {}
M.Wrap = M.Wrap or {}
local O, W = M.Orig, M.Wrap

local SENDERS = SERVER and { "Send", "SendOmit", "Broadcast", "SendPVS", "SendPAS" } or { "SendToServer" }
local WRAPPED = { "Incoming", "ReadHeader", "Start" }
for _, s in ipairs(SENDERS) do WRAPPED[#WRAPPED + 1] = s end

-- net.Incoming is wrapped as a passthrough so other addons' wrappers still run. The message
-- name is only known once the header is read, so the counting happens in net.ReadHeader.
local function install()
    if M.Installed then
        for _, k in ipairs(WRAPPED) do
            if net[k] == O[k] then net[k] = W[k] end
        end
        return
    end
    M.Installed = true

    for _, k in ipairs(WRAPPED) do O[k] = net[k] end

    local inLen, inClient
    W.Incoming = function(len, client)
        inLen, inClient = len, client
        local a, b = O.Incoming(len, client)
        inLen, inClient = nil, nil
        return a, b
    end

    W.ReadHeader = function()
        local i = O.ReadHeader()
        if inLen then
            local name = util.NetworkIDToString(i)
            if name then record(M.In, name, inLen, IsValid(inClient) and inClient:Nick() or nil) end
            inLen, inClient = nil, nil
        end
        return i
    end

    local current
    W.Start = function(name, unreliable)
        current = name
        return O.Start(name, unreliable)
    end

    for _, s in ipairs(SENDERS) do
        local orig = O[s]
        W[s] = function(...)
            if current then
                record(M.Out, current, (net.BytesWritten() or 0) * 8)
                current = nil
            end
            return orig(...)
        end
    end

    for _, k in ipairs(WRAPPED) do net[k] = W[k] end
end

-- Wrappers another addon has since wrapped again stay in place; record() ignores them while stopped.
local function uninstall()
    if not M.Installed then return end
    local all = true
    for _, k in ipairs(WRAPPED) do
        if net[k] == W[k] then net[k] = O[k] else all = false end
    end
    M.Installed = not all
end

function M.Start()
    if M.Active then return end
    M.Active = true
    M.Started = CurTime()
    install()
end

function M.Stop()
    M.Active = false
    uninstall()
end

function M.Reset()
    M.In, M.Out = {}, {}
    M.Started = CurTime()
end

-- Rows of { dir, name, count, bytes, max, secondsSinceLast, lastSender }.
function M.Snapshot()
    local rows, now = {}, CurTime()
    for dir, tbl in pairs({ IN = M.In, OUT = M.Out }) do
        for name, s in pairs(tbl) do
            rows[#rows + 1] = { dir, name, s.count, s.bytes, s.max, math.Round(now - (s.last or now), 1), s.who or "" }
        end
    end
    table.sort(rows, function(a, b) return a[4] > b[4] end)
    return rows, M.Active and (now - M.Started) or 0
end
