-- Server console commands for reloading code and managing entities.

local function validLuaPath(path)
    path = path:gsub("\\", "/"):gsub("^/+", ""):gsub("^lua/", "")
    if path == "" or path:find("..", 1, true) or not path:match("%.lua$") then return nil end
    if not file.Exists(path, "LUA") then return nil end
    return path
end

-- Re-runs a Lua file. cl_ files and client/ folders only run on clients, sv_ files and
-- server/ folders only on the server, everything else on both.
function DK.ReloadFile(path, ply)
    local name = string.GetFileFromFilename(path)
    local prefix = name:sub(1, 3)
    local dir = "/" .. string.GetPathFromFilename(path):lower()
    local clientOnly = prefix == "cl_" or name == "cl_init.lua" or dir:find("/client/", 1, true) ~= nil
    local serverOnly = prefix == "sv_" or name == "init.lua" or dir:find("/server/", 1, true) ~= nil
    local onServer = not clientOnly
    local onClients = not serverOnly

    DK.Log(ply, "reloaded " .. path)
    if onServer then
        local ok, err = pcall(include, path)
        if not ok then DK.Reply(ply, "[DevKit] Server error: " .. tostring(err)) end
    end
    if onClients then
        net.Start("devkit_Reload")
        net.WriteString(path)
        net.Broadcast()
    end
    DK.Reply(ply,
        "[DevKit] Reloaded " ..
        path ..
        " (" ..
        (onServer and "server" or "") ..
        (onServer and onClients and " + " or "") .. (onClients and "clients" or "") .. ")")
end

DK.ServerCommand("devkit_reload", "edit", "Re-run a Lua file: devkit_reload <path relative to lua/>",
    function(ply, args, argStr)
        local path = validLuaPath(argStr:Trim())
        if not path then
            DK.Reply(ply, "[DevKit] No Lua file at that path (relative to lua/, e.g. myaddon/sh_config.lua)")
            return
        end
        DK.ReloadFile(path, ply)
    end, function(cmd, argStr)
        -- Autocomplete folders and files under lua/
        local typed = argStr:Trim()
        local dir = typed:match("^(.*/)") or ""
        local files, dirs = file.Find(dir .. "*", "LUA")
        local out = {}
        for _, d in ipairs(dirs) do
            if (dir .. d):sub(1, #typed) == typed then out[#out + 1] = cmd .. " " .. dir .. d .. "/" end
        end
        for _, f in ipairs(files) do
            if f:match("%.lua$") and (dir .. f):sub(1, #typed) == typed then out[#out + 1] = cmd .. " " .. dir .. f end
        end
        return out
    end)

DK.ServerCommand("devkit_reload_addon", "edit",
    "Re-run an addon's autorun loader (if found): devkit_reload_addon <name> (runs lua/autorun/<name>.lua)",
    function(ply, args)
        local name = (args[1] or ""):gsub("[^%w_%-]", "")
        local candidates = { name, name .. "_init", name .. "_loader" }
        local path
        for _, candidate in ipairs(candidates) do
            path = validLuaPath("autorun/" .. candidate .. ".lua")
            if path then break end
        end
        if not path then
            DK.Reply(ply, "[DevKit] No lua/autorun/" .. name .. ".lua")
            return
        end
        DK.ReloadFile(path, ply)
    end)

local function findClass(pattern)
    local out = {}
    for _, ent in ipairs(ents.GetAll()) do
        if ent:GetClass() == pattern or (pattern:find("*", 1, true) and string.match(ent:GetClass(), "^" .. string.PatternSafe(pattern):gsub("%%%*", ".*") .. "$")) then
            out[#out + 1] = ent
        end
    end
    return out
end

-- Replaces every entity of a class with a fresh copy in the same spot,
-- so changes to its Initialize run without hunting them down.
DK.ServerCommand("devkit_respawn", "edit", "Respawn all entities of a class in place: devkit_respawn <class>",
    function(ply, args)
        local class = args[1]
        if not class or class == "" then
            DK.Reply(ply, "Usage: devkit_respawn <class>")
            return
        end
        local count = 0
        for _, old in ipairs(findClass(class)) do
            if not old:IsPlayer() and not old:CreatedByMap() then
                local new = ents.Create(old:GetClass())
                if IsValid(new) then
                    local phys = old:GetPhysicsObject()
                    local frozen = IsValid(phys) and not phys:IsMotionEnabled()
                    new:SetPos(old:GetPos())
                    new:SetAngles(old:GetAngles())
                    -- Set before Spawn so engine entities get the right model; scripted ones override it in Initialize.
                    local model = old:GetModel()
                    if model and model ~= "" then new:SetModel(model) end
                    new:Spawn()
                    new:Activate()
                    new:SetColor(old:GetColor())
                    new:SetRenderMode(old:GetRenderMode())
                    new:SetMaterial(old:GetMaterial())
                    new:SetSkin(old:GetSkin())
                    local nphys = new:GetPhysicsObject()
                    if frozen and IsValid(nphys) then nphys:EnableMotion(false) end
                    if IsValid(old:GetCreator()) then new:SetCreator(old:GetCreator()) end
                    old:Remove()
                    count = count + 1
                end
            end
        end
        DK.Log(ply, "respawned " .. count .. " x " .. class)
        DK.Reply(ply, "[DevKit] Respawned " .. count .. " " .. class)
    end)

DK.ServerCommand("devkit_remove_class", "edit",
    "Remove all entities of a class (* wildcard allowed): devkit_remove_class <class>", function(ply, args)
        local class = args[1]
        if not class or class == "" then
            DK.Reply(ply, "Usage: devkit_remove_class <class>")
            return
        end
        local count = 0
        for _, ent in ipairs(findClass(class)) do
            if not ent:IsPlayer() and not DK.IsWorld(ent) then
                ent:Remove()
                count = count + 1
            end
        end
        DK.Log(ply, "removed " .. count .. " x " .. class)
        DK.Reply(ply, "[DevKit] Removed " .. count .. " " .. class)
    end)

DK.ServerCommand("devkit_entlist", "view", "List server entities: devkit_entlist [class filter, * wildcard]",
    function(ply, args)
        local filter = args[1] or "*"
        local list = findClass(filter == "" and "*" or filter)
        local lines, counts = {}, {}
        for _, ent in ipairs(list) do
            counts[ent:GetClass()] = (counts[ent:GetClass()] or 0) + 1
            if #list <= 200 then
                lines[#lines + 1] = string.format("%-6d %-30s %-50s %s", ent:EntIndex(), ent:GetClass(),
                    ent:GetModel() or "", DK.Vec(ent:GetPos()))
            end
        end
        if #list > 200 then
            for class, n in SortedPairsByValue(counts, true) do lines[#lines + 1] = string.format("%6d  %s", n, class) end
            lines[#lines + 1] = "(" .. #list .. " entities, counts by class shown)"
        else
            lines[#lines + 1] = "(" .. #list .. " entities)"
        end
        DK.Reply(ply, table.concat(lines, "\n"))
    end)

local function entArg(arg)
    local ent = Entity(tonumber(arg) or -1)
    if IsValid(ent) then return ent end
end

DK.ServerCommand("devkit_goto", "edit", "Teleport to an entity: devkit_goto <entindex>", function(ply, args)
    local ent = entArg(args[1])
    if not IsValid(ply) or not ent then return end
    ply:SetPos(ent:GetPos() + Vector(0, 0, ent:OBBMaxs().z + 8))
    DK.Log(ply, "teleported to " .. DK.EntString(ent))
end)

DK.ServerCommand("devkit_bring", "edit", "Move an entity to where you look: devkit_bring <entindex>",
    function(ply, args)
        local ent = entArg(args[1])
        if not IsValid(ply) or not ent then return end
        local tr = ply:GetEyeTrace()
        ent:SetPos(tr.HitPos + tr.HitNormal * math.max(-ent:OBBMins().z, 4))
        local phys = ent:GetPhysicsObject()
        if IsValid(phys) then phys:Wake() end
        DK.Log(ply, "brought " .. DK.EntString(ent))
    end)

DK.ServerCommand("devkit_draw_ent", "view",
    "Draw an entity's bounds, axes and name for 10 s: devkit_draw_ent [entindex] (default: what you look at)",
    function(ply, args)
        local ent = entArg(args[1]) or (IsValid(ply) and ply:GetEyeTrace().Entity)
        if IsValid(ent) then DK.Draw.Entity(ent, 10) end
    end)

DK.ServerCommand("devkit_draw_trace", "view", "Draw your eye trace on the server for 10 s", function(ply)
    if IsValid(ply) then DK.Draw.Trace(ply:GetEyeTrace(), 10) end
end)

DK.ServerCommand("devkit_draw_clear_sv", "view", "Clear server debug shapes for everyone", function()
    DK.Draw.Clear()
end)
