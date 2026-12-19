-- Lists every hook in the realm it is called from: rows of { event, id, removable, source }.

local DK = DEVKIT

-- Returns rows of { event, id, removable, source }.
function DK.HookList()
    local rows = {}
    for event, hooks in pairs(hook.GetTable()) do
        for id, fn in pairs(hooks) do
            local name = isstring(id) and id or DK.Format(id, 80)
            rows[#rows + 1] = { tostring(event), name, isstring(id), isfunction(fn) and DK.FuncSource(fn) or "?" }
        end
    end
    table.sort(rows, function(a, b)
        if a[1] ~= b[1] then return a[1] < b[1] end
        return a[2] < b[2]
    end)
    return rows
end

-- Removes a hook that has a string identifier. Returns true if it was removed.
function DK.RemoveHook(event, id)
    local hooks = hook.GetTable()[event]
    if not hooks or hooks[id] == nil then return false end
    hook.Remove(event, id)
    return true
end

-- Lists net receivers in the realm called from: rows of { name, source }.
function DK.NetReceiverList()
    local rows = {}
    for name, fn in pairs(net.Receivers) do
        rows[#rows + 1] = { name, isfunction(fn) and DK.FuncSource(fn) or "?" }
    end
    table.sort(rows, function(a, b) return a[1] < b[1] end)
    return rows
end
