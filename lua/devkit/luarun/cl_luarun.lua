local DK = DEVKIT

local TARGETS = {
    { id = "client", label = "Client (you)" },
    { id = 0,        label = "Server" },
    { id = 1,        label = "Shared (server + all clients)" },
    { id = 2,        label = "All clients" },
}

local SNIPPET_FILE = "devkit/snippets.json"
DK.Snippets = DK.Snippets or util.JSONToTable(file.Read(SNIPPET_FILE, "DATA") or "") or {}
DK.LuaHistory = DK.LuaHistory or {}
DK.LuaDraft = DK.LuaDraft or ""

local function saveSnippets()
    file.CreateDir("devkit")
    file.Write(SNIPPET_FILE, util.TableToJSON(DK.Snippets, true))
end

function DK.CanRunClientLua()
    local cv = GetConVar("sv_allowcslua")
    return (cv and cv:GetBool()) or LocalPlayer():IsSuperAdmin()
end

function DK.LuaOutput(col, header, text)
    MsgC(DK.Color, "[DevKit] ", col, header, "\n")
    if text ~= "" then
        MsgC(color_white, text)
        if text:sub(-1) ~= "\n" then MsgN() end
    end

    local out = DK.LuaOutBox
    if IsValid(out) then
        out:InsertColorChange(col.r, col.g, col.b, 255)
        out:AppendText(header .. "\n")
        out:InsertColorChange(230, 230, 230, 255)
        if text ~= "" then out:AppendText(text .. (text:sub(-1) ~= "\n" and "\n" or "")) end
        out:GotoTextEnd()
    end
end

function DK.RunClientLua(code)
    if not DK.CanRunClientLua() then
        DK.LuaOutput(DK.ColorError, "Client Lua is disabled here (sv_allowcslua 0 and you are not a superadmin)", "")
        return
    end
    local ok, out = DK.RunLua(code, LocalPlayer(), "DevKit (client)")
    DK.LuaOutput(ok and DK.ColorOk or DK.ColorError, "[client] " .. (ok and "ok" or "error"), out)
end

local function remember(code)
    if DK.LuaHistory[1] == code then return end
    table.insert(DK.LuaHistory, 1, code)
    if #DK.LuaHistory > 50 then table.remove(DK.LuaHistory) end
end

function DK.RunLuaTarget(code, target, noHistory)
    if code:Trim() == "" then return end
    if not noHistory then remember(code) end
    if target == "client" then
        DK.RunClientLua(code)
        return
    end
    if not DK.Can(LocalPlayer(), "lua") then
        DK.LuaOutput(DK.ColorError,
            "You need to be a superadmin (and devkit_lua_enabled 1) to run Lua on the server or other clients", "")
        return
    end
    if #code > 60000 then
        DK.LuaOutput(DK.ColorError, "Code is too long to send (60 KB max)", "")
        return
    end
    net.Start("devkit_LuaRun")
    net.WriteUInt(target, 2)
    net.WriteString(code)
    net.SendToServer()
end

net.Receive("devkit_LuaResult", function()
    local ok = net.ReadBool()
    local where = net.ReadString()
    local out = net.ReadString()
    DK.LuaOutput(ok and DK.ColorOk or DK.ColorError, "[" .. where .. "] " .. (ok and "ok" or "error"), out)
end)

net.Receive("devkit_LuaClient", function()
    local code = net.ReadString()
    local from = net.ReadString()
    local ok, out = DK.RunLua(code, LocalPlayer(), "DevKit (from " .. from .. ")")
    DK.LuaOutput(ok and DK.ColorOk or DK.ColorError, "[client] Lua from " .. from .. ": " .. (ok and "ok" or "error"),
        out)
end)

concommand.Add("devkit_lua_cl", function(_, _, _, argStr)
    if argStr ~= "" then DK.RunLuaTarget(argStr, "client") end
end, nil, "Run Lua on your client: devkit_lua_cl <code>")

function DK.BenchClient(code, n)
    if not DK.CanRunClientLua() then
        DK.LuaOutput(DK.ColorError, "Client Lua is disabled here.", "")
        return
    end
    local ok, out = DK.BenchLua(code, n, LocalPlayer())
    DK.LuaOutput(ok and DK.ColorOk or DK.ColorError, "[client bench]", out)
end

concommand.Add("devkit_bench_cl", function(_, _, args, argStr)
    local n = tonumber(args[1])
    local code = argStr:gsub("^%s*%S+%s*", "")
    if not n or code == "" then
        print("Usage: devkit_bench_cl <iterations> <code>")
        return
    end
    DK.BenchClient(code, n)
end, nil, "Benchmark Lua on your client: devkit_bench_cl <iterations> <code>")

DK.AddTab("lua", "Lua", "icon16/script_code.png", 10, function(p)
    local target = "client"
    local currentCode = DK.LuaDraft
    local editorReady = false

    local side = vgui.Create("DPanel", p)
    side:Dock(LEFT)
    side:SetWide(190)
    side:DockMargin(0, 0, 4, 0)
    side:SetPaintBackground(false)

    local snipLabel = vgui.Create("DLabel", side)
    snipLabel:Dock(TOP)
    snipLabel:SetText("Snippets (double-click to load)")
    snipLabel:SetDark(true)

    local snips = vgui.Create("DListView", side)
    snips:Dock(FILL)
    snips:AddColumn("Name")
    snips:SetHideHeaders(true)
    snips:SetMultiSelect(false)

    local function refreshSnips()
        snips:Clear()
        for name in SortedPairs(DK.Snippets) do snips:AddLine(name) end
    end
    refreshSnips()

    local main = vgui.Create("DPanel", p)
    main:Dock(FILL)
    main:SetPaintBackground(false)

    local bar = DK.Toolbar(main)

    local split = vgui.Create("DVerticalDivider", main)
    split:Dock(FILL)

    local editor = vgui.Create("DHTML", split)
    local out = vgui.Create("RichText", split)
    out:SetVerticalScrollbarEnabled(true)
    out.PerformLayout = function(s)
        s:SetFontInternal("DevKit_Mono")
        s:SetBGColor(DK.Theme.Input)
    end
    DK.LuaOutBox = out

    split:SetTop(editor)
    split:SetBottom(out)
    split:SetTopHeight(260)
    split:SetTopMin(60)
    split:SetBottomMin(60)

    local function setEditorCode(code)
        currentCode = code
        DK.LuaDraft = code
        if editorReady then
            editor:QueueJavascript("gmodinterface.SetCode(" .. util.TableToJSON({ code }) .. "[0]);")
        end
    end

    local function openSaveDialog()
        DK.Skin(Derma_StringRequest("Save snippet", "Name:", "", function(name)
            name = name:Trim()
            if name == "" then return end
            DK.Snippets[name] = currentCode
            saveSnippets()
            refreshSnips()
        end))
    end

    local function runCode(code)
        if isstring(code) then
            currentCode = code
            DK.LuaDraft = code
        end
        DK.RunLuaTarget(currentCode, target)
    end

    editor:AddFunction("gmodinterface", "OnSaveShortcut", openSaveDialog)
    editor:AddFunction("gmodinterface", "OnRunShortcut", runCode)
    editor:AddFunction("gmodinterface", "OnThemesLoaded", function() end)
    editor:AddFunction("gmodinterface", "OnLanguages", function() end)
    editor:AddFunction("gmodinterface", "OpenURL", function(url) gui.OpenURL(url) end)
    editor:AddFunction("gmodinterface", "OnAction", function() end)
    editor:AddFunction("gmodinterface", "OnSessionSet", function() end)
    editor:AddFunction("gmodinterface", "OnSessions", function() end)

    editor:AddFunction("gmodinterface", "OnReady", function()
        editorReady = true
        -- Capture phase so Monaco never sees the keystroke and Chromium's own save page action is suppressed.
        -- The code is read from the model directly because OnCode may lag behind the last keystrokes.
        editor:QueueJavascript([[
            if (!window.__dkKeys) {
                window.__dkKeys = true;
                document.addEventListener("keydown", function(e) {
                    if (!(e.ctrlKey || e.metaKey) || e.shiftKey || e.altKey) return;
                    if (e.keyCode === 83 || e.key === "s" || e.key === "S") {
                        e.preventDefault();
                        e.stopPropagation();
                        gmodinterface.OnSaveShortcut();
                    } else if (e.keyCode === 13 || e.key === "Enter") {
                        e.preventDefault();
                        e.stopPropagation();
                        var code = null;
                        if (typeof monaco !== "undefined") {
                            var eds = monaco.editor.getEditors ? monaco.editor.getEditors() : [];
                            var models = monaco.editor.getModels();
                            if (eds.length > 0 && eds[0].getModel()) code = eds[0].getValue();
                            else if (models.length > 0) code = models[0].getValue();
                        }
                        gmodinterface.OnRunShortcut(code);
                    }
                }, true);
            }
        ]])
        if currentCode ~= "" then
            editor:QueueJavascript("gmodinterface.SetCode(" .. util.TableToJSON({ currentCode }) .. "[0]);")
        end
    end)

    editor:AddFunction("gmodinterface", "OnCode", function(code)
        currentCode = code
        DK.LuaDraft = code
    end)

    editor:OpenURL("https://metastruct.github.io/gmod-monaco/")

    -- Monaco is loaded from the web, so without a connection the tab would have no editor at all.
    -- The wait only counts while the tab is visible because DHTML does not run its queue when hidden.
    local waited = 0
    p.Think = function()
        if editorReady or not IsValid(editor) then
            p.Think = nil
            return
        end
        waited = waited + RealFrameTime()
        if waited < 8 then return end
        p.Think = nil
        local fallback = vgui.Create("DTextEntry", split)
        fallback:SetMultiline(true)
        fallback:SetFont("DevKit_Mono")
        fallback:SetUpdateOnType(true)
        fallback:SetValue(currentCode)
        fallback.OnValueChange = function(_, v)
            currentCode = v
            DK.LuaDraft = v
        end
        fallback.OnKeyCodeTyped = function(s, key)
            if input.IsControlDown() and key == KEY_ENTER then
                runCode(s:GetValue())
                return true
            end
            if input.IsControlDown() and key == KEY_S then
                openSaveDialog()
                return true
            end
            return vgui.GetControlTable("DTextEntry").OnKeyCodeTyped(s, key)
        end
        setEditorCode = function(code)
            currentCode = code
            DK.LuaDraft = code
            fallback:SetValue(code)
        end
        split:SetTop(fallback)
        editor:Remove()
        DK.LuaOutput(DK.ColorError, "The Monaco editor could not be loaded, so a plain text editor is used instead", "")
    end

    DK.Button(bar, "Run", "icon16/control_play_blue.png", function()
        runCode()
    end, 70)

    local combo = vgui.Create("DComboBox", bar)
    combo:Dock(LEFT)
    combo:SetWide(200)
    combo:DockMargin(0, 0, 4, 0)
    for i, t in ipairs(TARGETS) do combo:AddChoice(t.label, t.id, i == 1) end
    combo.OnSelect = function(_, _, _, data) target = data end

    DK.Button(bar, "Bench", "icon16/time.png", function()
        DK.Skin(Derma_StringRequest("Benchmark", "How many runs? (runs on the selected target: client or server)",
            "10000",
            function(txt)
                local n = math.Clamp(math.floor(tonumber(txt) or 0), 1, 10000000)
                if currentCode:Trim() == "" then return end
                if target == "client" then
                    DK.BenchClient(currentCode, n)
                else
                    DK.RunLuaTarget(
                        "print( select( 2, dk.BenchLua( " ..
                        string.format("%q", currentCode) .. ", " .. n .. ", me ) ) )", 0,
                        true)
                end
            end))
    end, 76)

    DK.Button(bar, "History", "icon16/clock.png", function()
        local m = DK.Skin(DermaMenu())
        if #DK.LuaHistory == 0 then m:AddOption("(nothing run yet)") end
        for _, code in ipairs(DK.LuaHistory) do
            local label = code:gsub("%s+", " "):sub(1, 70)
            m:AddOption(label, function()
                setEditorCode(code)
            end)
        end
        m:Open()
    end, 80)

    DK.Button(bar, "Save", "icon16/disk.png", openSaveDialog, 66)

    DK.Button(bar, "Clear output", "icon16/page_white.png", function() out:SetText("") end, 100)

    snips.DoDoubleClick = function(_, _, line)
        local code = DK.Snippets[line:GetColumnText(1)]
        if code then
            setEditorCode(code)
        end
    end
    snips.OnRowRightClick = function(_, _, line)
        local name = line:GetColumnText(1)
        local m = DK.Skin(DermaMenu())
        m:AddOption("Load", function() setEditorCode(DK.Snippets[name] or "") end):SetIcon("icon16/folder_page.png")
        m:AddOption("Run on client", function() DK.RunLuaTarget(DK.Snippets[name] or "", "client") end):SetIcon(
            "icon16/control_play.png")
        m:AddOption("Run on server", function() DK.RunLuaTarget(DK.Snippets[name] or "", 0) end):SetIcon(
            "icon16/server.png")
        m:AddOption("Copy", function() SetClipboardText(DK.Snippets[name] or "") end):SetIcon("icon16/page_copy.png")
        m:AddOption("Delete", function()
            DK.Snippets[name] = nil
            saveSnippets()
            refreshSnips()
        end):SetIcon("icon16/delete.png")
        m:Open()
    end
end)
