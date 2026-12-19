-- Running Lua on the server and on clients. Superadmins only (devkit_lua_enabled
-- turns it off entirely). Every run is logged to data/devkit/server_log.txt.

local DK = DEVKIT

local TARGET_SERVER, TARGET_SHARED, TARGET_CLIENTS = 0, 1, 2
local TARGET_NAMES = { [0] = "server", [1] = "shared", [2] = "all clients" }

function DK.SendLuaResult(ply, ok, out, where)
    if not IsValid(ply) then
        print(out)
        return
    end
    net.Start("devkit_LuaResult")
    net.WriteBool(ok)
    net.WriteString(where)
    net.WriteString(out)
    net.Send(ply)
end

local function sendToClients(code, ply)
    net.Start("devkit_LuaClient")
    net.WriteString(code)
    net.WriteString(IsValid(ply) and ply:Nick() or "Console")
    net.Broadcast()
end

-- Runs code for ply on the given target and replies with the output.
function DK.RunFor(ply, code, target)
    DK.Log(ply, "ran Lua on " .. TARGET_NAMES[target] .. ": " .. code)

    if target == TARGET_SERVER or target == TARGET_SHARED then
        local ok, out = DK.RunLua(code, ply, "DevKit (" .. (IsValid(ply) and ply:Nick() or "Console") .. ")")
        DK.SendLuaResult(ply, ok, out, "server")
    end
    if target == TARGET_SHARED or target == TARGET_CLIENTS then
        sendToClients(code, ply)
        if target == TARGET_CLIENTS then
            DK.SendLuaResult(ply, true, "Sent to " .. player.GetCount() .. " client(s)\n", "clients")
        end
    end
end

DK.Receive("devkit_LuaRun", "lua", 0.2, function(len, ply)
    local target = net.ReadUInt(2)
    local code = net.ReadString()
    if not TARGET_NAMES[target] then return end
    if code == "" or #code > 60000 then return end
    DK.RunFor(ply, code, target)
end)


-- Console versions. Typed in a client console these run on the server
-- with that player's permissions.
DK.ServerCommand("devkit_lua_sv", "lua", "Run Lua on the server: devkit_lua_sv <code>", function(ply, args, argStr)
    if argStr == "" then return end
    DK.RunFor(ply, argStr, TARGET_SERVER)
end)

DK.ServerCommand("devkit_lua_sh", "lua", "Run Lua on the server and all clients: devkit_lua_sh <code>",
    function(ply, args, argStr)
        if argStr == "" then return end
        DK.RunFor(ply, argStr, TARGET_SHARED)
    end)

DK.ServerCommand("devkit_lua_clients", "lua", "Run Lua on all clients: devkit_lua_clients <code>",
    function(ply, args, argStr)
        if argStr == "" then return end
        DK.RunFor(ply, argStr, TARGET_CLIENTS)
    end)

DK.ServerCommand("devkit_bench_sv", "lua", "Benchmark Lua on the server: devkit_bench_sv <iterations> <code>",
    function(ply, args, argStr)
        local n = tonumber(args[1])
        local code = argStr:gsub("^%s*%S+%s*", "")
        if not n or code == "" then
            DK.Reply(ply, "Usage: devkit_bench_sv <iterations> <code>")
            return
        end
        DK.Log(ply, "benchmarked Lua on server: " .. code)
        local ok, out = DK.BenchLua(code, math.Clamp(n, 1, 1000000), ply)
        DK.SendLuaResult(ply, ok, out .. "\n", "server")
    end)
