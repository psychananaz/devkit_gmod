# DevKit

Developer tools focused on making addons or just debugging things.

Includes a simple Gizmo library that integrates with devkit:

```lua
if not DEVKIT then return end 

-- Debug drawing from either realm. Works in multiplayer and without "developer 1".
DEVKIT.Draw.Line( startPos, endPos, lifetime, color, ignoreZ )
DEVKIT.Draw.Box( pos, mins, maxs, ang, lifetime, color )
DEVKIT.Draw.Sphere( pos, radius, lifetime, color )
DEVKIT.Draw.Text( pos, "text", lifetime, color )
DEVKIT.Draw.Axis( pos, ang, size, lifetime )
DEVKIT.Draw.Cross( pos, size, lifetime, color )
DEVKIT.Draw.Entity( ent, lifetime )
DEVKIT.Draw.Trace( util.TraceLine( ... ), lifetime )

DEVKIT.Dump( tbl )               -- PrintTable as a string, depth- and size-limited
DEVKIT.Format( value )           -- one value as Lua: Vector( 1, 2, 3 ), Angle( ... ), "string"
DEVKIT.Bench( fn, runs )         -- total seconds, seconds per run
DEVKIT.Inspect( ent )            -- all inspector info as a table
DEVKIT.Profiler.Start( seconds, function( rows ) end )
DEVKIT.NetMon.Start() / .Snapshot()
```