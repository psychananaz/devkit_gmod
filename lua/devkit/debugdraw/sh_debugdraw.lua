-- Debug drawing that works in multiplayer and without "developer 1".
-- Call these from either realm. On the server, shapes are sent to every
-- player who has "view" permission and devkit_draw enabled.
--
--   DEVKIT.Draw.Line( startPos, endPos, lifetime, color, ignoreZ )
--   DEVKIT.Draw.Box( pos, mins, maxs, ang, lifetime, color, ignoreZ )
--   DEVKIT.Draw.Sphere( pos, radius, lifetime, color, ignoreZ )
--   DEVKIT.Draw.Text( pos, text, lifetime, color )
--   DEVKIT.Draw.Axis( pos, ang, size, lifetime )
--   DEVKIT.Draw.Cross( pos, size, lifetime, color, ignoreZ )
--   DEVKIT.Draw.Entity( ent, lifetime, color )   -- bounding box, axes and label
--   DEVKIT.Draw.Trace( traceResult, lifetime )   -- line plus hit marker
--   DEVKIT.Draw.Clear()
--
-- lifetime defaults to 5 seconds, color to yellow, ignoreZ to true (draws through walls).

DK.Draw = DK.Draw or {}
local D = DK.Draw

local LINE, BOX, SPHERE, TEXT, AXIS, CROSS = 1, 2, 3, 4, 5, 6
local DEFAULT_COLOR = Color(255, 210, 0)
local MAX_SHAPES = 4000

D.Active = D.Active or {} -- client: shapes being drawn
D.Queue = D.Queue or {}   -- server: shapes waiting to be sent
D.ClearQueued = false

local function add(shape)
    shape.life = shape.life or 5
    shape.col = shape.col or DEFAULT_COLOR
    if shape.noz == nil then shape.noz = true end

    if CLIENT then
        shape.die = CurTime() + shape.life
        if #D.Active >= MAX_SHAPES then table.remove(D.Active, 1) end
        D.Active[#D.Active + 1] = shape
    else
        if #D.Queue >= MAX_SHAPES then return end
        D.Queue[#D.Queue + 1] = shape
    end
end

function D.Line(a, b, life, col, noz) add({ t = LINE, a = a, b = b, life = life, col = col, noz = noz }) end

function D.Box(pos, mins, maxs, ang, life, col, noz)
    add({
        t = BOX,
        a = pos,
        mins = mins,
        maxs = maxs,
        ang = ang or
            angle_zero,
        life = life,
        col = col,
        noz = noz
    })
end

function D.Sphere(pos, r, life, col, noz) add({ t = SPHERE, a = pos, r = r or 8, life = life, col = col, noz = noz }) end

function D.Text(pos, text, life, col)
    add({
        t = TEXT,
        a = pos,
        text = tostring(text):sub(1, 200),
        life = life,
        col = col or
            color_white
    })
end

function D.Axis(pos, ang, size, life) add({ t = AXIS, a = pos, ang = ang or angle_zero, r = size or 16, life = life }) end

function D.Cross(pos, size, life, col, noz) add({ t = CROSS, a = pos, r = size or 8, life = life, col = col, noz = noz }) end

function D.Entity(ent, life, col)
    if not IsValid(ent) then return end
    D.Box(ent:GetPos(), ent:OBBMins(), ent:OBBMaxs(), ent:GetAngles(), life, col)
    D.Axis(ent:GetPos(), ent:GetAngles(), math.max(ent:BoundingRadius() * 0.5, 8), life)
    D.Text(ent:WorldSpaceCenter(), DK.EntString(ent), life, col)
end

function D.Trace(tr, life)
    if not tr then return end
    D.Line(tr.StartPos, tr.HitPos, life, tr.Hit and Color(255, 80, 80) or Color(80, 255, 80))
    if tr.Hit then
        D.Cross(tr.HitPos, 6, life, Color(255, 80, 80))
        D.Line(tr.HitPos, tr.HitPos + tr.HitNormal * 16, life, Color(80, 160, 255))
    end
end

function D.Clear()
    if CLIENT then
        D.Active = {}
    else
        D.Queue = {}
        D.ClearQueued = true
    end
end

------------------------------------------------------------------------
-- Network format (shared so both sides agree)
------------------------------------------------------------------------

local function writeShape(s)
    net.WriteUInt(s.t, 3)
    net.WriteVector(s.a)
    net.WriteColor(s.col, false)
    net.WriteFloat(s.life)
    net.WriteBool(s.noz)
    if s.t == LINE then
        net.WriteVector(s.b)
    elseif s.t == BOX then
        net.WriteVector(s.mins)
        net.WriteVector(s.maxs)
        net.WriteAngle(s.ang)
    elseif s.t == SPHERE or s.t == CROSS then
        net.WriteFloat(s.r)
    elseif s.t == TEXT then
        net.WriteString(s.text)
    elseif s.t == AXIS then
        net.WriteAngle(s.ang)
        net.WriteFloat(s.r)
    end
end

local function readShape()
    local s = {
        t = net.ReadUInt(3),
        a = net.ReadVector(),
        col = net.ReadColor(false),
        life = net.ReadFloat(),
        noz = net
            .ReadBool()
    }
    if s.t == LINE then
        s.b = net.ReadVector()
    elseif s.t == BOX then
        s.mins, s.maxs, s.ang = net.ReadVector(), net.ReadVector(), net.ReadAngle()
    elseif s.t == SPHERE or s.t == CROSS then
        s.r = net.ReadFloat()
    elseif s.t == TEXT then
        s.text = net.ReadString()
    elseif s.t == AXIS then
        s.ang, s.r = net.ReadAngle(), net.ReadFloat()
    end
    return s
end

if SERVER then
    local BATCH = 120

    hook.Add("Tick", "devkit_DrawFlush", function()
        if #D.Queue == 0 and not D.ClearQueued then return end

        local targets = {}
        for _, ply in ipairs(player.GetHumans()) do
            if DK.Can(ply, "view") and ply:GetInfoNum("devkit_draw", 1) ~= 0 then
                targets[#targets + 1] = ply
            end
        end

        local queue, clear = D.Queue, D.ClearQueued
        D.Queue, D.ClearQueued = {}, false
        if #targets == 0 then return end

        local i = 1
        repeat
            local count = math.min(BATCH, #queue - i + 1)
            net.Start("devkit_Draw")
            net.WriteBool(clear and i == 1)
            net.WriteUInt(count, 8)
            for j = i, i + count - 1 do writeShape(queue[j]) end
            net.Send(targets)
            i = i + count
        until i > #queue
    end)
else
    CreateClientConVar("devkit_draw", "1", true, true, "Show debug shapes sent by the server (DEVKIT.Draw)", 0, 1)

    net.Receive("devkit_Draw", function()
        if net.ReadBool() then D.Active = {} end
        for _ = 1, net.ReadUInt(8) do add(readShape()) end
    end)

    local function line(a, b, col, noz) render.DrawLine(a, b, col, not noz) end

    hook.Add("PostDrawTranslucentRenderables", "devkit_Draw", function(_, skybox, skybox3d)
        if skybox or skybox3d or #D.Active == 0 then return end
        local now = CurTime()

        render.SetColorMaterial()
        for i = #D.Active, 1, -1 do
            local s = D.Active[i]
            if now > s.die then
                table.remove(D.Active, i)
            elseif s.t == LINE then
                line(s.a, s.b, s.col, s.noz)
            elseif s.t == BOX then
                render.DrawWireframeBox(s.a, s.ang, s.mins, s.maxs, s.col, not s.noz)
            elseif s.t == SPHERE then
                render.DrawWireframeSphere(s.a, s.r, 12, 12, s.col, not s.noz)
            elseif s.t == CROSS then
                local r = s.r
                line(s.a - Vector(r, 0, 0), s.a + Vector(r, 0, 0), s.col, s.noz)
                line(s.a - Vector(0, r, 0), s.a + Vector(0, r, 0), s.col, s.noz)
                line(s.a - Vector(0, 0, r), s.a + Vector(0, 0, r), s.col, s.noz)
            elseif s.t == AXIS then
                line(s.a, s.a + s.ang:Forward() * s.r, Color(255, 60, 60), s.noz)
                line(s.a, s.a - s.ang:Right() * s.r, Color(60, 255, 60), s.noz) -- local +Y (left)
                line(s.a, s.a + s.ang:Up() * s.r, Color(60, 120, 255), s.noz)
            end
        end
    end)

    hook.Add("HUDPaint", "devkit_DrawText", function()
        for _, s in ipairs(D.Active) do
            if s.t == TEXT then
                local sc = s.a:ToScreen()
                if sc.visible then
                    draw.SimpleTextOutlined(s.text, "DevKit_Small", sc.x, sc.y, s.col, TEXT_ALIGN_CENTER,
                        TEXT_ALIGN_CENTER, 1, color_black)
                end
            end
        end
    end)

    concommand.Add("devkit_draw_clear", function() D.Clear() end, nil, "Remove all debug shapes on your screen")
end
