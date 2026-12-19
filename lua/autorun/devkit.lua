if SERVER then AddCSLuaFile() end

DEVKIT = DEVKIT or {}
DK = DEVKIT

local DIR = "devkit/"

-- Grouped by realm, not by feature: sv_ and cl_ files grab tables from sh_ files
-- and call DK.Receive / DK.AddTab as they load, so every sh_ file must run first.
local files = {
    -- must load first
    "core/sh_core.lua",
    "core/sv_net.lua",
    -- client AND server
    "luarun/sh_luarun.lua",
    "debugdraw/sh_debugdraw.lua",
    "inspector/sh_inspector.lua",
    "hooks/sh_hooks.lua",
    "netmon/sh_netmon.lua",
    "profiler/sh_profiler.lua",
    "errors/sh_errors.lua",
    -- server
    "luarun/sv_luarun.lua",
    "inspector/sv_inspector.lua",
    "hooks/sv_hooks.lua",
    "netmon/sv_netmon.lua",
    "profiler/sv_profiler.lua",
    "errors/sv_errors.lua",
    "perf/sv_perf.lua",
    "commands/sv_commands.lua",
    -- client
    "ui/cl_skin.lua",
    "ui/cl_menu.lua",
    "luarun/cl_luarun.lua",
    "inspector/cl_inspector.lua",
    "hooks/cl_hooks.lua",
    "netmon/cl_netmon.lua",
    "profiler/cl_profiler.lua",
    "errors/cl_errors.lua",
    "perf/cl_perf.lua",
    "watch/cl_watch.lua",
    "overlays/cl_overlays.lua",
    "toolgun/cl_toolgun.lua",
    "ui/cl_settings.lua",
    "commands/cl_commands.lua",
}

for _, name in ipairs(files) do
    local path = DIR .. name
    local prefix = string.sub(string.GetFileFromFilename(path), 1, 3)

    if prefix == "cl_" then
        if SERVER then AddCSLuaFile(path) else include(path) end
    elseif prefix == "sv_" then
        if SERVER then include(path) end
    elseif prefix == "sh_" then
        if SERVER then AddCSLuaFile(path) end
        include(path)
    else
        ErrorNoHalt("[DevKit] " .. path .. " has no cl_, sv_ or sh_ prefix and was not loaded\n")
    end
end
