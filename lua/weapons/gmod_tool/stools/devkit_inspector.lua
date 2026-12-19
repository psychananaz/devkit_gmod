-- DevKit Inspector toolgun mode.
-- Left click: open the Inspector on what you hit (world included).
-- Right click: copy the entity's model, position and angles as Lua
--              (or the hit position and surface angle on the world).
-- Reload: draw the entity's bounds, axes and the trace for 10 seconds.
-- TODO: maybe draw indefinitely instead of just 10 seconds?

TOOL.Category = "DevKit"
TOOL.Name = "#tool.devkit_inspector.name"

if CLIENT then
    language.Add("tool.devkit_inspector.name", "Inspector")
    language.Add("tool.devkit_inspector.desc", "Inspect entities and copy their placement as Lua")
    language.Add("tool.devkit_inspector.left", "Open the Inspector on this")
    language.Add("tool.devkit_inspector.right", "Copy model, position and angles as Lua")
    language.Add("tool.devkit_inspector.reload", "Draw bounds, axes and trace for 10 s")
    TOOL.Information = { { name = "left" }, { name = "right" }, { name = "reload" } }
end

local function send(ply, action, write)
    net.Start("devkit_Tool")
    net.WriteString(action)
    write()
    net.Send(ply)
end

function TOOL:LeftClick(tr)
    if CLIENT then return true end
    local ent = tr.Entity
    send(self:GetOwner(), "inspect", function() net.WriteEntity(ent) end)
    return true
end

function TOOL:RightClick(tr)
    if CLIENT then return true end
    local ent = tr.Entity
    local DK = DEVKIT
    local text
    if IsValid(ent) then
        text = string.format("-- [%d] %s\n%q\n%s, %s", ent:EntIndex(), ent:GetClass(), ent:GetModel() or "",
            DK.Vec(ent:GetPos()), DK.Ang(ent:GetAngles()))
    else
        text = DK.Vec(tr.HitPos) .. ", " .. DK.Ang(tr.HitNormal:Angle())
    end
    send(self:GetOwner(), "copy", function() net.WriteString(text) end)
    return true
end

function TOOL:Reload(tr)
    if CLIENT then return true end
    local DK = DEVKIT
    if not DK.Can(self:GetOwner(), "view") then return false end
    DK.Draw.Trace(tr, 10)
    if IsValid(tr.Entity) then DK.Draw.Entity(tr.Entity, 10) end
    return true
end

if CLIENT then
    function TOOL:DrawHUD()
        local DK = DEVKIT
        local tr = LocalPlayer():GetEyeTrace()
        local ent = tr.Entity
        local lines = { DK.EntString(ent) }
        if IsValid(ent) then
            lines[#lines + 1] = tostring(ent:GetModel())
            lines[#lines + 1] = DK.Vec(ent:GetPos())
            lines[#lines + 1] = DK.Ang(ent:GetAngles())
        else
            lines[#lines + 1] = DK.Vec(tr.HitPos)
            lines[#lines + 1] = tostring(tr.HitTexture)
        end
        DK.ToolHUDBox(lines)
    end
end

function TOOL.BuildCPanel(panel)
    panel:Help("#tool.devkit_inspector.desc")
    panel:Help("Right click copies Lua you can paste straight into your code.")
    panel:Button("Open DevKit window", "devkit_menu")
    panel:Button("Inspect what I'm looking at", "devkit_inspect")
end
