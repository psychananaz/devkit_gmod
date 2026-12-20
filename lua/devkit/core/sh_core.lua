local Color = Color
local CreateConVar = CreateConVar
local IsValid = IsValid
local LocalPlayer = LocalPlayer
local DK = DK
local MsgC = MsgC
local MsgN = MsgN
local math = math
local string = string
local debug = debug
local isentity = isentity
local game = game
local tostring = tostring
local hook = hook
local type = type
local IsColor = IsColor
local table = table
local ipairs = ipairs
local pairs = pairs
local isstring = isstring
local isnumber = isnumber
local util = util
local net = net

-- Core of DevKit: the global table, permissions, formatting helpers and
-- compressed table transfer used by every other file.

DK.Version = "1.0.0"
DK.Color = Color(90, 170, 255)
DK.ColorWarn = Color(255, 190, 60)
DK.ColorError = Color(255, 90, 90)
DK.ColorOk = Color(120, 230, 120)

------------------------------------------------------------------------
-- Permissions
------------------------------------------------------------------------
-- Levels: 0 everyone, 1 admins, 2 superadmins.
-- "view"  read server-side info (inspector, hooks, net stats, errors, perf)
-- "edit"  change things on the server (edit entities, remove hooks, reload, profile)
-- "lua"   run Lua on the server or other clients (always superadmin only)

local FLAGS = { FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY }

DK.cvView = CreateConVar("devkit_access_view", "1", FLAGS,
    "Who can read server-side debug info: 0 everyone, 1 admins, 2 superadmins", 0, 2)
DK.cvEdit = CreateConVar("devkit_access_edit", "2", FLAGS,
    "Who can change things on the server (entities, hooks, reload, profiler): 0 everyone, 1 admins, 2 superadmins", 0, 2)
DK.cvLua = CreateConVar("devkit_lua_enabled", "1", FLAGS,
    "Allow superadmins to run Lua on the server and on other clients", 0, 1)

DK.LevelNames = { [0] = "everyone", [1] = "admins", [2] = "superadmins" }

function DK.HasLevel(ply, level)
    if level <= 0 then return true end
    if not IsValid(ply) then return SERVER end -- the server console can do anything
    if level == 1 then return ply:IsAdmin() end
    return ply:IsSuperAdmin()
end

function DK.Can(ply, what)
    if CLIENT and ply == nil then ply = LocalPlayer() end
    if what == "view" then return DK.HasLevel(ply, DK.cvView:GetInt()) end
    if what == "edit" then return DK.HasLevel(ply, DK.cvEdit:GetInt()) end
    if what == "lua" then return DK.cvLua:GetBool() and DK.HasLevel(ply, 2) end
    return false
end

------------------------------------------------------------------------
-- Printing
------------------------------------------------------------------------

function DK.Print(...)
    MsgC(DK.Color, "[DevKit] ", color_white, ...)
    MsgN()
end

function DK.Warn(...)
    MsgC(DK.Color, "[DevKit] ", DK.ColorWarn, ...)
    MsgN()
end

------------------------------------------------------------------------
-- Formatting
------------------------------------------------------------------------

function DK.Num(n)
    if n ~= n then return "nan" end
    if n == math.huge then return "inf" end
    if n == -math.huge then return "-inf" end
    if n == math.floor(n) and math.abs(n) < 1e15 then return string.format("%d", n) end
    local s = string.format("%.2f", n)
    s = s:gsub("(%..-)0+$", "%1"):gsub("%.$", "")
    if s == "-0" then s = "0" end
    return s
end

function DK.Vec(v)
    return string.format("Vector( %s, %s, %s )", DK.Num(v.x), DK.Num(v.y), DK.Num(v.z))
end

function DK.Ang(a)
    return string.format("Angle( %s, %s, %s )", DK.Num(a.p), DK.Num(a.y), DK.Num(a.r))
end

function DK.Col(c)
    return string.format("Color( %d, %d, %d, %d )", c.r, c.g, c.b, c.a or 255)
end

function DK.FuncSource(fn)
    local info = debug.getinfo(fn, "S")
    if not info then return "?" end
    if info.what == "C" then return "[C]" end
    return info.short_src .. ":" .. info.linedefined
end

-- True only for the world entity (safe to call on NULL or removed entities).
function DK.IsWorld(ent)
    return isentity(ent) and ent == game.GetWorld()
end

function DK.EntString(ent)
    if not isentity(ent) then return tostring(ent) end
    if DK.IsWorld(ent) then return "[0] worldspawn" end
    if not IsValid(ent) then return "NULL" end
    if ent:IsPlayer() then return string.format("[%d] %s (%s)", ent:EntIndex(), ent:Nick(), ent:SteamID()) end
    return string.format("[%d] %s", ent:EntIndex(), ent:GetClass())
end

-- Returns a one-line string representation of any value.
function DK.Format(v, maxLen)
    local t = type(v)
    local s = ""
    if t == "string" then
        s = string.format("%q", v):gsub("\\\n", "\\n")
    elseif t == "number" then
        s = DK.Num(v)
    elseif t == "Vector" then
        s = DK.Vec(v)
    elseif t == "Angle" then
        s = DK.Ang(v)
    elseif IsColor(v) then
        s = DK.Col(v)
    elseif t == "table" then
        s = string.format("table (%d)", table.Count(v))
    elseif t == "function" then
        s = "function " .. DK.FuncSource(v)
    elseif isentity(v) then
        s = DK.EntString(v)
    else
        s = tostring(v)
    end
    maxLen = maxLen or 300
    if #s > maxLen then s = s:sub(1, maxLen) .. "…" end
    return s
end

-- Multi-line dump of a value, like PrintTable but returned as a string and
-- limited in depth and size so huge tables don't flood the console.
function DK.Dump(v, maxDepth, maxLines)
    maxDepth = maxDepth or 2
    maxLines = maxLines or 200
    if type(v) ~= "table" or IsColor(v) then return DK.Format(v) end

    local lines, seen = {}, {}
    local function walk(tbl, indent, depth)
        if seen[tbl] then
            lines[#lines + 1] = indent .. "-- (already shown)"
            return
        end
        seen[tbl] = true

        local keys = table.GetKeys(tbl)
        table.sort(keys, function(a, b)
            local ta, tb = type(a), type(b)
            if ta ~= tb then return ta < tb end
            if ta == "number" or ta == "string" then return a < b end
            return tostring(a) < tostring(b)
        end)

        for _, k in ipairs(keys) do
            if #lines >= maxLines then return end
            local val = tbl[k]
            local key = type(k) == "string" and k or "[" .. DK.Format(k, 60) .. "]"
            if type(val) == "table" and not IsColor(val) and depth < maxDepth then
                lines[#lines + 1] = indent .. key .. " = {"
                walk(val, indent .. "    ", depth + 1)
                lines[#lines + 1] = indent .. "}"
            else
                lines[#lines + 1] = indent .. key .. " = " .. DK.Format(val, 200)
            end
        end
    end

    walk(v, "", 0)
    if #lines >= maxLines then lines[#lines + 1] = "... (cut off at " .. maxLines .. " lines)" end
    if #lines == 0 then return "{} (empty table)" end
    return "{\n    " .. table.concat(lines, "\n    ") .. "\n}"
end

-- Reverse lookup of enum values, e.g. DK.EnumName( "MOVETYPE_", 6 ) -> "MOVETYPE_VPHYSICS".
local enumCache = {}
function DK.EnumName(prefix, value)
    local map = enumCache[prefix]
    if not map then
        map = {}
        for k, v in pairs(_G) do
            if isstring(k) and isnumber(v) and k:sub(1, #prefix) == prefix and map[v] == nil then
                map[v] = k
            end
        end
        enumCache[prefix] = map
    end
    return map[value] and (map[value] .. " (" .. value .. ")") or tostring(value)
end

------------------------------------------------------------------------
-- Compressed table transfer (server -> client only; the server never
-- decompresses data sent by clients)
------------------------------------------------------------------------

local MAX_BYTES = 60000 -- Maximum number of bytes allowed for compressed table data before truncation.

-- Writes a compressed table to the network. If the table is too large, it will be truncated.
function DK.WriteTable(tbl)
    local data = util.Compress(util.TableToJSON(tbl) or "{}") or ""
    if #data > MAX_BYTES then
        data = util.Compress(util.TableToJSON({ truncated = true }))
    end
    net.WriteUInt(#data, 16) -- 16 bits is probably enough for most cases (max 65535)
    net.WriteData(data, #data)
end

-- Reads a compressed table from the network.
-- Returns an empty table if the data is invalid or truncated.
function DK.ReadTable()
    local len = net.ReadUInt(16)
    if len == 0 then return {} end
    local json = util.Decompress(net.ReadData(len), 8 * 1024 * 1024)
    return json and util.JSONToTable(json) or {}
end

------------------------------------------------------------------------
-- Misc helpers
------------------------------------------------------------------------

-- What the player is looking at, as an entity (may be the world or NULL).
function DK.EyeEnt(ply)
    if CLIENT and ply == nil then ply = LocalPlayer() end
    if not IsValid(ply) then return NULL end
    return ply:GetEyeTrace().Entity
end

-- Splits text into chunks small enough for one net string each.
function DK.Chunks(text, size)
    size = size or 30000
    local out = {}
    for i = 1, #text, size do out[#out + 1] = text:sub(i, i + size - 1) end
    if #out == 0 then out[1] = "" end
    return out
end
