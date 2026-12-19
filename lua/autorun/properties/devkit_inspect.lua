if SERVER then AddCSLuaFile() end

-- Context menu entry: right-click an entity while holding C -> Inspect (DevKit).

properties.Add("devkit_inspect", {
    MenuLabel = "Inspect (DevKit)",
    MenuIcon = "icon16/magnifier.png",
    Order = 90100,
    PrependSpacer = true,

    Filter = function(self, ent, ply)
        if ! IsValid(ent) or ! DEVKIT then return false end
        if ! gamemode.Call("CanProperty", ply, "devkit_inspect", ent) then return false end
        return true
    end,

    Action = function(self, ent)
        if DEVKIT and DEVKIT.OpenInspector then DEVKIT.OpenInspector(ent) end
    end,

    Receive = function(self, length, ply) end,
})
