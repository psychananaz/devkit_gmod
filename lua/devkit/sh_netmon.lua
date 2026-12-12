-- Net message monitor. While active it counts every net message sent and
-- received in this realm, with bytes and the last sender.
-- DEVKIT.NetMon.Start() / .Stop() / .Reset() / .Snapshot()

local DK = DEVKIT
DK.NetMon = DK.NetMon or { Active = false, Log = false }
local M = DK.NetMon

M.In = M.In or {}
M.Out = M.Out or {}
M.Started = M.Started or 0

local function record( tbl, name, bits, who )
	local s = tbl[ name ]
	if not s then s = { count = 0, bytes = 0, max = 0 } tbl[ name ] = s end
	local bytes = math.ceil( bits / 8 )
	s.count = s.count + 1
	s.bytes = s.bytes + bytes
	if bytes > s.max then s.max = bytes end
	s.last = CurTime()
	if who then s.who = who end
	if M.Log then
		MsgC( DK.Color, "[DevKit net] ", color_white, ( tbl == M.In and "IN  " or "OUT " ), name, "  ", bytes, " bytes", who and ( "  " .. who ) or "", "\n" )
	end
end

-- Originals, kept across reloads so we never wrap twice.
M.Orig = M.Orig or {}
local O = M.Orig

local SENDERS = SERVER and { "Send", "SendOmit", "Broadcast", "SendPVS", "SendPAS" } or { "SendToServer" }

local function install()
	if M.Installed then return end
	M.Installed = true

	O.Incoming = O.Incoming or net.Incoming
	O.Start = O.Start or net.Start
	for _, s in ipairs( SENDERS ) do O[ s ] = O[ s ] or net[ s ] end

	-- Same as the base game's net.Incoming, with a counter added.
	function net.Incoming( len, client )
		local i = net.ReadHeader()
		local name = util.NetworkIDToString( i )
		if not name then return end

		record( M.In, name, len, IsValid( client ) and client:Nick() or nil )

		local func = net.Receivers[ name:lower() ]
		if not func then return end
		len = len - 16
		func( len, client )
	end

	local current
	function net.Start( name, unreliable )
		current = name
		return O.Start( name, unreliable )
	end

	for _, s in ipairs( SENDERS ) do
		local orig = O[ s ]
		net[ s ] = function( ... )
			if current then record( M.Out, current, net.BytesWritten() * 8 ) current = nil end
			return orig( ... )
		end
	end
end

local function uninstall()
	if not M.Installed then return end
	M.Installed = false
	net.Incoming = O.Incoming
	net.Start = O.Start
	for _, s in ipairs( SENDERS ) do net[ s ] = O[ s ] end
end

function M.Start()
	if M.Active then return end
	M.Active = true
	M.Started = CurTime()
	install()
end

function M.Stop()
	M.Active = false
	uninstall()
end

function M.Reset()
	M.In, M.Out = {}, {}
	M.Started = CurTime()
end

-- Rows of { dir, name, count, bytes, max, secondsSinceLast, lastSender }.
function M.Snapshot()
	local rows, now = {}, CurTime()
	for dir, tbl in pairs( { IN = M.In, OUT = M.Out } ) do
		for name, s in pairs( tbl ) do
			rows[ #rows + 1 ] = { dir, name, s.count, s.bytes, s.max, math.Round( now - ( s.last or now ), 1 ), s.who or "" }
		end
	end
	table.sort( rows, function( a, b ) return a[ 4 ] > b[ 4 ] end )
	return rows, M.Active and ( now - M.Started ) or 0
end
