-- Server side of the Errors tab: forwards server errors (and errors other
-- clients report) to players who can view them.

local DK = DEVKIT

local pending = {}

local function wantsErrors(ply)
    return DK.Can(ply, "view") and ply:GetInfoNum("devkit_errors_forward", 1) ~= 0
end

local function toRow(e)
    return { e.realm, e.err, e.stack, e.addon, e.who, e.time, e.count }
end

hook.Add("devkit_ErrorAdded", "devkit_ForwardErrors", function(e)
    if #pending < 50 then pending[#pending + 1] = e end
end)

-- Client errors reported to the server (GMod 2025.05.16 and later).
-- The arguments are picked out by type so this keeps working if their order changes.
hook.Add("OnClientLuaError", "devkit_ClientErrors", function(...)
    local err, ply, stack, addon
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if isentity(v) and IsValid(v) and v:IsPlayer() then
            ply = v
        elseif istable(v) and not stack then
            stack = v
        elseif isstring(v) then
            if not err then err = v elseif stack then addon = addon or v end
        end
    end
    pcall(DK.AddError, "client", err, stack, addon, IsValid(ply) and ply:Nick() or "?")
end)

timer.Create("devkit_ForwardErrors", 0.5, 0, function()
    if #pending == 0 then return end
    local rows = {}
    for i, e in ipairs(pending) do rows[i] = toRow(e) end
    pending = {}

    for _, ply in ipairs(player.GetHumans()) do
        if wantsErrors(ply) then
            local mine = {}
            for _, r in ipairs(rows) do
                if r[5] ~= ply:Nick() then mine[#mine + 1] = r end -- they already have their own
            end
            if #mine > 0 then
                net.Start("devkit_Errors")
                net.WriteBool(false)
                DK.WriteTable(mine)
                net.Send(ply)
            end
        end
    end
end)

DK.Receive("devkit_ErrorsReq", "view", 1, function(len, ply)
    local rows = {}
    for i = 1, math.min(#DK.Errors, 100) do rows[i] = toRow(DK.Errors[i]) end
    net.Start("devkit_Errors")
    net.WriteBool(true)
    DK.WriteTable(rows)
    net.Send(ply)
end)
