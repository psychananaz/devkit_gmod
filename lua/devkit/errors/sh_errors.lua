-- Lua error log. Collects errors in this realm (and, on the server, errors
-- reported by clients) into a list the Errors tab shows.

local DK = DEVKIT
DK.Errors = DK.Errors or {}
DK.ErrorIndex = DK.ErrorIndex or {}

local MAX = 300

local function formatStack(stack)
    if not istable(stack) then return "" end
    local lines = {}
    for i, f in ipairs(stack) do
        if istable(f) then
            local file = f.File or f.file or f.short_src or f.source or "?"
            local line = f.Line or f.line or f.currentline or "?"
            local fn = f.Function or f["function"] or f.name or ""
            lines[#lines + 1] = string.format("%d. %s - %s:%s", i, tostring(fn), tostring(file), tostring(line))
        else
            lines[#lines + 1] = tostring(f)
        end
    end
    return table.concat(lines, "\n")
end
DK.FormatStack = formatStack

-- Adds an error (or bumps the count of the same one). Returns the entry.
function DK.AddError(realm, err, stack, addon, who)
    err = tostring(err or "?")
    local key = realm .. "|" .. (who or "") .. "|" .. err
    local e = DK.ErrorIndex[key]
    if e then
        e.count = e.count + 1
        e.time = os.time()
        return e, false
    end

    e = {
        realm = realm,
        err = err,
        stack = isstring(stack) and stack or formatStack(stack),
        addon = addon or "",
        who = who or "",
        time = os.time(),
        count = 1,
    }
    DK.ErrorIndex[key] = e
    table.insert(DK.Errors, 1, e)
    if #DK.Errors > MAX then
        local old = table.remove(DK.Errors)
        DK.ErrorIndex[old.realm .. "|" .. old.who .. "|" .. old.err] = nil
    end
    hook.Run("devkit_ErrorAdded", e)
    return e, true
end

function DK.ClearErrors()
    DK.Errors, DK.ErrorIndex = {}, {}
end

hook.Add("OnLuaError", "devkit_Errors", function(err, realm, stack, addon)
    pcall(DK.AddError, SERVER and "server" or "client", err, stack, addon)
end)
