-- DevKit Measure toolgun mode.
-- Left click: set point A.  Right click: set point B.  When both are set,
-- prints distance, offset and angle.  Reload: clear.  Snap rounds points to a grid.

TOOL.Category = "DevKit"
TOOL.Name = "#tool.devkit_measure.name"
TOOL.ClientConVar = { snap = "0" }

if CLIENT then
    language.Add("tool.devkit_measure.name", "Measure")
    language.Add("tool.devkit_measure.desc", "Measure distances, offsets and angles between two points")
    language.Add("tool.devkit_measure.left", "Set point A")
    language.Add("tool.devkit_measure.right", "Set point B")
    language.Add("tool.devkit_measure.reload", "Clear points")
    TOOL.Information = { { name = "left" }, { name = "right" }, { name = "reload" } }
end

local function snap(self, pos)
    local s = self:GetClientNumber("snap", 0)
    if s <= 0 then return pos end
    return Vector(math.Round(pos.x / s) * s, math.Round(pos.y / s) * s, math.Round(pos.z / s) * s)
end

local function sendPoints(self)
    local a, b = self.DevKitA, self.DevKitB
    net.Start("devkit_Tool")
    net.WriteString("measure")
    net.WriteBool(a ~= nil)
    if a then net.WriteVector(a) end
    net.WriteBool(b ~= nil)
    if b then net.WriteVector(b) end
    net.Send(self:GetOwner())
end

local function describe(a, b)
    local DK = DEVKIT
    local d = b - a
    return string.format("Distance %s (horizontal %s, height %s)\nOffset %s\nDirection %s",
        DK.Num(d:Length()), DK.Num(d:Length2D()), DK.Num(d.z), DK.Vec(d), DK.Ang(d:Angle()))
end

local function report(self)
    local a, b = self.DevKitA, self.DevKitB
    if not a or not b then return end

    local DK = DEVKIT
    DK.Reply(self:GetOwner(), "[DevKit] Measure A " .. DK.Vec(a) .. "  B " .. DK.Vec(b) .. "\n" .. describe(a, b))
    if DK.Can(self:GetOwner(), "view") then
        DK.Draw.Line(a, b, 15, Color(0, 255, 200))
        DK.Draw.Cross(a, 4, 15)
        DK.Draw.Cross(b, 4, 15)
        DK.Draw.Text((a + b) / 2, DK.Num((b - a):Length()) .. " u", 15)
    end
end

function TOOL:LeftClick(tr)
    if CLIENT then return true end
    self.DevKitA = snap(self, tr.HitPos)
    sendPoints(self)
    report(self)
    return true
end

function TOOL:RightClick(tr)
    if CLIENT then return true end
    self.DevKitB = snap(self, tr.HitPos)
    sendPoints(self)
    report(self)
    return true
end

function TOOL:Reload()
    if CLIENT then
        local S = DEVKIT.ToolState
        if S then S.measureA, S.measureB = nil, nil end
        return true
    end
    self.DevKitA, self.DevKitB = nil, nil
    sendPoints(self)
    return true
end

if CLIENT then
    function TOOL:DrawHUD()
        local DK = DEVKIT
        local S = DK.ToolState
        local a, b = S.measureA, S.measureB
        if not a and not b then
            DK.ToolHUDBox({ "Left click to set point A, right click to set point B" })
            return
        end
        local header
        if a and b then
            header = "A -> B"
        elseif a then
            b = LocalPlayer():GetEyeTrace().HitPos
            header = "A -> crosshair"
        else
            a = LocalPlayer():GetEyeTrace().HitPos
            header = "crosshair -> B"
        end
        DK.ScreenLine(a, b, Color(0, 255, 200))
        local lines = string.Explode("\n", describe(a, b))
        table.insert(lines, 1, header)
        lines[#lines + 1] = "Units: 1 u ≈ 1.905 cm (a player is 72 u tall)"
        DK.ToolHUDBox(lines)
    end
end

function TOOL.BuildCPanel(panel)
    panel:Help("#tool.devkit_measure.desc")
    panel:NumSlider("Snap to grid (0 = off)", "devkit_measure_snap", 0, 64, 0)
end
