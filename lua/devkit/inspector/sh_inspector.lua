-- Collects everything worth knowing about an entity in the current realm.
-- DEVKIT.Inspect( ent ) returns a list of sections:
--   { { name = "General", rows = { { "Class", "prop_physics" }, ... } }, ... }
-- The client merges its own result with the server's in the Inspector tab.

local DK = DEVKIT

local MAX_ROWS = 300

local function section(list, name)
    local s = { name = name, rows = {} }
    list[#list + 1] = s
    return function(key, value)
        if #s.rows >= MAX_ROWS then return end
        s.rows[#s.rows + 1] = { tostring(key), isstring(value) and value or DK.Format(value) }
    end
end

local function sortedPairs(tbl)
    local keys = table.GetKeys(tbl)
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local i = 0
    return function()
        i = i + 1
        local k = keys[i]
        if k ~= nil then return k, tbl[k] end
    end
end

local function tryCall(ent, method, ...)
    local fn = ent[method]
    if not isfunction(fn) then return nil end
    local ok, a, b = pcall(fn, ent, ...)
    if ok then return a, b end
end

function DK.Inspect(ent)
    local out = {}
    if not IsEntity(ent) or ent == NULL then return out end

    local isWorld = DK.IsWorld(ent)
    if not isWorld and not IsValid(ent) then return out end

    -- General
    local add = section(out, "General")
    add("Class", ent:GetClass())
    add("EntIndex", ent:EntIndex())
    if SERVER then
        add("MapCreationID", ent:MapCreationID())
        add("CreationID", ent:GetCreationID())
        add("Name (targetname)", ent:GetName())
    end
    add("Model", ent:GetModel() or "")
    add("Skin", ent:GetSkin())
    add("Material", ent:GetMaterial())
    add("Color", ent:GetColor())
    add("RenderMode", DK.EnumName("RENDERMODE_", ent:GetRenderMode()))
    add("Health", ent:Health() .. " / " .. ent:GetMaxHealth())
    add("Owner", ent:GetOwner())
    add("Parent", ent:GetParent())
    add("Children", #ent:GetChildren())
    add("CreationTime", string.format("%.1f (%.1fs ago)", ent:GetCreationTime(), CurTime() - ent:GetCreationTime()))
    if SERVER then
        local creator = tryCall(ent, "GetCreator")
        if creator ~= nil then add("Creator", creator) end
        local cppi = tryCall(ent, "CPPIGetOwner")
        if cppi ~= nil then add("Prop owner (CPPI)", cppi) end
    else
        add("Dormant", ent:IsDormant())
        add("Distance", DK.Num(LocalPlayer():GetPos():Distance(ent:GetPos())))
    end
    if ent.PrintName then add("PrintName", tostring(ent.PrintName)) end
    if ent.Base then add("Lua base", tostring(ent.Base)) end
    if ent.Folder then add("Lua folder", tostring(ent.Folder)) end

    -- Transform
    add = section(out, "Transform")
    add("Pos", ent:GetPos())
    add("Angles", ent:GetAngles())
    if IsValid(ent:GetParent()) then
        add("LocalPos", ent:GetLocalPos())
        add("LocalAngles", ent:GetLocalAngles())
    end
    add("OBBMins", ent:OBBMins())
    add("OBBMaxs", ent:OBBMaxs())
    add("OBBCenter", ent:OBBCenter())
    add("BoundingRadius", ent:BoundingRadius())
    add("Velocity", ent:GetVelocity())
    add("Speed", DK.Num(ent:GetVelocity():Length()))
    add("MoveType", DK.EnumName("MOVETYPE_", ent:GetMoveType()))
    add("Solid", DK.EnumName("SOLID_", ent:GetSolid()))
    add("CollisionGroup", DK.EnumName("COLLISION_GROUP_", ent:GetCollisionGroup()))
    if CLIENT then
        local mins, maxs = ent:GetRenderBounds()
        add("RenderBounds", DK.Vec(mins) .. " - " .. DK.Vec(maxs))
    end

    -- Physics (server has the real physics objects)
    if SERVER and not isWorld then
        add = section(out, "Physics")
        local count = ent:GetPhysicsObjectCount()
        add("Objects", count)
        local phys = ent:GetPhysicsObject()
        if IsValid(phys) then
            add("Mass", phys:GetMass())
            add("Material", phys:GetMaterial())
            add("Motion enabled", phys:IsMotionEnabled())
            add("Asleep", phys:IsAsleep())
            add("Gravity", phys:IsGravityEnabled())
            add("Drag", phys:IsDragEnabled())
            add("Velocity", phys:GetVelocity())
            add("AngleVelocity", phys:GetAngleVelocity())
            local lin, ang = phys:GetDamping()
            add("Damping", DK.Num(lin) .. " linear, " .. DK.Num(ang) .. " angular")
            add("Inertia", phys:GetInertia())
            add("Volume", phys:GetVolume() or 0)
        else
            add("Physics object", "none")
        end
    end

    -- Player / NPC / weapon / vehicle extras
    if ent:IsPlayer() then
        add = section(out, "Player")
        add("Nick", ent:Nick())
        add("SteamID", ent:SteamID())
        add("UserGroup", ent:GetUserGroup())
        add("Team", team.GetName(ent:Team()) .. " (" .. ent:Team() .. ")")
        add("Armor", ent:Armor())
        add("Alive", ent:Alive())
        add("Active weapon", ent:GetActiveWeapon())
        add("Vehicle", ent:GetVehicle())
        add("Ping", ent:Ping())
        add("Walk / Run speed", ent:GetWalkSpeed() .. " / " .. ent:GetRunSpeed())
        add("Observer mode", ent:GetObserverMode())
        add("EyeAngles", ent:EyeAngles())
        add("ShootPos", ent:GetShootPos())
    end
    if ent:IsNPC() and SERVER then
        add = section(out, "NPC")
        add("State", DK.EnumName("NPC_STATE_", ent:GetNPCState()))
        add("Enemy", ent:GetEnemy())
        add("Schedule", tryCall(ent, "GetCurrentSchedule") or "?")
        add("Active weapon", ent:GetActiveWeapon())
    end
    if ent:IsWeapon() then
        add = section(out, "Weapon")
        add("Clip1 / Clip2", ent:Clip1() .. " / " .. ent:Clip2())
        add("Primary ammo", game.GetAmmoName(ent:GetPrimaryAmmoType()) or "none")
        add("Secondary ammo", game.GetAmmoName(ent:GetSecondaryAmmoType()) or "none")
        add("Hold type", ent:GetHoldType())
        add("Weapon owner", ent:GetOwner())
    end
    if ent:IsVehicle() then
        add = section(out, "Vehicle")
        if SERVER then
            add("Driver", ent:GetDriver())
            add("Vehicle class", ent:GetVehicleClass())
        end
        add("Third person", ent:GetThirdPersonMode())
    end

    -- Model: bodygroups, materials, attachments, bones, animation
    local model = ent:GetModel()
    if model and model ~= "" and not isWorld then
        add = section(out, "Model")
        for _, bg in ipairs(ent:GetBodyGroups() or {}) do
            if bg.num > 1 then
                add("Bodygroup " .. bg.id .. " " .. bg.name, ent:GetBodygroup(bg.id) .. " of " .. (bg.num - 1))
            end
        end
        for i, mat in ipairs(ent:GetMaterials() or {}) do
            local sub = ent:GetSubMaterial(i - 1)
            add("SubMaterial " .. (i - 1), mat .. (sub ~= "" and ("  ->  " .. sub) or ""))
        end
        for _, att in ipairs(ent:GetAttachments() or {}) do
            local a = ent:GetAttachment(att.id)
            if a then add("Attachment " .. att.id .. " " .. att.name, DK.Vec(ent:WorldToLocal(a.Pos))) end
        end
        add("Bone count", ent:GetBoneCount())
        local seq = ent:GetSequence()
        add("Sequence", tostring(ent:GetSequenceName(seq)) .. " (" .. seq .. ")")
        add("Cycle", ent:GetCycle())
        add("PlaybackRate", ent:GetPlaybackRate())
    end

    -- Key values (server only)
    if SERVER then
        local kv = ent:GetKeyValues()
        if kv and next(kv) then
            add = section(out, "KeyValues")
            for k, v in sortedPairs(kv) do add(k, v) end
        end
    end

    -- Networked variables
    local dt = tryCall(ent, "GetNetworkVars")
    if istable(dt) and next(dt) then
        add = section(out, "NetworkVars")
        for k, v in sortedPairs(dt) do add(k, v) end
    end
    local nw = ent:GetNWVarTable()
    if istable(nw) and next(nw) then
        add = section(out, "NWVars")
        for k, v in sortedPairs(nw) do add(k, v) end
    end
    local nw2 = tryCall(ent, "GetNW2VarTable")
    if istable(nw2) and next(nw2) then
        add = section(out, "NW2Vars")
        for k, v in sortedPairs(nw2) do
            if istable(v) and v.value ~= nil then v = v.value end
            add(k, v)
        end
    end

    -- The entity's Lua table (fields set by its code)
    if not isWorld then
        local tbl = ent:GetTable()
        if istable(tbl) and next(tbl) then
            add = section(out, "Lua table")
            for k, v in sortedPairs(tbl) do add(k, v) end
        end
    end

    return out
end
