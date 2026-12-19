-- Watch list: live values of convars or Lua expressions on your HUD.
--   devkit_watch sv_gravity            a convar
--   devkit_watch =this:GetVelocity()   a client Lua expression (re-run 10 times a second)
--   devkit_unwatch <number|all>
-- Saved between sessions in data/devkit/watches.json.

local DK = DEVKIT

local FILE = "devkit/watches.json"
DK.Watches = DK.Watches or util.JSONToTable(file.Read(FILE, "DATA") or "") or {}

local values = {}
local compiled = {}

local function save()
    file.CreateDir("devkit")
    file.Write(FILE, util.TableToJSON(DK.Watches))
end

function DK.AddWatch(expr)
    expr = expr:Trim()
    if expr == "" then return end
    for _, w in ipairs(DK.Watches) do if w == expr then return end end
    DK.Watches[#DK.Watches + 1] = expr
    save()
end

function DK.RemoveWatch(i)
    if i == "all" then DK.Watches = {} else table.remove(DK.Watches, tonumber(i) or 0) end
    compiled, values = {}, {}
    save()
end

local function evaluate(expr)
    if expr:sub(1, 1) ~= "=" then
        local cv = GetConVar(expr)
        if not cv then return "(no such convar, or not replicated to clients)" end
        return cv:GetString()
    end
    if not DK.CanRunClientLua() then return "(client Lua disabled)" end
    local fn = compiled[expr]
    if fn == nil then
        fn = CompileString("return " .. expr:sub(2), "DevKit watch", false)
        if not isfunction(fn) then fn = false end
        if fn then
            setfenv(fn, setmetatable({}, {
                __index = function(_, k)
                    if k == "me" then return LocalPlayer() end
                    if k == "this" then return LocalPlayer():GetEyeTrace().Entity end
                    if k == "there" then return LocalPlayer():GetEyeTrace().HitPos end
                    if k == "here" then return LocalPlayer():GetPos() end
                    return _G[k]
                end
            }))
        end
        compiled[expr] = fn
    end
    if not fn then return "(syntax error)" end
    local ok, v = pcall(fn)
    if not ok then return "error: " .. tostring(v) end
    return DK.Format(v, 120)
end

local nextEval = 0
hook.Add("HUDPaint", "devkit_Watch", function()
    if #DK.Watches == 0 then return end
    if RealTime() > nextEval then
        nextEval = RealTime() + 0.1
        for i, expr in ipairs(DK.Watches) do values[i] = evaluate(expr) end
    end

    surface.SetFont("DevKit_HUD")
    local lines, w = {}, 200
    for i, expr in ipairs(DK.Watches) do
        local l = i .. ". " .. expr .. " = " .. tostring(values[i] or "")
        lines[i] = l
        w = math.max(w, surface.GetTextSize(l) + 16)
    end
    local lh = 17
    local x, y = ScrW() - w - 10, 10 + (DK.PerfHUDHeight or 0)
    draw.RoundedBox(4, x, y, w, #lines * lh + 10, Color(15, 17, 20, 210))
    for i, l in ipairs(lines) do
        draw.SimpleText(l, "DevKit_HUD", x + 8, y + 5 + (i - 1) * lh, Color(200, 230, 255))
    end
end)

concommand.Add("devkit_watch", function(_, _, _, argStr)
    if argStr == "" then
        for i, w in ipairs(DK.Watches) do print(i .. ". " .. w) end
        return
    end
    DK.AddWatch(argStr)
end, nil, "Watch a convar or Lua expression on the HUD: devkit_watch <convar | =expression>")

concommand.Add("devkit_unwatch", function(_, _, args)
    DK.RemoveWatch(args[1] or "all")
end, nil, "Remove a watch: devkit_unwatch <number | all>")
