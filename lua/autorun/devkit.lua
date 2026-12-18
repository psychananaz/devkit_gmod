if SERVER then AddCSLuaFile() end

local DIR = "devkit/"


// required for load order
local files = {
    -- must load first
	"sh_core.lua",
	"sv_net.lua",
	-- client AND server
	"sh_luarun.lua",
	"sh_debugdraw.lua",
	"sh_inspect.lua",
	"sh_hooks.lua",
	"sh_netmon.lua",
	"sh_profiler.lua",
	"sh_errors.lua",
	-- server
	"sv_lua.lua",
	"sv_inspect.lua",
	"sv_hooks.lua",
	"sv_netmon.lua",
	"sv_profiler.lua",
	"sv_errors.lua",
	"sv_perf.lua",
	"sv_commands.lua",
	-- client
	"cl_skin.lua",
	"cl_menu.lua",
	"cl_lua.lua",
	"cl_inspect.lua",
	"cl_hooks.lua",
	"cl_netmon.lua",
	"cl_profiler.lua",
	"cl_errors.lua",
	"cl_perf.lua",
	"cl_watch.lua",
	"cl_overlays.lua",
	"cl_tools.lua",
	"cl_settings.lua",
	"cl_commands.lua",
}

for _, name in ipairs( files ) do
	local path = DIR .. name
	local prefix = string.sub( name, 1, 3 )

	if prefix == "cl_" then
		if SERVER then AddCSLuaFile( path ) else include( path ) end
	elseif prefix == "sv_" then
		if SERVER then include( path ) end
	elseif prefix == "sh_" then
		if SERVER then AddCSLuaFile( path ) end
		include( path )
	else
		ErrorNoHalt( "[DevKit] " .. path .. " has no cl_, sv_ or sh_ prefix and was not loaded\n" )
	end
end
