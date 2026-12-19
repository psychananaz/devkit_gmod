-- Runs a string of Lua in the current realm and captures what it prints.
-- Used by the Lua tab, the devkit_lua_* commands and the toolgun.
--
-- Inside the code these shortcuts exist (they never overwrite real globals):
--   me     the player who ran the code
--   this   the entity they are looking at
--   there  where they are looking (hit position)
--   here   their position
--   dk     the DEVKIT table

local DK = DEVKIT

local SHORTCUTS = {
    me = function(ply) return ply end,
    this = function(ply) return IsValid(ply) and ply:GetEyeTrace().Entity or NULL end,
    there = function(ply) return IsValid(ply) and ply:GetEyeTrace().HitPos or vector_origin end,
    here = function(ply) return IsValid(ply) and ply:GetPos() or vector_origin end,
    dk = function() return DK end,
}

local function makeEnv(ply)
    return setmetatable({}, {
        __index = function(_, key)
            local short = SHORTCUTS[key]
            if short and rawget(_G, key) == nil then return short(ply) end
            return _G[key]
        end,
        __newindex = _G, -- globals set by the code land in the real _G
    })
end

local function pack(...) return { n = select("#", ...), ... } end

local MAX_OUTPUT = 30000

-- Returns ok (boolean) and the captured output (string).
function DK.RunLua(code, ply, chunkName)
    chunkName = chunkName or "DevKit"

    -- Try as an expression first so "this:GetModel()" shows its value.
    local fn = CompileString("return " .. code, chunkName, false)
    if not isfunction(fn) then fn = CompileString(code, chunkName, false) end
    if not isfunction(fn) then return false, "Syntax error: " .. tostring(fn) end

    setfenv(fn, makeEnv(ply))

    local buf, size = {}, 0
    local function add(s)
        if size > MAX_OUTPUT then return end
        buf[#buf + 1] = s
        size = size + #s
    end

    local oPrint, oMsg, oMsgN, oMsgC = print, Msg, MsgN, MsgC
    local function strs(sep, ...)
        local parts = {}
        for i = 1, select("#", ...) do
            local v = select(i, ...)
            if not IsColor(v) or sep == "\t" then parts[#parts + 1] = tostring(v) end
        end
        return table.concat(parts, sep)
    end

    print = function(...)
        add(strs("\t", ...) .. "\n")
        oPrint(...)
    end
    Msg = function(...)
        add(strs("", ...))
        oMsg(...)
    end
    MsgN = function(...)
        add(strs("", ...) .. "\n")
        oMsgN(...)
    end
    MsgC = function(...)
        add(strs("", ...))
        oMsgC(...)
    end

    local res = pack(xpcall(fn, function(err)
        return tostring(err) .. "\n" .. debug.traceback("", 2):gsub("^\n", "")
    end))

    print, Msg, MsgN, MsgC = oPrint, oMsg, oMsgN, oMsgC

    local ok = res[1]
    if not ok then
        add("Error: " .. tostring(res[2]) .. "\n")
    else
        for i = 2, res.n do
            add("= " .. DK.Dump(res[i], 1, 80) .. "\n")
        end
    end

    local out = table.concat(buf)
    if size > MAX_OUTPUT then out = out:sub(1, MAX_OUTPUT) .. "\n... (output cut off)" end
    return ok, out
end

-- Times a function. Returns total seconds and seconds per call.
function DK.Bench(fn, iterations)
    iterations = math.Clamp(math.floor(iterations or 1000), 1, 10000000)
    local start = SysTime()
    for _ = 1, iterations do fn() end
    local total = SysTime() - start
    return total, total / iterations
end

-- Benchmarks a string of Lua (compiled once, run many times).
function DK.BenchLua(code, iterations, ply)
    local fn = CompileString(code, "DevKit bench", false)
    if not isfunction(fn) then return false, "Syntax error: " .. tostring(fn) end
    setfenv(fn, makeEnv(ply))
    local ok, total, per = pcall(DK.Bench, fn, iterations)
    if not ok then return false, "Error: " .. tostring(total) end
    return true, string.format("%d runs in %.3f ms (%.4f ms per run, %.0f runs per second)",
        iterations, total * 1000, per * 1000, per > 0 and 1 / per or 0)
end
