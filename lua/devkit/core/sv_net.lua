-- Registers every DevKit net message before any other server file uses one,
-- and provides the checked receiver every server handler goes through.

local DK = DEVKIT

local NAMES = {
    "devkit_Console",     -- s->c  text to print in the client console
    "devkit_LuaRun",      -- c->s  run Lua on the server / clients
    "devkit_LuaResult",   -- s->c  output of a Lua run
    "devkit_LuaClient",   -- s->c  Lua for clients to run
    "devkit_Inspect",     -- c->s  request server-side entity info
    "devkit_InspectData", -- s->c  server-side entity info
    "devkit_EntEdit",     -- c->s  change an entity
    "devkit_HooksReq",    -- c->s  request the server hook list
    "devkit_HookList",    -- s->c  server hook list
    "devkit_HookRemove",  -- c->s  remove a server hook
    "devkit_NetReq",      -- c->s  net monitor control
    "devkit_NetStats",    -- s->c  net monitor stats
    "devkit_ProfReq",     -- c->s  start the server profiler
    "devkit_ProfResult",  -- s->c  server profiler result
    "devkit_ErrorsReq",   -- c->s  request recent server errors
    "devkit_Errors",      -- s->c  server errors
    "devkit_PerfReq",     -- c->s  request server performance stats
    "devkit_PerfData",    -- s->c  server performance stats
    "devkit_Draw",        -- s->c  debug draw shapes
    "devkit_Reload",      -- s->c  include a Lua file on clients
    "devkit_Tool",        -- s->c  toolgun results for the owner
}

for _, name in ipairs(NAMES) do
    util.AddNetworkString(name)
end

-- Per-player rate limit. Returns true if the action may run now.
local lastUse = setmetatable({}, { __mode = "k" })

function DK.RateLimit(ply, key, interval)
    local t = lastUse[ply]
    if not t then
        t = {}
        lastUse[ply] = t
    end
    local now = SysTime()
    if t[key] and now < t[key] then return false end
    t[key] = now + interval
    return true
end

-- net.Receive with the sender, permission and rate checks every handler needs.
-- Handlers still validate the values they read.
function DK.Receive(name, perm, interval, fn)
    net.Receive(name, function(len, ply)
        if not IsValid(ply) or not ply:IsPlayer() then return end
        if not DK.Can(ply, perm) then
            DK.Warn(ply:Nick(), " tried ", name, " without permission")
            return
        end
        if not DK.RateLimit(ply, name, interval) then return end
        fn(len, ply)
    end)
end

-- Sends text to a player's console (or prints it on the server console).
function DK.Reply(ply, text)
    if not IsValid(ply) then
        print(text)
        return
    end
    for _, chunk in ipairs(DK.Chunks(text)) do
        net.Start("devkit_Console")
        net.WriteString(chunk)
        net.Send(ply)
    end
end

-- Logs powerful actions to data/devkit/server_log.txt.
function DK.Log(ply, text)
    local who = IsValid(ply) and (ply:Nick() .. " (" .. ply:SteamID() .. ")") or "Console"
    local line = os.date("%Y-%m-%d %H:%M:%S") .. "  " .. who .. "  " .. text:gsub("[\r\n]+", " "):sub(1, 500)
    file.CreateDir("devkit")
    file.Append("devkit/server_log.txt", line .. "\n")
    DK.Print(who, ": ", text:sub(1, 200))
end

-- Concommand that checks permissions first. The callback gets ply (NULL for the server console).
function DK.ServerCommand(name, perm, help, fn, autocomplete)
    concommand.Add(name, function(ply, cmd, args, argStr)
        if IsValid(ply) and not DK.Can(ply, perm) then
            DK.Reply(ply, "[DevKit] You don't have permission for " .. name)
            return
        end
        fn(ply, args, argStr or "")
    end, autocomplete, help)
end
