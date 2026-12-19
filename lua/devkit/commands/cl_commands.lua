-- Small client console helpers for writing addons: copy positions,
-- angles and models as Lua, list entities, and receivers for text and
-- reload requests from the server.

local DK = DEVKIT

concommand.Add("devkit_http", function(_, _, args)
    local url = args[1]
    if not url then return end
    print("Fetching URL: " .. url)
    http.Fetch(url, function(body)
        DK.CopyText(body)
        DK.Print("Copied " .. #body .. " bytes from " .. url)
    end, function(err) DK.Warn("HTTP fetch failed: ", err) end)
end, nil, "Fetch a URL and copy its contents to the clipboard")

net.Receive("devkit_Console", function()
    MsgC(color_white, net.ReadString(), "\n")
end)

-- devkit_reload on the server asks clients to re-run a file.
net.Receive("devkit_Reload", function()
    local path = net.ReadString()
    if path:find("..", 1, true) or not path:match("%.lua$") then return end
    if not file.Exists(path, "LUA") then
        DK.Warn("Can't reload ", path, " (not on this client)")
        return
    end
    local ok, err = pcall(include, path)
    if ok then DK.Print("Reloaded ", path) else DK.Warn("Reload of ", path, " failed: ", tostring(err)) end
end)

local function tr() return LocalPlayer():GetEyeTrace() end

concommand.Add("devkit_copy_pos", function()
    DK.CopyText(DK.Vec(tr().HitPos))
end, nil, "Copy where you look as Vector( ... )")

concommand.Add("devkit_copy_mypos", function()
    DK.CopyText(DK.Vec(LocalPlayer():GetPos()) .. ", " .. DK.Ang(LocalPlayer():EyeAngles()))
end, nil, "Copy your own position and eye angles")

concommand.Add("devkit_copy_ang", function()
    DK.CopyText(DK.Ang(LocalPlayer():EyeAngles()))
end, nil, "Copy your eye angles as Angle( ... )")

concommand.Add("devkit_copy_normal", function()
    local t = tr()
    DK.CopyText(DK.Vec(t.HitNormal) .. ", " .. DK.Ang(t.HitNormal:Angle()))
end, nil, "Copy the surface normal you look at, and its angle")

concommand.Add("devkit_copy_ent", function()
    local ent = tr().Entity
    if not IsValid(ent) then
        print("Not looking at an entity.")
        return
    end
    DK.CopyText(string.format("-- %s\n%q\n%s, %s", ent:GetClass(), ent:GetModel() or "", DK.Vec(ent:GetPos()),
        DK.Ang(ent:GetAngles())))
end, nil, "Copy the class, model, position and angles of the entity you look at")

concommand.Add("devkit_copy_model", function()
    local ent = tr().Entity
    if IsValid(ent) then DK.CopyText(ent:GetModel() or "") end
end, nil, "Copy the model path of the entity you look at")

concommand.Add("devkit_copy_material", function()
    local t = tr()
    local ent = t.Entity
    if IsValid(ent) then
        local mats = ent:GetMaterials()
        DK.CopyText(ent:GetMaterial() ~= "" and ent:GetMaterial() or (mats[1] or ""))
    else
        DK.CopyText(t.HitTexture or "")
    end
end, nil, "Copy the material of the entity or surface you look at")

concommand.Add("devkit_find", function(_, _, args)
    local pattern = (args[1] or ""):lower()
    local n = 0
    for _, ent in ipairs(ents.GetAll()) do
        local class = ent:GetClass()
        if pattern == "" or class:lower():find(pattern, 1, true) or (ent:GetModel() or ""):lower():find(pattern, 1, true) then
            print(string.format("%-6d %-30s %-50s %s", ent:EntIndex(), class, ent:GetModel() or "",
                DK.Vec(ent:GetPos())))
            n = n + 1
        end
    end
    print(n .. " entities on your client match (devkit_entlist lists the server's)")
end, nil, "List client-side entities whose class or model contains text: devkit_find [text]")

concommand.Add("devkit_help", function()
    local cmds = {}
    for name in pairs(concommand.GetTable()) do
        if name:sub(1, 7) == "devkit_" then cmds[#cmds + 1] = name end
    end
    table.sort(cmds)
    DK.Print(
        "Client commands (server commands are listed in the README; their help shows with 'help <command>' in the server console):")
    for _, c in ipairs(cmds) do print("  " .. c) end
end, nil, "List DevKit's client console commands")
