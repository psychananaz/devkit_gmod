-- Errors tab and error toasts. Collects Lua errors from your client, the
-- server and (on GMod builds with OnClientLuaError) other clients.

CreateClientConVar("devkit_errors_forward", "1", true, true, "Receive server-side Lua errors (needs view permission)", 0,
    1)
local cvToast = CreateClientConVar("devkit_errors_toast", "1", true, false,
    "Show a short on-screen note for new Lua errors", 0, 1)

local toasts = {}

hook.Add("devkit_ErrorAdded", "devkit_Toast", function(e)
    if cvToast:GetBool() then
        table.insert(toasts, 1,
            {
                text = "[" ..
                    e.realm .. (e.who ~= "" and (" " .. e.who) or "") .. "] " .. e.err:gsub("\n.*", ""):sub(1, 160),
                die =
                    RealTime() + 6
            })
        if #toasts > 5 then table.remove(toasts) end
    end
    if DK.RefreshErrors then DK.RefreshErrors() end
end)

net.Receive("devkit_Errors", function()
    local backlog = net.ReadBool()
    local rows = DK.ReadTable()
    -- Oldest first so the newest ends up on top.
    for i = #rows, 1, -1 do
        local r = rows[i]
        local e, isNew = DK.AddError(r[1], r[2], r[3], r[4], r[5] ~= "" and r[5] or nil)
        if backlog and isNew then e.count, e.time = r[7] or 1, r[6] or e.time end
    end
    if DK.RefreshErrors then DK.RefreshErrors() end
end)

hook.Add("HUDPaint", "devkit_ErrorToasts", function()
    if #toasts == 0 then return end
    local now, y = RealTime(), ScrH() * 0.62
    for i = #toasts, 1, -1 do
        local t = toasts[i]
        if now > t.die then
            table.remove(toasts, i)
        else
            local a = math.Clamp((t.die - now) * 255, 0, 230)
            surface.SetFont("DevKit_Small")
            local w, h = surface.GetTextSize(t.text)
            draw.RoundedBox(4, 10, y, w + 16, h + 8, Color(60, 10, 10, a))
            draw.SimpleText(t.text, "DevKit_Small", 18, y + 4, Color(255, 170, 170, a))
            y = y + h + 12
        end
    end
end)

concommand.Add("devkit_errors", function(_, _, args)
    local n = tonumber(args[1]) or 10
    for i = math.min(n, #DK.Errors), 1, -1 do
        local e = DK.Errors[i]
        MsgC(DK.ColorError, "[" .. e.realm .. (e.who ~= "" and " " .. e.who or "") .. "] x" .. e.count .. " ",
            color_white, e.err, "\n")
    end
end, nil, "Print the most recent Lua errors DevKit collected: devkit_errors [count]")

DK.AddTab("errors", "Errors", "icon16/error.png", 60, function(p)
    local filter = ""

    local bar = DK.Toolbar(p)
    DK.Button(bar, "Fetch server errors", "icon16/server_go.png", function()
        if not DK.Can(LocalPlayer(), "view") then return end
        net.Start("devkit_ErrorsReq")
        net.SendToServer()
    end, 140)
    DK.Button(bar, "Clear", "icon16/bin.png", function()
        DK.ClearErrors()
        DK.RefreshErrors()
    end, 64)

    local toast = vgui.Create("DCheckBoxLabel", bar)
    toast:Dock(LEFT)
    toast:SetText("On-screen notes")
    toast:SetConVar("devkit_errors_toast")
    toast:SetDark(true)
    toast:SizeToContents()
    toast:DockMargin(6, 5, 8, 0)

    DK.FilterBox(bar, "Filter errors…", function(v)
        filter = v
        DK.RefreshErrors()
    end)

    local detail = vgui.Create("DTextEntry", p)
    detail:Dock(BOTTOM)
    detail:SetTall(150)
    detail:SetMultiline(true)
    detail:SetFont("DevKit_Mono")
    detail:SetEditable(true)
    detail:DockMargin(0, 4, 0, 0)

    local lv = DK.List(p,
        { { "Time", 64 }, { "Realm", 54 }, { "Player", 110 }, { "Count", 50 }, { "Addon", 110 }, { "Error" } })
    lv.OnRowSelected = function(_, _, line)
        local e = line.Entry
        detail:SetValue(e.err .. "\n\n" .. (e.stack ~= "" and e.stack or "(no stack)"))
    end

    function DK.RefreshErrors()
        if not IsValid(lv) then return end
        lv:Clear()
        for _, e in ipairs(DK.Errors) do
            if DK.Matches(filter, e.err, e.realm, e.who, e.addon) then
                local line = lv:AddLine(os.date("%H:%M:%S", e.time), e.realm, e.who, e.count, e.addon,
                    (e.err:gsub("\n.*", "")))
                line.Entry = e
            end
        end
    end

    DK.RefreshErrors()
end)
