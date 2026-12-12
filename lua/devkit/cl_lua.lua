-- Lua tab: a small editor that runs code on your client, the server or
-- everyone, with saved snippets, history and a benchmark button.
-- Console: devkit_lua_cl <code>, devkit_bench_cl <iterations> <code>
-- (devkit_lua_sv, devkit_lua_sh, devkit_lua_clients, devkit_bench_sv live on the server).

local DK = DEVKIT

local TARGETS = {
	{ id = "client", label = "Client (you)" },
	{ id = 0, label = "Server" },
	{ id = 1, label = "Shared (server + all clients)" },
	{ id = 2, label = "All clients" },
}

local SNIPPET_FILE = "devkit/snippets.json"
DK.Snippets = DK.Snippets or util.JSONToTable( file.Read( SNIPPET_FILE, "DATA" ) or "" ) or {}
DK.LuaHistory = DK.LuaHistory or {}

local function saveSnippets()
	file.CreateDir( "devkit" )
	file.Write( SNIPPET_FILE, util.TableToJSON( DK.Snippets, true ) )
end

function DK.CanRunClientLua()
	local cv = GetConVar( "sv_allowcslua" )
	return ( cv and cv:GetBool() ) or LocalPlayer():IsSuperAdmin()
end

-- Output goes to the console and, if the tab exists, to its output box.
function DK.LuaOutput( col, header, text )
	MsgC( DK.Color, "[DevKit] ", col, header, "\n" )
	if text ~= "" then MsgC( color_white, text ) if text:sub( -1 ) ~= "\n" then MsgN() end end

	local out = DK.LuaOutBox
	if IsValid( out ) then
		out:InsertColorChange( col.r, col.g, col.b, 255 )
		out:AppendText( header .. "\n" )
		out:InsertColorChange( 230, 230, 230, 255 )
		if text ~= "" then out:AppendText( text .. ( text:sub( -1 ) ~= "\n" and "\n" or "" ) ) end
		out:GotoTextEnd()
	end
end

function DK.RunClientLua( code )
	if not DK.CanRunClientLua() then
		DK.LuaOutput( DK.ColorError, "Client Lua is disabled here (sv_allowcslua 0 and you are not a superadmin)", "" )
		return
	end
	local ok, out = DK.RunLua( code, LocalPlayer(), "DevKit (client)" )
	DK.LuaOutput( ok and DK.ColorOk or DK.ColorError, "[client] " .. ( ok and "ok" or "error" ), out )
end

local function remember( code )
	if DK.LuaHistory[ 1 ] == code then return end
	table.insert( DK.LuaHistory, 1, code )
	if #DK.LuaHistory > 50 then table.remove( DK.LuaHistory ) end
end

function DK.RunLuaTarget( code, target )
	if code:Trim() == "" then return end
	remember( code )
	if target == "client" then
		DK.RunClientLua( code )
		return
	end
	if not DK.Can( LocalPlayer(), "lua" ) then
		DK.LuaOutput( DK.ColorError, "You need to be a superadmin (and devkit_lua_enabled 1) to run Lua on the server or other clients", "" )
		return
	end
	if #code > 60000 then DK.LuaOutput( DK.ColorError, "Code is too long to send (60 KB max)", "" ) return end
	net.Start( "devkit_LuaRun" )
	net.WriteUInt( target, 2 )
	net.WriteString( code )
	net.SendToServer()
end

net.Receive( "devkit_LuaResult", function()
	local ok = net.ReadBool()
	local where = net.ReadString()
	local out = net.ReadString()
	DK.LuaOutput( ok and DK.ColorOk or DK.ColorError, "[" .. where .. "] " .. ( ok and "ok" or "error" ), out )
end )

net.Receive( "devkit_LuaClient", function()
	local code = net.ReadString()
	local from = net.ReadString()
	local ok, out = DK.RunLua( code, LocalPlayer(), "DevKit (from " .. from .. ")" )
	DK.LuaOutput( ok and DK.ColorOk or DK.ColorError, "[client] Lua from " .. from .. ": " .. ( ok and "ok" or "error" ), out )
end )

concommand.Add( "devkit_lua_cl", function( _, _, _, argStr )
	if argStr ~= "" then DK.RunLuaTarget( argStr, "client" ) end
end, nil, "Run Lua on your client: devkit_lua_cl <code>" )

function DK.BenchClient( code, n )
	if not DK.CanRunClientLua() then DK.LuaOutput( DK.ColorError, "Client Lua is disabled here.", "" ) return end
	local ok, out = DK.BenchLua( code, n, LocalPlayer() )
	DK.LuaOutput( ok and DK.ColorOk or DK.ColorError, "[client bench]", out )
end

concommand.Add( "devkit_bench_cl", function( _, _, args, argStr )
	local n = tonumber( args[ 1 ] )
	local code = argStr:gsub( "^%s*%S+%s*", "" )
	if not n or code == "" then print( "Usage: devkit_bench_cl <iterations> <code>" ) return end
	DK.BenchClient( code, n )
end, nil, "Benchmark Lua on your client: devkit_bench_cl <iterations> <code>" )

------------------------------------------------------------------------
-- Tab
------------------------------------------------------------------------

DK.AddTab( "lua", "Lua", "icon16/script_code.png", 10, function( p )
	local target = "client"

	-- Left: snippets
	local side = vgui.Create( "DPanel", p )
	side:Dock( LEFT )
	side:SetWide( 190 )
	side:DockMargin( 0, 0, 4, 0 )
	side:SetPaintBackground( false )

	local snipLabel = vgui.Create( "DLabel", side )
	snipLabel:Dock( TOP )
	snipLabel:SetText( "Snippets (double-click to load)" )
	snipLabel:SetDark( true )

	local snips = vgui.Create( "DListView", side )
	snips:Dock( FILL )
	snips:AddColumn( "Name" )
	snips:SetHideHeaders( true )
	snips:SetMultiSelect( false )

	local function refreshSnips()
		snips:Clear()
		for name in SortedPairs( DK.Snippets ) do snips:AddLine( name ) end
	end
	refreshSnips()

	-- Right: editor + output
	local main = vgui.Create( "DPanel", p )
	main:Dock( FILL )
	main:SetPaintBackground( false )

	local bar = DK.Toolbar( main )

	local editor = vgui.Create( "DTextEntry", main )
	editor:Dock( TOP )
	editor:SetTall( 260 )
	editor:SetMultiline( true )
	editor:SetFont( "DevKit_Mono" )
	editor:SetTabbingDisabled( true )
	editor:SetPlaceholderText( "Lua here. Ctrl+Enter runs it.  Shortcuts: me, this (entity you look at), there (hit position), here, dk\ne.g.  this:GetModel()   or   for _, e in ipairs( ents.FindByClass( \"prop_*\" ) ) do print( e ) end" )
	editor:SetValue( DK.LuaDraft or "" )
	editor.OnChange = function( s ) DK.LuaDraft = s:GetValue() end

	local function run() DK.RunLuaTarget( editor:GetValue(), target ) end

	local baseKey = editor.OnKeyCodeTyped
	editor.OnKeyCodeTyped = function( s, code )
		if code == KEY_TAB then
			local pos = s:GetCaretPos()
			local text = s:GetValue()
			s:SetText( text:sub( 1, pos ) .. "\t" .. text:sub( pos + 1 ) )
			s:SetCaretPos( pos + 1 )
			DK.LuaDraft = s:GetValue()
			return true
		end
		if ( code == KEY_ENTER or code == KEY_PAD_ENTER ) and ( input.IsKeyDown( KEY_LCONTROL ) or input.IsKeyDown( KEY_RCONTROL ) ) then
			run()
			return true
		end
		return baseKey( s, code )
	end

	local split = vgui.Create( "DVerticalDivider", main )
	split:Dock( FILL )

	local out = vgui.Create( "RichText", main )
	out:SetVerticalScrollbarEnabled( true )
	out.PerformLayout = function( s ) s:SetFontInternal( "DevKit_Mono" ) s:SetBGColor( Color( 25, 27, 31 ) ) end
	DK.LuaOutBox = out

	-- The divider lets you drag the editor/output split.
	editor:SetParent( split )
	split:SetTop( editor )
	split:SetBottom( out )
	split:SetTopHeight( 260 )
	split:SetTopMin( 60 )
	split:SetBottomMin( 60 )
	editor:Dock( NODOCK )

	-- Toolbar
	DK.Button( bar, "Run", "icon16/control_play_blue.png", run, 70 )

	local combo = vgui.Create( "DComboBox", bar )
	combo:Dock( LEFT )
	combo:SetWide( 200 )
	combo:DockMargin( 0, 0, 4, 0 )
	for i, t in ipairs( TARGETS ) do combo:AddChoice( t.label, t.id, i == 1 ) end
	combo.OnSelect = function( _, _, _, data ) target = data end

	DK.Button( bar, "Bench", "icon16/time.png", function()
		Derma_StringRequest( "Benchmark", "How many runs? (runs on the selected target: client or server)", "10000", function( txt )
			local n = math.Clamp( math.floor( tonumber( txt ) or 0 ), 1, 10000000 )
			local code = editor:GetValue()
			if code:Trim() == "" then return end
			if target == "client" then
				DK.BenchClient( code, n )
			else
				DK.RunLuaTarget( "print( select( 2, dk.BenchLua( " .. string.format( "%q", code ) .. ", " .. n .. ", me ) ) )", 0 )
			end
		end )
	end, 76 )

	DK.Button( bar, "History", "icon16/clock.png", function()
		local m = DermaMenu()
		if #DK.LuaHistory == 0 then m:AddOption( "(nothing run yet)" ) end
		for _, code in ipairs( DK.LuaHistory ) do
			local label = code:gsub( "%s+", " " ):sub( 1, 70 )
			m:AddOption( label, function() editor:SetValue( code ) DK.LuaDraft = code end )
		end
		m:Open()
	end, 80 )

	DK.Button( bar, "Save", "icon16/disk.png", function()
		Derma_StringRequest( "Save snippet", "Name:", "", function( name )
			name = name:Trim()
			if name == "" then return end
			DK.Snippets[ name ] = editor:GetValue()
			saveSnippets()
			refreshSnips()
		end )
	end, 66 )

	DK.Button( bar, "Clear output", "icon16/page_white.png", function() out:SetText( "" ) end, 100 )

	snips.DoDoubleClick = function( _, _, line )
		local code = DK.Snippets[ line:GetColumnText( 1 ) ]
		if code then editor:SetValue( code ) DK.LuaDraft = code end
	end
	snips.OnRowRightClick = function( _, _, line )
		local name = line:GetColumnText( 1 )
		local m = DermaMenu()
		m:AddOption( "Load", function() editor:SetValue( DK.Snippets[ name ] or "" ) end ):SetIcon( "icon16/folder_page.png" )
		m:AddOption( "Run on client", function() DK.RunLuaTarget( DK.Snippets[ name ] or "", "client" ) end ):SetIcon( "icon16/control_play.png" )
		m:AddOption( "Run on server", function() DK.RunLuaTarget( DK.Snippets[ name ] or "", 0 ) end ):SetIcon( "icon16/server.png" )
		m:AddOption( "Copy", function() SetClipboardText( DK.Snippets[ name ] or "" ) end ):SetIcon( "icon16/page_copy.png" )
		m:AddOption( "Delete", function()
			DK.Snippets[ name ] = nil
			saveSnippets()
			refreshSnips()
		end ):SetIcon( "icon16/delete.png" )
		m:Open()
	end
end )
