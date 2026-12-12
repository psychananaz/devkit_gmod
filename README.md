# DevKit

Developer tools for making addons, debugging and poking at things in game. Everything has a window, console commands and, where it helps, a toolgun mode.

Open the window with `devkit_menu` (or `devkit_menu <tab>`), the **DevKit** icon in the context menu (hold C), or the buttons in the toolgun panels. Settings also sit under **Utilities > DevKit** in the spawn menu.

## Window tabs
| Tab | What it does |
| --- | --- |
| Lua | Editor that runs code on your client, the server, server + all clients, or all clients. Ctrl+Enter runs. Shows return values and printed output, keeps history, saves named snippets (`data/devkit/snippets.json`) and benchmarks code. |
| Inspector | Everything about one entity from both realms: transform, physics, key values, NW/NW2/NetworkVars, its Lua table, bodygroups, materials, attachments, player/NPC/weapon/vehicle details. Filter, auto-refresh, copy rows, and edit position, angles, color, material, model, skin, bodygroups, health, mass, key values, inputs, freeze, collisions, gravity, or remove it. Double-click a row to load it into the edit box. |
| Hooks | Every hook and net receiver on the client and server with the file and line it was defined at. Right-click removes a hook. |
| Net | Net message monitor for both realms: count, bytes, largest message, bytes/s, last sender. Optional per-message console log. |
| Profiler | Times every hook and net receiver for a few seconds on the client or server and lists the most expensive. |
| Errors | Lua errors from your client, the server and other clients (GMod 2025.05 or newer for those), with stacks and counts. New errors also pop up as short notes on screen. |
| Overlays & settings | Overlay toggles, HUD options, watch list and the current server permission levels. |

## Toolgun modes (DevKit category)
| Tool | Left | Right | Reload |
| --- | --- | --- | --- |
| Inspector | Open the Inspector on what you hit | Copy model, position and angles as Lua | Draw bounds, axes and the trace for 10 s |
| Measure | Set point A | Set point B, print distance, offset and direction | Clear |
| Offset finder | Pick a base entity | Copy the local position/angle of what you hit, relative to the base | Clear base |

The context menu (hold C, right-click an entity) gets **Inspect (DevKit)** and **Copy (DevKit)**, which copies class, model, index, position, angles, color, material or ready-made spawn code.

## Console commands
Client:
| Command | What it does |
| --- | --- |
| `devkit_menu [tab]` | Open the window (tabs: lua, inspect, hooks, net, profiler, errors, settings) |
| `devkit_lua_cl <code>` | Run Lua on your client |
| `devkit_bench_cl <runs> <code>` | Benchmark Lua on your client |
| `devkit_inspect [entindex]` | Inspect an entity (default: what you look at) |
| `devkit_lookat` | Print hit position, normal, texture and entity to the console |
| `devkit_copy_pos` / `_ang` / `_mypos` / `_normal` / `_ent` / `_model` / `_material` | Copy as Lua to the clipboard |
| `devkit_find [text]` | List client entities whose class or model contains the text |
| `devkit_hooks_cl [filter]`, `devkit_hook_remove_cl <event> <id>` | List or remove client hooks |
| `devkit_netmon_cl start\|stop\|reset\|print\|log` | Client net monitor |
| `devkit_profile_cl [seconds]` | Profile client hooks |
| `devkit_errors [count]` | Print collected errors |
| `devkit_watch <convar \| =expression>`, `devkit_unwatch <n\|all>` | HUD watch list |
| `devkit_draw_clear`, `devkit_overlays_off`, `devkit_help` | Clear shapes, turn overlays off, list client commands |

Server (type them in your client console; they run with your permissions):
| Command | Needs | What it does |
| --- | --- | --- |
| `devkit_lua_sv <code>` | lua | Run Lua on the server |
| `devkit_lua_sh <code>` | lua | Run Lua on the server and all clients |
| `devkit_lua_clients <code>` | lua | Run Lua on all clients |
| `devkit_bench_sv <runs> <code>` | lua | Benchmark Lua on the server |
| `devkit_reload <path>` | edit | Re-run a file under `lua/` in the right realms by prefix (autocompletes paths) |
| `devkit_reload_addon <name>` | edit | Re-run `lua/autorun/<name>.lua` |
| `devkit_respawn <class>` | edit | Replace every entity of a class with a fresh one in the same spot |
| `devkit_remove_class <class>` | edit | Remove all of a class (`*` wildcard works) |
| `devkit_goto <entindex>`, `devkit_bring <entindex>` | edit | Teleport to an entity, or move it to where you look |
| `devkit_entlist [class]` | view | List server entities (counts by class when there are many) |
| `devkit_hooks_sv [filter]`, `devkit_hook_remove_sv <event> <id>` | view / edit | List or remove server hooks |
| `devkit_netmon_sv start\|stop\|reset\|print\|log` | edit | Server net monitor |
| `devkit_profile_sv [seconds]` | edit | Profile server hooks |
| `devkit_perf_sv` | view | Tick timing, memory, entity and edict counts |
| `devkit_draw_ent [entindex]`, `devkit_draw_trace`, `devkit_draw_clear_sv` | view | Server-side debug drawing |

Shortcuts inside any Lua you run: `me` (you), `this` (entity you look at), `there` (hit position), `here` (your position), `dk` (the DEVKIT table). A single expression shows its value, so `this:GetModel()` works without `print`.

## Overlays and HUD (client convars)
| ConVar | Shows |
| --- | --- |
| `devkit_ov_trace` | Crosshair info: hit position, normal, distance, texture, surface, entity, local hit position |
| `devkit_ov_bbox`, `devkit_ov_names`, `devkit_ov_velocity` | Boxes, labels and velocity arrows on entities within `devkit_ov_radius` (needs view permission) |
| `devkit_ov_axes`, `devkit_ov_attachments`, `devkit_ov_bones` | Axes, attachments or bones of the entity you look at |
| `devkit_ov_grid`, `devkit_ov_grid_size` | World-aligned grid on the surface you look at |
| `devkit_perf` | FPS, frame time graph, Lua memory, and server tick timing |
| `devkit_draw` | Show server debug shapes (on by default) |
| `devkit_errors_forward`, `devkit_errors_toast` | Receive server errors, and show on-screen notes |

## Using DevKit from your own addons
Everything lives in the `DEVKIT` table, so other addons can use it while it's installed (check `if DEVKIT then` first):

```lua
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

## Permissions
Three replicated server convars decide who can do what. The server console can always do everything, and in singleplayer you are superadmin.

| ConVar | Default | Covers |
| --- | --- | --- |
| `devkit_access_view` | 1 (admins) | Reading server info: inspector server data, hooks, net stats, errors, perf, debug shapes, nearby-entity overlays |
| `devkit_access_edit` | 2 (superadmins) | Editing entities, removing hooks, reloading files, respawning/removing classes, goto/bring, profiling, net monitor control |
| `devkit_lua_enabled` | 1 | Running Lua on the server or other clients (superadmins only, always) |

Levels are 0 everyone, 1 admins, 2 superadmins. Running Lua on your own client follows `sv_allowcslua` unless you are superadmin. Every server-side Lua run, edit, reload and removal is logged to `data/devkit/server_log.txt`.

## Layout
- `lua/autorun/devkit.lua` loads `lua/devkit/` by prefix in a fixed order.
- `lua/devkit/sh_core.lua` holds the global table, permission convars and formatting helpers. `sv_net.lua` registers every net message and the checked receiver each handler uses.
- `sh_*.lua` are the shared libraries (Lua runner, debug draw, inspector, hooks, net monitor, profiler, error log).
- `sv_*.lua` are the server handlers and console commands, `cl_*.lua` are the window tabs, HUDs and client commands.
- `lua/weapons/gmod_tool/stools/devkit_*.lua` are the three toolgun modes.
- `lua/autorun/properties/devkit_*.lua` are the two context menu entries.
- Saved data goes in `data/devkit/` (snippets, watches, server log).
