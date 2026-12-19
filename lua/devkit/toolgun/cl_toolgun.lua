-- Client side of the DevKit toolgun modes (lua/weapons/gmod_tool/stools/devkit_*.lua).
-- The server runs the clicks and sends the results here, which also works
-- in singleplayer where tool clicks never run on the client.

local DK = DEVKIT

DK.ToolState = DK.ToolState or {}
local S = DK.ToolState

function DK.CopyText(text, note)
    SetClipboardText(text)
    MsgC(DK.Color, "[DevKit] ", color_white, "Copied: ", text, "\n")
    notification.AddLegacy(note or ("Copied: " .. text:gsub("\n", " "):sub(1, 80)), NOTIFY_GENERIC, 3)
    surface.PlaySound("buttons/button14.wav")
end

local handlers = {
    inspect = function()
        DK.OpenInspector(net.ReadEntity())
    end,
    copy = function()
        DK.CopyText(net.ReadString())
    end,
    measure = function()
        S.measureA = net.ReadBool() and net.ReadVector() or nil
        S.measureB = net.ReadBool() and net.ReadVector() or nil
    end,
    offset = function()
        S.offsetBase = net.ReadEntity()
        if not IsValid(S.offsetBase) then S.offsetBase = nil end
    end,
}

net.Receive("devkit_Tool", function()
    local fn = handlers[net.ReadString()]
    if fn then fn() end
end)

-- Small text box helper for tool HUDs.
function DK.ToolHUDBox(lines, x, y)
    surface.SetFont("DevKit_HUD")
    local w = 0
    for _, l in ipairs(lines) do w = math.max(w, surface.GetTextSize(l)) end
    x = x or ScrW() / 2 + 24
    y = y or ScrH() / 2 + 24
    draw.RoundedBox(4, x, y, w + 16, #lines * 17 + 10, Color(15, 17, 20, 210))
    for i, l in ipairs(lines) do
        draw.SimpleText(l, "DevKit_HUD", x + 8, y + 5 + (i - 1) * 17, color_white)
    end
end

-- Draws a 2D line between two world points (used by the tool HUDs).
function DK.ScreenLine(a, b, col)
    local sa, sb = a:ToScreen(), b:ToScreen()
    if not sa.visible and not sb.visible then return end
    surface.SetDrawColor(col or color_white)
    surface.DrawLine(sa.x, sa.y, sb.x, sb.y)
end
