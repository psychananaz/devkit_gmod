-- Server side of the Inspector: sends entity info and applies edits.

local DK = DEVKIT

function DK.SendInspect(ply, ent)
    net.Start("devkit_InspectData")
    net.WriteEntity(ent)
    DK.WriteTable(DK.Inspect(ent))
    net.Send(ply)
end

DK.Receive("devkit_Inspect", "view", 0.1, function(len, ply)
    local ent = net.ReadEntity()
    if ent ~= NULL and not IsValid(ent) and not DK.IsWorld(ent) then return end
    DK.SendInspect(ply, ent)
end)

local function finite(n) return isnumber(n) and n == n and math.abs(n) < 1e9 end

local function parseNumbers(str, count)
    local out = {}
    for part in string.gmatch(str, "[^%s,]+") do
        local n = tonumber(part)
        if not finite(n) then return nil end
        out[#out + 1] = n
    end
    if #out < count then return nil end
    return out
end

local function setFrozen(ent, frozen)
    for i = 0, ent:GetPhysicsObjectCount() - 1 do
        local phys = ent:GetPhysicsObjectNum(i)
        if IsValid(phys) then
            phys:EnableMotion(not frozen)
            if not frozen then phys:Wake() end
        end
    end
end

-- Each action gets ( ent, value string, ply ) and returns an error string on failure.
DK.EditActions = {
    pos = function(ent, v)
        local n = parseNumbers(v, 3)
        if not n then return "expected x y z" end
        ent:SetPos(Vector(n[1], n[2], n[3]))
        local phys = ent:GetPhysicsObject()
        if IsValid(phys) then phys:Wake() end
    end,
    ang = function(ent, v)
        local n = parseNumbers(v, 3)
        if not n then return "expected pitch yaw roll" end
        if ent:IsPlayer() then ent:SetEyeAngles(Angle(n[1], n[2], n[3])) else ent:SetAngles(Angle(n[1], n[2], n[3])) end
    end,
    color = function(ent, v)
        local n = parseNumbers(v, 3)
        if not n then return "expected r g b [a]" end
        local a = n[4] or 255
        ent:SetColor(Color(math.Clamp(n[1], 0, 255), math.Clamp(n[2], 0, 255), math.Clamp(n[3], 0, 255),
            math.Clamp(a, 0, 255)))
        if a < 255 and ent:GetRenderMode() == RENDERMODE_NORMAL then ent:SetRenderMode(RENDERMODE_TRANSCOLOR) end
    end,
    material = function(ent, v)
        if #v > 256 or v:find("..", 1, true) then return "bad material path" end
        ent:SetMaterial(v)
    end,
    model = function(ent, v)
        if ent:IsPlayer() then return "use the player model tools for players" end
        if not util.IsValidModel(v) then return "not a valid model" end
        ent:SetModel(v)
        if IsValid(ent:GetPhysicsObject()) then ent:PhysicsInit(SOLID_VPHYSICS) end
    end,
    skin = function(ent, v)
        local n = tonumber(v)
        if not finite(n) then return "expected a number" end
        ent:SetSkin(math.Clamp(math.floor(n), 0, math.max(ent:SkinCount() - 1, 0)))
    end,
    bodygroup = function(ent, v)
        local n = parseNumbers(v, 2)
        if not n then return "expected <id> <value>" end
        ent:SetBodygroup(math.floor(n[1]), math.floor(n[2]))
    end,
    health = function(ent, v)
        local n = tonumber(v)
        if not finite(n) then return "expected a number" end
        ent:SetHealth(math.floor(n))
    end,
    freeze = function(ent, v) setFrozen(ent, v == "1") end,
    gravity = function(ent, v)
        local phys = ent:GetPhysicsObject()
        if not IsValid(phys) then return "no physics object" end
        phys:EnableGravity(v == "1")
        phys:Wake()
    end,
    collide = function(ent, v)
        ent:SetCollisionGroup(v == "1" and COLLISION_GROUP_NONE or COLLISION_GROUP_WORLD)
    end,
    mass = function(ent, v)
        local n = tonumber(v)
        if not finite(n) or n <= 0 then return "expected a positive number" end
        local phys = ent:GetPhysicsObject()
        if not IsValid(phys) then return "no physics object" end
        phys:SetMass(math.Clamp(n, 0.01, 50000))
    end,
    keyvalue = function(ent, v)
        local key, value = v:match("^(%S+)%s*(.*)$")
        if not key then return "expected <key> <value>" end
        ent:SetKeyValue(key, value)
    end,
    fire = function(ent, v)
        local input, param = v:match("^(%S+)%s*(.*)$")
        if not input then return "expected <input> [param]" end
        ent:Fire(input, param, 0)
    end,
    remove = function(ent)
        if ent:IsPlayer() then return "can't remove players" end
        ent:Remove()
    end,
}

DK.Receive("devkit_EntEdit", "edit", 0.05, function(len, ply)
    local ent = net.ReadEntity()
    local action = net.ReadString()
    local value = net.ReadString()

    if not IsValid(ent) or DK.IsWorld(ent) then return end
    local fn = DK.EditActions[action]
    if not fn or #value > 512 then return end

    local err = fn(ent, value, ply)
    if err then
        DK.Reply(ply, "[DevKit] " .. action .. " failed: " .. err)
        return
    end

    DK.Log(ply, "edited " .. DK.EntString(ent) .. ": " .. action .. " " .. value)
    if IsValid(ent) then
        timer.Simple(0, function()
            if IsValid(ent) and IsValid(ply) then DK.SendInspect(ply, ent) end
        end)
    end
end)
