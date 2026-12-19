if SERVER then AddCSLuaFile() end

-- Context menu entry: right-click an entity while holding C -> Copy (DevKit)
-- with a submenu of things to copy as Lua.

properties.Add("devkit_copy", {
    MenuLabel = "Copy (DevKit)",
    MenuIcon = "icon16/page_copy.png",
    Order = 90101,

    Filter = function(self, ent, ply)
        return IsValid(ent) and DEVKIT ~= nil
    end,

    MenuOpen = function(self, option, ent, tr)
        local DK = DEVKIT
        local sub = option:AddSubMenu()
        local function add(label, get)
            sub:AddOption(label, function()
                if IsValid(ent) then DK.CopyText(get()) end
            end)
        end
        add("Class", function() return ent:GetClass() end)
        add("Model", function() return ent:GetModel() or "" end)
        add("Entity index", function() return tostring(ent:EntIndex()) end)
        add("Position", function() return DK.Vec(ent:GetPos()) end)
        add("Angles", function() return DK.Ang(ent:GetAngles()) end)
        add("Position and angles", function() return DK.Vec(ent:GetPos()) .. ", " .. DK.Ang(ent:GetAngles()) end)
        add("Color", function() return DK.Col(ent:GetColor()) end)
        add("Material", function() return ent:GetMaterial() end)
        add("Spawn code", function()
            return string.format(
                "local ent = ents.Create( %q )\nent:SetModel( %q )\nent:SetPos( %s )\nent:SetAngles( %s )\nent:Spawn()",
                ent:GetClass(), ent:GetModel() or "", DK.Vec(ent:GetPos()), DK.Ang(ent:GetAngles()))
        end)
    end,

    Action = function(self, ent) end,
    Receive = function(self, length, ply) end,
})
