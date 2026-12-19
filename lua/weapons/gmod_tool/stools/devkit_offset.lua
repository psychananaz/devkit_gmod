-- DevKit Offset toolgun mode: find positions relative to an entity, for
-- seat offsets, attachment points, spawn positions and so on.
-- Left click: pick the base entity.
-- Right click: copy the local position and angle of what you hit,
--              relative to the base (another entity's pos/ang, or the hit
--              point with the surface angle).
-- Reload: clear the base.

TOOL.Category = "DevKit"
TOOL.Name = "#tool.devkit_offset.name"

if CLIENT then
    language.Add("tool.devkit_offset.name", "Offset finder")
    language.Add("tool.devkit_offset.desc", "Get positions and angles in an entity's local space as Lua")
    language.Add("tool.devkit_offset.left", "Pick the base entity")
    language.Add("tool.devkit_offset.right", "Copy the local position and angle of what you hit")
    language.Add("tool.devkit_offset.reload", "Clear the base entity")
    TOOL.Information = { { name = "left" }, { name = "right" }, { name = "reload" } }
end

local function sendBase(self)
    net.Start("devkit_Tool")
    net.WriteString("offset")
    net.WriteEntity(self.DevKitBase or NULL)
    net.Send(self:GetOwner())
end

-- Local pos/ang of the hit relative to base, as Lua.
local function localOffset(base, tr)
    local DK = DEVKIT
    local ent = tr.Entity
    if IsValid(ent) and ent ~= base then
        return DK.Vec(base:WorldToLocal(ent:GetPos())) .. ", " .. DK.Ang(base:WorldToLocalAngles(ent:GetAngles())),
            "entity"
    end
    return DK.Vec(base:WorldToLocal(tr.HitPos)) .. ", " .. DK.Ang(base:WorldToLocalAngles(tr.HitNormal:Angle())), "point"
end

function TOOL:LeftClick(tr)
    if CLIENT then return true end
    if not IsValid(tr.Entity) then return false end
    self.DevKitBase = tr.Entity
    sendBase(self)
    return true
end

function TOOL:RightClick(tr)
    if CLIENT then return true end
    local base = self.DevKitBase
    if not IsValid(base) then return false end
    local text = localOffset(base, tr)
    net.Start("devkit_Tool")
    net.WriteString("copy")
    net.WriteString(text)
    net.Send(self:GetOwner())
    return true
end

function TOOL:Reload()
    if CLIENT then return true end
    self.DevKitBase = nil
    sendBase(self)
    return true
end

if CLIENT then
    function TOOL:DrawHUD()
        local DK = DEVKIT
        local base = DK.ToolState.offsetBase
        if not IsValid(base) then
            DK.ToolHUDBox({ "Left click an entity to use as the base" })
            return
        end
        local tr = LocalPlayer():GetEyeTrace()
        local pos, ang = base:GetPos(), base:GetAngles()
        local s = math.max(base:BoundingRadius() * 0.6, 12)
        DK.ScreenLine(pos, pos + ang:Forward() * s, Color(255, 60, 60))
        DK.ScreenLine(pos, pos - ang:Right() * s, Color(60, 255, 60))
        DK.ScreenLine(pos, pos + ang:Up() * s, Color(60, 120, 255))
        DK.ScreenLine(pos, tr.HitPos, Color(255, 255, 255, 80))

        local text, kind = localOffset(base, tr)
        DK.ToolHUDBox({
            "Base " .. DK.EntString(base),
            "Local " .. kind .. ":",
            text,
            "(red = forward +X, green = left +Y, blue = up +Z)",
        })
    end
end

function TOOL.BuildCPanel(panel)
    panel:Help("#tool.devkit_offset.desc")
    panel:Help("Use the copied values with base:LocalToWorld( pos ) and base:LocalToWorldAngles( ang ).")
end
