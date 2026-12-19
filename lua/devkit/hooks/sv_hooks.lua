-- Server side of the HOOKS TAB.
-- NOT the hooks used by this

local DK = DEVKIT

-- Send the list of hooks and net receivers to the client.
DK.Receive("devkit_HooksReq", "view", 0.5, function(len, ply)
    net.Start("devkit_HookList")
    DK.WriteTable({ hooks = DK.HookList(), receivers = DK.NetReceiverList() })
    net.Send(ply)
end)

DK.Receive("devkit_HookRemove", "edit", 0.05, function(len, ply)
    local event = net.ReadString()
    local id = net.ReadString()
    if event == "" or id == "" then return end
    if DK.RemoveHook(event, id) then
        DK.Log(ply, "removed server hook " .. event .. " / " .. id)
    end
end)

DK.ServerCommand("devkit_hooks_sv", "view", "Print server hooks: devkit_hooks_sv [filter]", function(ply, args, argStr)
    local filter = argStr:lower()
    local lines = {}
    for _, r in ipairs(DK.HookList()) do
        local line = string.format("%-32s %-40s %s", r[1], r[2], r[4])
        if filter == "" or line:lower():find(filter, 1, true) then lines[#lines + 1] = line end
    end
    DK.Reply(ply, table.concat(lines, "\n") .. "\n" .. #lines .. " server hook(s)")
end)

DK.ServerCommand("devkit_hook_remove_sv", "edit", "Remove a server hook: devkit_hook_remove_sv <event> <id>",
    function(ply, args)
        if not args[1] or not args[2] then
            DK.Reply(ply, "Usage: devkit_hook_remove_sv <event> <id>")
            return
        end
        if DK.RemoveHook(args[1], args[2]) then
            DK.Log(ply, "removed server hook " .. args[1] .. " / " .. args[2])
            DK.Reply(ply, "Removed.")
        else
            DK.Reply(ply, "No such hook.")
        end
    end)
