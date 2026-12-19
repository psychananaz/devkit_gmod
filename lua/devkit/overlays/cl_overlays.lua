-- Visual debug overlays, each toggled by a client convar (also in the
-- Overlays tab and Utilities > DevKit):
--   devkit_ov_trace        crosshair info: hit position, normal, texture, entity
--   devkit_ov_bbox         bounding boxes of nearby entities
--   devkit_ov_names        class and index labels on nearby entities
--   devkit_ov_velocity     velocity arrows on nearby moving entities
--   devkit_ov_axes         local axes of the entity you look at
--   devkit_ov_attachments  attachment points of the entity you look at
--   devkit_ov_bones        bones of the entity you look at
--   devkit_ov_grid         grid on the surface you look at (devkit_ov_grid_size units)
--   devkit_ov_radius       range for the "nearby" overlays
-- Overlays that show entities through walls need "view" permission.

local DK = DEVKIT

DK.Overlays = {
    { "devkit_ov_trace",       "Crosshair trace info" },
    { "devkit_ov_bbox",        "Bounding boxes (nearby)" },
    { "devkit_ov_names",       "Class / index labels (nearby)" },
    { "devkit_ov_velocity",    "Velocity arrows (nearby)" },
    { "devkit_ov_axes",        "Axes of the entity you look at" },
    { "devkit_ov_attachments", "Attachments of the entity you look at" },
    { "devkit_ov_bones",       "Bones of the entity you look at" },
    { "devkit_ov_grid",        "Grid on the surface you look at" },
}

local cv = {}
for _, o in ipairs(DK.Overlays) do
    cv[o[1]] = CreateClientConVar(o[1], "0", true, false, o[2], 0, 1)
end
local cvRadius = CreateClientConVar("devkit_ov_radius", "1024", true, false, "Range of the nearby-entity overlays", 64,
    16384)
local cvGrid = CreateClientConVar("devkit_ov_grid_size", "16", true, false, "Grid overlay spacing in units", 1, 512)

local function on(name) return cv[name]:GetBool() end

local function nearby()
    local out = {}
    local me = LocalPlayer()
    for _, ent in ipairs(ents.FindInSphere(me:GetPos(), cvRadius:GetFloat())) do
        if ent ~= me and IsValid(ent) and not ent:IsDormant() and ent:GetOwner() ~= me
            and ent ~= me:GetViewModel() and ent:GetClass() ~= "gmod_hands" then
            out[#out + 1] = ent
            if #out >= 250 then break end
        end
    end
    return out
end

local COL_BOX = Color(255, 200, 0)
local COL_VEL = Color(0, 255, 255)
local COL_BONE = Color(255, 120, 255)

hook.Add("PostDrawTranslucentRenderables", "devkit_Overlays", function(_, skybox, skybox3d)
    if skybox or skybox3d then return end
    local canView = DK.Can(LocalPlayer(), "view")

    if canView and (on("devkit_ov_bbox") or on("devkit_ov_velocity")) then
        for _, ent in ipairs(nearby()) do
            if on("devkit_ov_bbox") then
                render.DrawWireframeBox(ent:GetPos(), ent:GetAngles(), ent:OBBMins(), ent:OBBMaxs(), COL_BOX, false)
            end
            if on("devkit_ov_velocity") then
                local v = ent:GetVelocity()
                if v:LengthSqr() > 1 then
                    local c = ent:WorldSpaceCenter()
                    render.DrawLine(c, c + v * 0.25, COL_VEL, false)
                end
            end
        end
    end

    local tr = LocalPlayer():GetEyeTrace()
    local ent = tr.Entity

    if IsValid(ent) then
        if on("devkit_ov_axes") then
            local pos, ang, s = ent:GetPos(), ent:GetAngles(), math.max(ent:BoundingRadius() * 0.6, 12)
            render.DrawLine(pos, pos + ang:Forward() * s, Color(255, 60, 60), false)
            render.DrawLine(pos, pos - ang:Right() * s, Color(60, 255, 60), false)
            render.DrawLine(pos, pos + ang:Up() * s, Color(60, 120, 255), false)
        end
        if on("devkit_ov_attachments") then
            for _, att in ipairs(ent:GetAttachments() or {}) do
                local a = ent:GetAttachment(att.id)
                if a then
                    render.DrawLine(a.Pos, a.Pos + a.Ang:Forward() * 6, Color(255, 60, 60), false)
                    render.DrawLine(a.Pos, a.Pos - a.Ang:Right() * 6, Color(60, 255, 60), false)
                    render.DrawLine(a.Pos, a.Pos + a.Ang:Up() * 6, Color(60, 120, 255), false)
                end
            end
        end
        if on("devkit_ov_bones") then
            ent:SetupBones()
            for i = 0, ent:GetBoneCount() - 1 do
                local parent = ent:GetBoneParent(i)
                local pos = ent:GetBonePosition(i)
                if pos and parent >= 0 then
                    local ppos = ent:GetBonePosition(parent)
                    if ppos then render.DrawLine(pos, ppos, COL_BONE, false) end
                end
            end
        end
    end

    if on("devkit_ov_grid") and tr.Hit then
        local size = cvGrid:GetFloat()
        local n = tr.HitNormal
        local u = math.abs(n.z) > 0.9 and Vector(1, 0, 0) or Vector(0, 0, 1)
        u = (u - n * u:Dot(n)):GetNormalized()
        local v = n:Cross(u)
        -- Snap the grid origin to world multiples of the spacing.
        local origin = tr.HitPos + n * 0.5
        local ou, ov = math.Round(origin:Dot(u) / size) * size, math.Round(origin:Dot(v) / size) * size
        local base = origin - u * (origin:Dot(u) - ou) - v * (origin:Dot(v) - ov)
        local cells = 8
        local col = Color(255, 255, 255, 70)
        for i = -cells, cells do
            render.DrawLine(base + u * i * size - v * cells * size, base + u * i * size + v * cells * size, col, true)
            render.DrawLine(base + v * i * size - u * cells * size, base + v * i * size + u * cells * size, col, true)
        end
        render.DrawLine(tr.HitPos, tr.HitPos + n * 12, Color(80, 160, 255), false)
    end
end)

local function label(text, pos, col)
    local sc = pos:ToScreen()
    if sc.visible then
        draw.SimpleTextOutlined(text, "DevKit_Small", sc.x, sc.y, col or color_white, TEXT_ALIGN_CENTER,
            TEXT_ALIGN_CENTER, 1, color_black)
    end
end

hook.Add("HUDPaint", "devkit_OverlayText", function()
    if on("devkit_ov_names") and DK.Can(LocalPlayer(), "view") then
        for _, ent in ipairs(nearby()) do
            label("[" .. ent:EntIndex() .. "] " .. ent:GetClass(), ent:WorldSpaceCenter(), COL_BOX)
        end
    end

    local tr = LocalPlayer():GetEyeTrace()
    local ent = tr.Entity

    if IsValid(ent) and on("devkit_ov_attachments") then
        for _, att in ipairs(ent:GetAttachments() or {}) do
            local a = ent:GetAttachment(att.id)
            if a then label(att.id .. " " .. att.name, a.Pos, Color(255, 220, 120)) end
        end
    end

    if IsValid(ent) and on("devkit_ov_bones") then
        for i = 0, ent:GetBoneCount() - 1 do
            local pos = ent:GetBonePosition(i)
            if pos then label(ent:GetBoneName(i), pos, COL_BONE) end
        end
    end

    if on("devkit_ov_trace") then
        local lines = {
            "Hit " .. DK.Vec(tr.HitPos),
            "Normal " .. DK.Vec(tr.HitNormal) .. "   dist " .. DK.Num(tr.StartPos:Distance(tr.HitPos)),
            "Texture " ..
            tostring(tr.HitTexture) .. "   surface " .. tostring(util.GetSurfacePropName(tr.SurfaceProps)),
        }
        if IsValid(ent) or tr.HitWorld then
            lines[#lines + 1] = "Entity " ..
                DK.EntString(ent) .. (IsValid(ent) and ("   " .. tostring(ent:GetModel())) or "")
            if IsValid(ent) then
                lines[#lines + 1] = "Pos " .. DK.Vec(ent:GetPos()) .. "   Ang " .. DK.Ang(ent:GetAngles())
                lines[#lines + 1] = "Local hit " .. DK.Vec(ent:WorldToLocal(tr.HitPos))
            end
        end
        surface.SetFont("DevKit_HUD")
        local w = 0
        for _, l in ipairs(lines) do w = math.max(w, surface.GetTextSize(l)) end
        local x, y = ScrW() / 2 - w / 2 - 8, ScrH() / 2 + 40
        draw.RoundedBox(4, x, y, w + 16, #lines * 17 + 10, Color(15, 17, 20, 200))
        for i, l in ipairs(lines) do
            draw.SimpleText(l, "DevKit_HUD", x + 8, y + 5 + (i - 1) * 17, color_white)
        end
    end
end)

concommand.Add("devkit_overlays_off", function()
    for _, o in ipairs(DK.Overlays) do RunConsoleCommand(o[1], "0") end
end, nil, "Turn every DevKit overlay off")
