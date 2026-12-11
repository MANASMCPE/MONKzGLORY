--[[
  ZM HUB  -  ZERO MERCY  -  CELESTIAL EDITION  v3.0
  Life Together RP hub.  Owner: MONK
  Midnight + Gold + Ice-cyan.  Spaceship comms, phone apps, Fit Saver, Ultra-Instinct titles.
]]
local env = (getgenv and getgenv()) or _G
if env.ZMHUB_UNLOAD then pcall(env.ZMHUB_UNLOAD) end

local Players      = game:GetService("Players")
local RS           = game:GetService("ReplicatedStorage")
local RunService   = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS          = game:GetService("UserInputService")
local HttpService  = game:GetService("HttpService")
local GuiService   = game:GetService("GuiService")
local Lighting     = game:GetService("Lighting")
local TeleportSvc  = game:GetService("TeleportService")
local StarterGui   = game:GetService("StarterGui")

local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")
local Camera = workspace.CurrentCamera

local CFG = {
    Name = "ZM HUB", Tag = "ZERO MERCY", Edition = "CELESTIAL", Version = "v3.0",
    Discord = "https://discord.gg/gZGJFyWUU",
    Folder = "ZMHUB",
    -- chat relay (ntfy compatible). Change Room if you want a private crew channel.
    Relay = "https://ntfy.sh",
    Room = "zmhub-ltrp-a7f3c9",
    IntroSound = "",          -- optional: "rbxassetid://ID" to play during the intro
    ToggleKey = Enum.KeyCode.RightShift,
}

-- Titles. Matched on the exact Roblox USERNAME (not display name) so nobody can fake them.
local OWNERS = { "supermonkxscripts", "thewhiteauth0r", "thewhitem0nk", "thewhitemonk" }
local ADMINS = {}   -- add lowercase usernames here for a cyan ADMIN title

----------------------------------------------------------------- state / cleanup
local ZM = { Conns = {}, Objs = {}, Loops = {}, Alive = true, Themed = {}, Settings = {} }
local function bind(sig, fn)
    local c = sig:Connect(fn); ZM.Conns[#ZM.Conns + 1] = c; return c
end
local function track(o) ZM.Objs[#ZM.Objs + 1] = o; return o end
local function safe(f, ...)
    local ok, a, b, c = pcall(f, ...)
    if ok then return a, b, c end
    return nil
end
local function spawn(f, ...) return task.spawn(f, ...) end

local httpreq = (syn and syn.request) or (http and http.request) or http_request or request
    or (fluxus and fluxus.request)
local hasFS = (writefile and readfile and isfile and makefolder) and true or false

local function guiParent()
    if gethui then local g = safe(gethui); if g then return g end end
    return PG
end

----------------------------------------------------------------- file helpers
local function ensureDir(p)
    if not hasFS then return end
    if isfolder and isfolder(p) then return end
    pcall(makefolder, p)
end
ensureDir(CFG.Folder); ensureDir(CFG.Folder .. "/Fits")

local function readJSON(path)
    if not hasFS or not isfile(path) then return nil end
    local ok, d = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
    return ok and d or nil
end
local function writeJSON(path, t)
    if not hasFS then return false end
    return pcall(function() writefile(path, HttpService:JSONEncode(t)) end)
end

ZM.Settings = readJSON(CFG.Folder .. "/settings.json") or {}
local saveQueued = false
local function saveSettings()
    if saveQueued then return end
    saveQueued = true
    spawn(function() task.wait(0.8); saveQueued = false; writeJSON(CFG.Folder .. "/settings.json", ZM.Settings) end)
end

----------------------------------------------------------------- base64 (for embedded logo)
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64map = {}
for i = 1, 64 do B64map[B64:sub(i, i)] = i - 1 end
local function b64decode(s)
    s = s:gsub("[^%w%+/]", "")
    local out, n = {}, 0
    for i = 1, #s - 3, 4 do
        local a, b, c, d = B64map[s:sub(i, i)], B64map[s:sub(i + 1, i + 1)], B64map[s:sub(i + 2, i + 2)], B64map[s:sub(i + 3, i + 3)]
        local v = a * 262144 + b * 4096 + c * 64 + d
        n = n + 1; out[n] = string.char(math.floor(v / 65536), math.floor(v / 256) % 256, v % 256)
    end
    local rem = #s % 4
    if rem >= 2 then
        local i = #s - rem + 1
        local a, b = B64map[s:sub(i, i)], B64map[s:sub(i + 1, i + 1)]
        local c = rem == 3 and B64map[s:sub(i + 2, i + 2)] or 0
        local v = a * 262144 + b * 4096 + c * 64
        n = n + 1; out[n] = string.char(math.floor(v / 65536))
        if rem == 3 then n = n + 1; out[n] = string.char(math.floor(v / 256) % 256) end
    end
    return table.concat(out)
end

----------------------------------------------------------------- theme
local C = {
    bg0 = Color3.fromRGB(6, 7, 14), bg1 = Color3.fromRGB(12, 14, 26), bg2 = Color3.fromRGB(19, 22, 40),
    bg3 = Color3.fromRGB(28, 32, 56), text = Color3.fromRGB(238, 242, 255), dim = Color3.fromRGB(138, 148, 182),
    ice = Color3.fromRGB(110, 228, 255), good = Color3.fromRGB(88, 235, 150), bad = Color3.fromRGB(255, 84, 100),
}
local THEMES = {
    Gold    = { a = Color3.fromRGB(255, 190, 64),  b = Color3.fromRGB(255, 234, 160) },
    Ice     = { a = Color3.fromRGB(70, 214, 255),  b = Color3.fromRGB(200, 246, 255) },
    Violet  = { a = Color3.fromRGB(158, 120, 255), b = Color3.fromRGB(226, 208, 255) },
    Crimson = { a = Color3.fromRGB(255, 78, 98),   b = Color3.fromRGB(255, 176, 184) },
}
local ACC = { a = THEMES.Gold.a, b = THEMES.Gold.b, name = "Gold" }
local function onTheme(fn) fn(); ZM.Themed[#ZM.Themed + 1] = fn end
local function setTheme(name)
    local t = THEMES[name]; if not t then return end
    ACC.a, ACC.b, ACC.name = t.a, t.b, name
    ZM.Settings.theme = name; saveSettings()
    for _, fn in ipairs(ZM.Themed) do pcall(fn) end
end
if ZM.Settings.theme and THEMES[ZM.Settings.theme] then ACC.a = THEMES[ZM.Settings.theme].a; ACC.b = THEMES[ZM.Settings.theme].b; ACC.name = ZM.Settings.theme end

local F = { head = Enum.Font.Michroma, bold = Enum.Font.GothamBold, black = Enum.Font.GothamBlack, med = Enum.Font.GothamMedium, reg = Enum.Font.Gotham }

----------------------------------------------------------------- ui kit
local function new(class, props, parent)
    local o = Instance.new(class)
    if props then for k, v in pairs(props) do o[k] = v end end
    if parent then o.Parent = parent end
    return o
end
local function corner(o, r) return new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o) end
local function round(o) return new("UICorner", { CornerRadius = UDim.new(1, 0) }, o) end
local function stroke(o, col, th, tr)
    return new("UIStroke", { Color = col or C.bg3, Thickness = th or 1, Transparency = tr or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
end
local function pad(o, l, t, r, b)
    return new("UIPadding", { PaddingLeft = UDim.new(0, l or 0), PaddingTop = UDim.new(0, t or l or 0), PaddingRight = UDim.new(0, r or l or 0), PaddingBottom = UDim.new(0, b or t or l or 0) }, o)
end
local function list(o, gap, dir, ha)
    return new("UIListLayout", { Padding = UDim.new(0, gap or 6), SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = dir or Enum.FillDirection.Vertical, HorizontalAlignment = ha or Enum.HorizontalAlignment.Left }, o)
end
local function grad(o, c0, c1, rot)
    return new("UIGradient", { Color = ColorSequence.new(c0, c1), Rotation = rot or 0 }, o)
end
local function tw(o, t, props, style, dir)
    local tr = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
    tr:Play(); return tr
end
local function frame(parent, size, pos, col, tr)
    return new("Frame", { Size = size, Position = pos or UDim2.new(), BackgroundColor3 = col or C.bg2, BackgroundTransparency = tr or 0, BorderSizePixel = 0 }, parent)
end
local function text(parent, str, size, col, font, xa, sz, pos)
    return new("TextLabel", {
        Text = str, TextSize = size or 13, TextColor3 = col or C.text, Font = font or F.bold, BackgroundTransparency = 1,
        TextXAlignment = xa or Enum.TextXAlignment.Left, Size = sz or UDim2.new(1, 0, 0, (size or 13) + 4), Position = pos or UDim2.new(),
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, parent)
end
local function accentFill(o)   -- gold gradient fill, themed
    local g = new("UIGradient", { Rotation = 90 }, o)
    onTheme(function() g.Color = ColorSequence.new(ACC.b, ACC.a) end)
    return g
end
local function accentStroke(o, th)
    local s = stroke(o, Color3.new(1, 1, 1), th or 1.4, 0)
    local g = new("UIGradient", { Rotation = 0 }, s)
    onTheme(function() g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, ACC.a), ColorSequenceKeypoint.new(0.5, C.ice), ColorSequenceKeypoint.new(1, ACC.b) }) end)
    return s, g
end
local function themedText(o) onTheme(function() o.TextColor3 = ACC.a end) end

local function button(parent, str, size, pos, cb, solid)
    local b = new("TextButton", {
        Text = str, Size = size, Position = pos or UDim2.new(), AutoButtonColor = false, Font = F.bold, TextSize = 12,
        BackgroundColor3 = solid and Color3.new(1, 1, 1) or C.bg3, TextColor3 = solid and C.bg0 or C.text, BorderSizePixel = 0,
    }, parent)
    corner(b, 8)
    if solid then accentFill(b) else stroke(b, C.bg3, 1, 0.2) end
    b.Activated:Connect(function()
        tw(b, 0.08, { Size = size - UDim2.fromOffset(4, 2) }); task.delay(0.09, function() if b.Parent then tw(b, 0.12, { Size = size }) end end)
        if cb then pcall(cb) end
    end)
    return b
end

local function toggle(parent, title, desc, default, cb)
    local row = frame(parent, UDim2.new(1, 0, 0, desc and 46 or 38), nil, C.bg2); corner(row, 10)
    text(row, title, 13, C.text, F.bold, nil, UDim2.new(1, -70, 0, 16), UDim2.fromOffset(12, desc and 6 or 11))
    if desc then text(row, desc, 10, C.dim, F.reg, nil, UDim2.new(1, -70, 0, 14), UDim2.fromOffset(12, 24)) end
    local pill = frame(row, UDim2.fromOffset(42, 22), UDim2.new(1, -54, 0.5, -11), C.bg3); round(pill)
    local knob = frame(pill, UDim2.fromOffset(16, 16), UDim2.fromOffset(3, 3), C.dim); round(knob)
    local on = default and true or false
    local function set(v, silent)
        on = v and true or false
        tw(knob, 0.15, { Position = on and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3), BackgroundColor3 = on and Color3.new(1, 1, 1) or C.dim })
        tw(pill, 0.15, { BackgroundColor3 = on and ACC.a or C.bg3 })
        if not silent and cb then pcall(cb, on) end
    end
    onTheme(function() if on then pill.BackgroundColor3 = ACC.a end end)
    local hit = new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0) }, row)
    hit.Activated:Connect(function() set(not on) end)
    set(on, true)
    return row, set
end

local function stepper(parent, title, minv, maxv, step, default, cb)
    local row = frame(parent, UDim2.new(1, 0, 0, 40), nil, C.bg2); corner(row, 10)
    text(row, title, 13, C.text, F.bold, nil, UDim2.new(0.4, 0, 0, 16), UDim2.fromOffset(12, 12))
    local val = default
    local vl = text(row, tostring(val), 14, ACC.a, F.head, Enum.TextXAlignment.Center, UDim2.fromOffset(60, 20), UDim2.new(1, -118, 0.5, -10))
    themedText(vl)
    local function set(v)
        val = math.clamp(v, minv, maxv); vl.Text = tostring(math.floor(val * 100 + 0.5) / 100)
        if cb then pcall(cb, val) end
    end
    button(row, "-", UDim2.fromOffset(28, 28), UDim2.new(1, -150, 0.5, -14), function() set(val - step) end)
    button(row, "+", UDim2.fromOffset(28, 28), UDim2.new(1, -36, 0.5, -14), function() set(val + step) end)
    return row, set
end

local function section(parent, title)
    local h = text(parent, title, 11, ACC.a, F.head, nil, UDim2.new(1, 0, 0, 18))
    themedText(h)
    local l = frame(h, UDim2.new(1, 0, 0, 1), UDim2.new(0, 0, 1, 0), Color3.new(1, 1, 1), 0.2)
    accentFill(l); l.BackgroundTransparency = 0.55
    return h
end

local function input(parent, placeholder, size, pos)
    local box = new("TextBox", {
        Size = size, Position = pos or UDim2.new(), BackgroundColor3 = C.bg1, TextColor3 = C.text, PlaceholderText = placeholder,
        PlaceholderColor3 = C.dim, Text = "", Font = F.med, TextSize = 13, ClearTextOnFocus = false, BorderSizePixel = 0,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, parent)
    corner(box, 8); stroke(box, C.bg3, 1, 0.1); pad(box, 10, 0)
    return box
end

local function page(parent)
    local s = new("ScrollingFrame", {
        Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
        ScrollBarImageColor3 = ACC.a, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
        ScrollingDirection = Enum.ScrollingDirection.Y,
    }, parent)
    list(s, 8); pad(s, 2, 2, 8, 12)
    onTheme(function() s.ScrollBarImageColor3 = ACC.a end)
    return s
end

local function draggable(handle, target)
    local dragging, start, orig
    handle.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, start, orig = true, i.Position, target.Position
            i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then dragging = false end end)
        end
    end)
    bind(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - start
            target.Position = UDim2.new(orig.X.Scale, orig.X.Offset + d.X, orig.Y.Scale, orig.Y.Offset + d.Y)
        end
    end)
end

----------------------------------------------------------------- root gui + toast
local Root = new("ScreenGui", { Name = "ZM_Hub", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 8000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
Root.Parent = guiParent(); track(Root)

local Toast = { q = {} }
local toastHolder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0, 360, 0, 120), Position = UDim2.new(0.5, -180, 0, 8), ZIndex = 50 }, Root)
list(toastHolder, 6, nil, Enum.HorizontalAlignment.Center)
local function notify(msg, kind)
    local t = frame(toastHolder, UDim2.fromOffset(10, 30), nil, C.bg1, 0.05); t.AutomaticSize = Enum.AutomaticSize.X; corner(t, 15); t.ZIndex = 51
    local s = stroke(t, kind == "bad" and C.bad or ACC.a, 1.2, 0.2)
    local l = text(t, msg, 12, C.text, F.bold, Enum.TextXAlignment.Center, UDim2.fromOffset(10, 30)); l.AutomaticSize = Enum.AutomaticSize.X; l.TextTruncate = Enum.TextTruncate.None
    l.ZIndex = 52; pad(t, 14, 0)
    t.BackgroundTransparency = 1; l.TextTransparency = 1
    tw(t, 0.2, { BackgroundTransparency = 0.05 }); tw(l, 0.2, { TextTransparency = 0 })
    task.delay(2.6, function()
        if t.Parent then tw(t, 0.3, { BackgroundTransparency = 1 }); tw(l, 0.3, { TextTransparency = 1 }); tw(s, 0.3, { Transparency = 1 }); task.wait(0.35); t:Destroy() end
    end)
end

local function copy(str)
    if setclipboard then pcall(setclipboard, str); notify("Copied") else notify("Executor has no clipboard", "bad") end
end

----------------------------------------------------------------- logo asset
local LOGO_B64 = [=[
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
azesrOlWUZ05VlZWZ+lQhlZyHKs5etZ9KhD/2Q==
]=]
local LogoAsset = nil
do
    if hasFS and getcustomasset then
        local p = CFG.Folder .. "/zm_logo.jpg"
        pcall(function()
            if not isfile(p) then writefile(p, b64decode(LOGO_B64)) end
            LogoAsset = getcustomasset(p)
        end)
    end
end
local function logoImage(parent, size, pos)
    local img = new("ImageLabel", { Size = size, Position = pos or UDim2.new(), BackgroundColor3 = C.bg0, BorderSizePixel = 0, ScaleType = Enum.ScaleType.Crop }, parent)
    if LogoAsset then img.Image = LogoAsset else
        local g = text(img, "ZM", 20, ACC.a, F.head, Enum.TextXAlignment.Center, UDim2.new(1, 0, 1, 0)); themedText(g)
    end
    round(img)
    return img
end

----------------------------------------------------------------- INTRO (not skippable)
function ZM.Intro(done)
    local gui = new("ScreenGui", { Name = "ZM_Intro", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 99999 })
    gui.Parent = guiParent()
    local bg = new("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, Active = true, ClipsDescendants = true }, gui)
    local sink = new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), ZIndex = 100, Modal = true }, bg)
    if CFG.IntroSound ~= "" then
        local snd = new("Sound", { SoundId = CFG.IntroSound, Volume = 1, Parent = bg }); pcall(function() snd:Play() end)
    end
    local vp = Camera.ViewportSize
    local cx, cy = vp.X / 2, vp.Y * 0.40

    -- deep-space tint
    local tint = frame(bg, UDim2.new(1, 0, 1, 0), nil, Color3.new(1, 1, 1), 1)
    new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(10, 12, 30), Color3.fromRGB(2, 2, 6)), Rotation = 90 }, tint)
    tw(tint, 1.2, { BackgroundTransparency = 0 })

    -- star field (warp)
    local stars = {}
    for i = 1, 70 do
        local s = frame(bg, UDim2.fromOffset(2, 2), UDim2.fromOffset(cx, cy), Color3.new(1, 1, 1), 1)
        s.ZIndex = 2
        stars[i] = { f = s, a = math.random() * math.pi * 2, r = math.random() * 40, v = 60 + math.random() * 260, c = math.random() < 0.3 }
        if stars[i].c then s.BackgroundColor3 = ACC.b end
    end
    local warp, running = 1, true
    local starConn = RunService.RenderStepped:Connect(function(dt)
        local diag = math.sqrt(vp.X * vp.X + vp.Y * vp.Y)
        for _, s in ipairs(stars) do
            s.r = s.r + s.v * dt * warp
            if s.r > diag * 0.6 then s.r = math.random() * 30; s.a = math.random() * math.pi * 2 end
            local len = math.clamp(2 + s.r * 0.02 * warp, 2, 60)
            s.f.Size = UDim2.fromOffset(len, 2)
            s.f.Position = UDim2.fromOffset(cx + math.cos(s.a) * s.r - len / 2, cy + math.sin(s.a) * s.r)
            s.f.Rotation = math.deg(s.a)
            s.f.BackgroundTransparency = math.clamp(1 - s.r / 220, 0, 0.9)
        end
    end)

    -- god rays
    local rays = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(1400, 1400), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), ZIndex = 3 }, bg)
    for i = 0, 7 do
        local r = new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(1400, i % 2 == 0 and 5 or 2), Rotation = i * 22.5, BackgroundTransparency = 1 }, rays)
        new("UIGradient", { Color = ColorSequence.new(ACC.b, ACC.a), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.15), NumberSequenceKeypoint.new(1, 1) }) }, r)
        tw(r, 1.4, { BackgroundTransparency = 0.5 })
    end
    local rayConn = RunService.RenderStepped:Connect(function(dt) rays.Rotation = rays.Rotation + 14 * dt end)

    -- logo orb
    local orb = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(0, 0), ZIndex = 10 }, bg)
    local ring2 = frame(orb, UDim2.new(1.35, 0, 1.35, 0), UDim2.new(-0.175, 0, -0.175, 0), Color3.new(0, 0, 0), 1); round(ring2)
    local rs2, rg2 = accentStroke(ring2, 2); rs2.Transparency = 0.4
    local ring = frame(orb, UDim2.new(1.14, 0, 1.14, 0), UDim2.new(-0.07, 0, -0.07, 0), Color3.new(0, 0, 0), 1); round(ring)
    accentStroke(ring, 3)
    local img = logoImage(orb, UDim2.new(1, 0, 1, 0)); img.ZIndex = 11
    local ringConn = RunService.RenderStepped:Connect(function(dt)
        for _, o in ipairs({ ring, ring2 }) do
            local s = o:FindFirstChildOfClass("UIStroke"); if s and s:FindFirstChildOfClass("UIGradient") then s:FindFirstChildOfClass("UIGradient").Rotation = (tick() * (o == ring and 240 or -160)) % 360 end
        end
    end)
    task.wait(0.5)
    tw(orb, 1.1, { Size = UDim2.fromOffset(150, 150) }, Enum.EasingStyle.Back)
    task.wait(0.9); warp = 3

    -- title letters
    local word = "ZERO MERCY"
    local holder = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(cx, cy + 105), Size = UDim2.fromOffset(500, 34), ZIndex = 12 }, bg)
    list(holder, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center)
    local letters = {}
    for i = 1, #word do
        local ch = word:sub(i, i)
        local l = new("TextLabel", { Text = ch, Font = F.head, TextSize = 28, TextColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromOffset(ch == " " and 14 or 26, 34), TextTransparency = 1, ZIndex = 12, LayoutOrder = i }, holder)
        letters[i] = l
    end
    for i, l in ipairs(letters) do
        l.TextSize = 40; tw(l, 0.22, { TextTransparency = 0, TextSize = 28 }, Enum.EasingStyle.Back)
        task.delay(0.25, function() tw(l, 0.5, { TextColor3 = ACC.b }) end)
        task.wait(0.075)
    end
    local sub = text(bg, "C E L E S T I A L    E D I T I O N", 12, C.ice, F.bold, Enum.TextXAlignment.Center, UDim2.fromOffset(500, 16), UDim2.fromOffset(cx - 250, cy + 148)); sub.ZIndex = 12; sub.TextTransparency = 1
    tw(sub, 0.6, { TextTransparency = 0 }); warp = 1.4

    -- loader
    local barBg = frame(bg, UDim2.fromOffset(300, 6), UDim2.fromOffset(cx - 150, cy + 182), C.bg3); round(barBg); barBg.ZIndex = 12; barBg.BackgroundTransparency = 0.3
    local bar = frame(barBg, UDim2.new(0, 0, 1, 0), nil, Color3.new(1, 1, 1)); round(bar); accentFill(bar); bar.ZIndex = 13
    local status = text(bg, "", 11, C.dim, F.med, Enum.TextXAlignment.Center, UDim2.fromOffset(400, 14), UDim2.fromOffset(cx - 200, cy + 196)); status.ZIndex = 12
    local steps = { "Waking the core", "Linking game Net", "Reading saved fits", "Docking the spaceship", "Syncing owner titles", "Opening comms", "Ready" }
    for i, st in ipairs(steps) do
        status.Text = st .. (i < #steps and " ..." or "")
        tw(bar, 0.32, { Size = UDim2.new(i / #steps, 0, 1, 0) })
        task.wait(0.34)
    end
    task.wait(0.2)

    -- ignition: white-gold bloom, then fade
    warp = 14
    local bloom = frame(bg, UDim2.fromOffset(40, 40), UDim2.fromOffset(cx - 20, cy - 20), ACC.b); round(bloom); bloom.ZIndex = 60
    tw(bloom, 0.7, { Size = UDim2.fromOffset(vp.X * 2.6, vp.X * 2.6), Position = UDim2.fromOffset(cx - vp.X * 1.3, cy - vp.X * 1.3) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
    task.wait(0.72)
    pcall(done)   -- hub builds beneath the bloom
    tw(bloom, 0.9, { BackgroundTransparency = 1 })
    for _, d in ipairs(bg:GetDescendants()) do
        if d:IsA("TextLabel") then tw(d, 0.5, { TextTransparency = 1 }) end
        if d:IsA("Frame") and d ~= bloom then tw(d, 0.5, { BackgroundTransparency = 1 }) end
        if d:IsA("ImageLabel") then tw(d, 0.5, { ImageTransparency = 1, BackgroundTransparency = 1 }) end
        if d:IsA("UIStroke") then tw(d, 0.5, { Transparency = 1 }) end
    end
    tw(bg, 0.9, { BackgroundTransparency = 1 })
    task.wait(1)
    starConn:Disconnect(); rayConn:Disconnect(); ringConn:Disconnect()
    gui:Destroy()
end

----------------------------------------------------------------- TITLES  (Ultra-Instinct style, over the head)
ZM.Titles = { tags = {}, anims = {} }
local OWNERSET, ADMINSET = {}, {}
for _, n in ipairs(OWNERS) do OWNERSET[n] = true end
for _, n in ipairs(ADMINS) do ADMINSET[n] = true end
local function roleOf(plr)
    local n = plr.Name:lower()
    if OWNERSET[n] then return "owner" end
    if ADMINSET[n] then return "admin" end
end
ZM.roleOf = roleOf

local SILVER = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 170, 205)), ColorSequenceKeypoint.new(0.3, Color3.new(1, 1, 1)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 225, 255)), ColorSequenceKeypoint.new(0.7, Color3.new(1, 1, 1)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 170, 205)),
})
local STEEL = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(70, 200, 255)), ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 200, 255)),
})

local function clearTag(plr)
    local t = ZM.Titles.tags[plr]
    if t then for _, o in ipairs(t) do pcall(function() o:Destroy() end) end end
    ZM.Titles.tags[plr] = nil; ZM.Titles.anims[plr] = nil
end

local function buildTag(plr, char, role)
    clearTag(plr)
    local head = char:WaitForChild("Head", 8); local root = char:WaitForChild("HumanoidRootPart", 8)
    if not head or not root then return end
    local owner = role == "owner"
    local word = owner and "OWNER" or "ADMIN"
    local subText = owner and "ULTRA  INSTINCT" or "ZM  STAFF"
    local created = {}

    local bb = new("BillboardGui", { Name = "ZM_Title", Adornee = head, Size = UDim2.new(11, 0, 4.2, 0), StudsOffset = Vector3.new(0, owner and 3.9 or 3.4, 0), AlwaysOnTop = true, MaxDistance = 320, LightInfluence = 0, ResetOnSpawn = false }, head)
    created[#created + 1] = bb

    -- spinning aura ring behind the word
    local ringHolder = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.55, 0), Size = UDim2.new(1.1, 0, 1.1, 0) }, bb)
    new("UIAspectRatio", { AspectRatio = 2.6 }, ringHolder)
    local ring = frame(ringHolder, UDim2.new(1, 0, 1, 0), nil, Color3.new(0, 0, 0), 1); round(ring)
    local rs = stroke(ring, Color3.new(1, 1, 1), owner and 3 or 2, 0.25)
    local rg = new("UIGradient", { Color = owner and SILVER or STEEL }, rs)

    local sub = new("TextLabel", { Text = subText, Font = F.head, TextScaled = true, BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1), Size = UDim2.new(0.7, 0, 0.2, 0), Position = UDim2.new(0.15, 0, 0.04, 0) }, bb)
    local sg = new("UIGradient", { Color = owner and SILVER or STEEL }, sub)
    new("UIStroke", { Color = Color3.fromRGB(20, 40, 110), Thickness = 1.5 }, sub)

    local row = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0.5, 0), Position = UDim2.new(0, 0, 0.26, 0) }, bb)
    list(row, 0, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center)
    local lets = {}
    for i = 1, #word do
        local l = new("TextLabel", { Text = word:sub(i, i), Font = F.black, TextScaled = true, BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1), Size = UDim2.new(0.16, 0, 1, 0), LayoutOrder = i }, row)
        new("UIGradient", { Color = owner and SILVER or STEEL, Rotation = 90 }, l)
        new("UIStroke", { Color = owner and Color3.fromRGB(28, 52, 150) or Color3.fromRGB(10, 70, 110), Thickness = 2.2 }, l)
        lets[i] = l
    end
    local line = frame(bb, UDim2.new(0.6, 0, 0.035, 0), UDim2.new(0.2, 0, 0.84, 0), Color3.new(1, 1, 1), 0)
    local lg = new("UIGradient", { Color = owner and SILVER or STEEL, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, line)
    local foot = new("TextLabel", { Text = "ZERO MERCY", Font = F.head, TextScaled = true, BackgroundTransparency = 1, TextColor3 = Color3.fromRGB(190, 215, 255), TextTransparency = 0.15, Size = UDim2.new(0.34, 0, 0.12, 0), Position = UDim2.new(0.33, 0, 0.88, 0) }, bb)

    -- body aura
    local hl = new("Highlight", { Adornee = char, FillColor = owner and Color3.fromRGB(205, 232, 255) or Color3.fromRGB(110, 220, 255), FillTransparency = 0.88, OutlineColor = owner and Color3.new(1, 1, 1) or Color3.fromRGB(110, 220, 255), OutlineTransparency = 0.3, DepthMode = Enum.HighlightDepthMode.Occluded }, char)
    created[#created + 1] = hl
    local pe = new("ParticleEmitter", { Rate = owner and 40 or 18, Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(180, 180), LightEmission = 1, LightInfluence = 0,
        Color = ColorSequence.new(Color3.new(1, 1, 1), owner and Color3.fromRGB(130, 200, 255) or Color3.fromRGB(80, 220, 255)),
        Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
        Acceleration = Vector3.new(0, 7, 0), RotSpeed = NumberRange.new(-120, 120) }, root)
    created[#created + 1] = pe
    local light = new("PointLight", { Color = owner and Color3.fromRGB(190, 220, 255) or Color3.fromRGB(110, 220, 255), Range = 16, Brightness = 2 }, root)
    created[#created + 1] = light

    ZM.Titles.tags[plr] = created
    ZM.Titles.anims[plr] = function(t)
        rg.Rotation = (t * 120) % 360
        sg.Offset = Vector2.new(math.sin(t * 1.6) * 0.5, 0)
        lg.Offset = Vector2.new(math.sin(t * 2) * 0.2, 0)
        for i, l in ipairs(lets) do
            l.Position = UDim2.new(0, 0, 0, math.sin(t * 3 + i * 0.7) * 3)
        end
        hl.OutlineTransparency = 0.25 + (math.sin(t * 3) + 1) * 0.2
        light.Brightness = 1.8 + math.sin(t * 4) * 0.6
        foot.TextTransparency = 0.1 + (math.sin(t * 2) + 1) * 0.12
    end
end

function ZM.Titles.watch(plr)
    local role = roleOf(plr); if not role then return end
    local function onChar(ch) task.spawn(buildTag, plr, ch, role) end
    if plr.Character then onChar(plr.Character) end
    bind(plr.CharacterAdded, onChar)
end
for _, p in ipairs(Players:GetPlayers()) do ZM.Titles.watch(p) end
bind(Players.PlayerAdded, function(p) ZM.Titles.watch(p) end)
bind(Players.PlayerRemoving, function(p) clearTag(p) end)
bind(RunService.RenderStepped, function()
    local t = tick()
    for p, fn in pairs(ZM.Titles.anims) do
        if not p.Parent then ZM.Titles.anims[p] = nil else pcall(fn, t) end
    end
end)

----------------------------------------------------------------- SPACESHIP (local to your screen, chat is shared)
ZM.Ship = { model = nil, origin = nil, term = {} }
function ZM.Ship.build()
    if ZM.Ship.model then ZM.Ship.model:Destroy() end
    local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    local base = root and root.Position or Vector3.new(0, 20, 0)
    local look = Camera.CFrame.LookVector; look = Vector3.new(look.X, 0, look.Z)
    if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
    local O = CFrame.lookAt(base + Vector3.new(0, 190, 0), base + Vector3.new(0, 190, 0) + look.Unit)
    ZM.Ship.origin = O
    local model = Instance.new("Model"); model.Name = "ZM_Spaceship"
    local function part(sz, off, col, mat, shape, collide, trans)
        local p = Instance.new("Part")
        p.Anchored = true; p.CanCollide = collide and true or false; p.CanQuery = collide and true or false; p.CanTouch = false
        p.Size = sz; p.Color = col; p.Material = mat or Enum.Material.Metal; p.Transparency = trans or 0; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
        if shape == Enum.PartType.Ball then
            new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p)
        elseif shape then p.Shape = shape end
        p.CFrame = O * off; p.Parent = model; return p
    end
    local hullC, goldC, iceC = Color3.fromRGB(22, 26, 46), Color3.fromRGB(255, 190, 64), Color3.fromRGB(110, 228, 255)
    -- saucer deck + nose
    local deck = part(Vector3.new(4, 60, 60), CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.pi / 2), hullC, Enum.Material.Metal, Enum.PartType.Cylinder, true)
    part(Vector3.new(4, 42, 42), CFrame.new(0, 0, -34) * CFrame.Angles(0, math.pi / 4, 0), hullC, Enum.Material.Metal, nil, true)
    part(Vector3.new(34, 4, 14), CFrame.new(0, 0, 36), hullC, Enum.Material.Metal, nil, true)
    -- under hull + glowing core
    part(Vector3.new(50, 18, 74), CFrame.new(0, -9, 0), Color3.fromRGB(14, 17, 32), Enum.Material.Metal, Enum.PartType.Ball, false)
    local core = part(Vector3.new(22, 10, 22), CFrame.new(0, -17, -2), iceC, Enum.Material.Neon, Enum.PartType.Ball, false)
    new("PointLight", { Color = iceC, Range = 40, Brightness = 3 }, core)
    -- gold trim ring
    local trim = part(Vector3.new(0.8, 61.5, 61.5), CFrame.new(0, 2.2, 0) * CFrame.Angles(0, 0, math.pi / 2), goldC, Enum.Material.Neon, Enum.PartType.Cylinder, false)
    trim.Transparency = 0.15
    -- wings
    for _, s in ipairs({ -1, 1 }) do
        part(Vector3.new(26, 1.5, 9), CFrame.new(s * 36, 0.5, 14) * CFrame.Angles(0, s * -0.45, 0), hullC, Enum.Material.Metal, nil, true)
        part(Vector3.new(26, 0.5, 1), CFrame.new(s * 36, 1.4, 18.4) * CFrame.Angles(0, s * -0.45, 0), goldC, Enum.Material.Neon, nil, false)
    end
    -- cockpit dome
    part(Vector3.new(16, 11, 16), CFrame.new(0, 3, -26), Color3.fromRGB(120, 210, 255), Enum.Material.Glass, Enum.PartType.Ball, false, 0.5)
    -- engines
    local eng = {}
    for _, x in ipairs({ -10, 0, 10 }) do
        local e = part(Vector3.new(5, 7, 7), CFrame.new(x, 0, 44) * CFrame.Angles(0, 0, math.pi / 2), iceC, Enum.Material.Neon, Enum.PartType.Cylinder, false)
        new("ParticleEmitter", { Rate = 55, Lifetime = NumberRange.new(0.4, 0.9), Speed = NumberRange.new(14, 22), EmissionDirection = Enum.NormalId.Back, LightEmission = 1, Color = ColorSequence.new(Color3.new(1, 1, 1), iceC),
            Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 0) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }) }, e)
        eng[#eng + 1] = e
    end
    -- rotating halo ring (decor)
    local halo = part(Vector3.new(0.6, 70, 70), CFrame.new(0, 14, 0) * CFrame.Angles(0, 0, math.pi / 2), goldC, Enum.Material.Neon, Enum.PartType.Cylinder, false, 0.6)
    -- logo on the deck (top face)
    local sgui = new("SurfaceGui", { Face = Enum.NormalId.Top, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 24, LightInfluence = 0, AlwaysOnTop = false }, deck)
    local lg = new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.new(0.5, 0, 0.5, 0), Position = UDim2.new(0.25, 0, 0.12, 0), ScaleType = Enum.ScaleType.Fit }, sgui)
    if LogoAsset then lg.Image = LogoAsset end
    new("TextLabel", { Text = "ZM  HUB", Font = F.head, TextScaled = true, TextColor3 = goldC, BackgroundTransparency = 1, Size = UDim2.new(0.5, 0, 0.1, 0), Position = UDim2.new(0.25, 0, 0.66, 0) }, sgui)
    new("TextLabel", { Text = "ZERO MERCY  -  COMMAND DECK", Font = F.bold, TextScaled = true, TextColor3 = iceC, BackgroundTransparency = 1, Size = UDim2.new(0.6, 0, 0.05, 0), Position = UDim2.new(0.2, 0, 0.78, 0) }, sgui)
    -- comm terminal
    local term = part(Vector3.new(16, 9, 1), CFrame.new(0, 7, -6), Color3.fromRGB(8, 10, 20), Enum.Material.SmoothPlastic, nil, false)
    part(Vector3.new(16.6, 9.6, 0.8), CFrame.new(0, 7, -5.8), goldC, Enum.Material.Neon, nil, false, 0.3)
    local tg = new("SurfaceGui", { Face = Enum.NormalId.Back, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 40, LightInfluence = 0 }, term)
    local bgf = frame(tg, UDim2.new(1, 0, 1, 0), nil, Color3.fromRGB(6, 8, 18))
    new("TextLabel", { Text = "COMMS  -  SERVER CHANNEL", Font = F.head, TextSize = 26, TextColor3 = goldC, BackgroundTransparency = 1, Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 6), TextXAlignment = Enum.TextXAlignment.Left }, bgf)
    local feed = new("TextLabel", { Text = "Waiting for crew ...", Font = F.med, TextSize = 22, TextColor3 = C.text, BackgroundTransparency = 1, Size = UDim2.new(1, -20, 1, -50), Position = UDim2.fromOffset(10, 44), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true }, bgf)
    ZM.Ship.term.feed = feed
    local pp = new("ProximityPrompt", { ActionText = "Open Comms", ObjectText = "ZM Spaceship", HoldDuration = 0, MaxActivationDistance = 16, RequiresLineOfSight = false, KeyboardKeyCode = Enum.KeyCode.E }, term)
    pp.Triggered:Connect(function() if ZM.openTab then ZM.openTab("Comms") end end)
    -- ambient light
    new("PointLight", { Color = Color3.fromRGB(255, 220, 160), Range = 60, Brightness = 1.2 }, deck)

    model.Parent = workspace
    ZM.Ship.model = model; ZM.Ship.halo = halo; ZM.Ship.eng = eng; ZM.Ship.trim = trim
    return model
end
function ZM.Ship.board()
    if not ZM.Ship.model then ZM.Ship.build() end
    local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart"); if not root then return end
    ZM.Ship.back = root.CFrame
    root.CFrame = ZM.Ship.origin * CFrame.new(0, 6, 14)
    notify("Welcome aboard the ZM spaceship")
end
function ZM.Ship.leave()
    local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if root and ZM.Ship.back then root.CFrame = ZM.Ship.back; notify("Back on the ground") end
end
function ZM.Ship.setFeed(lines)
    if ZM.Ship.term.feed then pcall(function() ZM.Ship.term.feed.Text = #lines > 0 and table.concat(lines, "\n") or "Waiting for crew ..." end) end
end
bind(RunService.Heartbeat, function()
    local s = ZM.Ship
    if s.model and s.model.Parent and s.halo then
        local t = tick()
        s.halo.CFrame = s.origin * CFrame.new(0, 14 + math.sin(t) * 0.8, 0) * CFrame.Angles(0, t * 0.6, math.pi / 2)
        s.trim.Transparency = 0.1 + (math.sin(t * 2) + 1) * 0.1
    end
end)

----------------------------------------------------------------- helpers: visibility, icons
local function isShown(o)
    local x = o
    while x and x ~= game do
        if x:IsA("GuiObject") and not x.Visible then return false end
        if x:IsA("ScreenGui") then return x.Enabled end
        x = x.Parent
    end
    return false
end

ZM.Icon = {}
function ZM.Icon.shirt(parent, col, cut)
    local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0) }, parent)
    local body = frame(f, UDim2.fromScale(0.44, 0.5), UDim2.fromScale(0.28, 0.3), col); corner(body, 4)
    for _, s in ipairs({ -1, 1 }) do
        local sl = frame(f, UDim2.fromScale(0.28, 0.2), UDim2.fromScale(s < 0 and 0.1 or 0.62, 0.28), col); corner(sl, 3); sl.Rotation = s * 32
    end
    local neck = frame(f, UDim2.fromScale(0.17, 0.17), UDim2.fromScale(0.415, 0.2), cut or C.bg0); round(neck)
    return f
end
function ZM.Icon.ship(parent, col, cut)
    local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0) }, parent)
    for _, s in ipairs({ -1, 1 }) do
        local fin = frame(f, UDim2.fromScale(0.2, 0.3), UDim2.fromScale(s < 0 and 0.2 or 0.6, 0.5), col); corner(fin, 3); fin.Rotation = s * -22
    end
    local body = frame(f, UDim2.fromScale(0.26, 0.58), UDim2.fromScale(0.37, 0.14), col); body.BackgroundColor3 = col
    new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, body)
    local win = frame(f, UDim2.fromScale(0.11, 0.11), UDim2.fromScale(0.445, 0.3), cut or C.bg0); round(win)
    local fl = frame(f, UDim2.fromScale(0.1, 0.15), UDim2.fromScale(0.45, 0.74), C.ice); round(fl)
    return f
end
function ZM.Icon.tile(parent, kind, size, pos)
    local t = new("Frame", { Size = size, Position = pos or UDim2.new(), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, parent)
    new("UICorner", { CornerRadius = UDim.new(0.24, 0) }, t)
    new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(46, 38, 96), Color3.fromRGB(10, 12, 28)), Rotation = 60 }, t)
    local s = new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.5 }, t)
    local g = new("UIGradient", { Rotation = 45 }, s)
    onTheme(function() g.Color = ColorSequence.new(ACC.b, ACC.a) end)
    local inner = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(0.62, 0.62), Position = UDim2.fromScale(0.19, 0.19) }, t)
    local ic
    if kind == "ship" then ic = ZM.Icon.ship(inner, ACC.b, Color3.fromRGB(20, 18, 50)) else ic = ZM.Icon.shirt(inner, ACC.b, Color3.fromRGB(24, 20, 56)) end
    onTheme(function()
        for _, d in ipairs(ic:GetChildren()) do
            if d:IsA("Frame") and d.BackgroundColor3 ~= C.ice and d.BackgroundColor3 ~= Color3.fromRGB(20, 18, 50) and d.BackgroundColor3 ~= Color3.fromRGB(24, 20, 56) then d.BackgroundColor3 = ACC.b end
        end
    end)
    local sp = new("TextLabel", { Text = "+", Font = F.black, TextSize = 14, TextColor3 = C.ice, BackgroundTransparency = 1, Size = UDim2.fromScale(0.3, 0.3), Position = UDim2.fromScale(0.68, 0.04) }, t)
    sp.Text = "*"
    return t
end

----------------------------------------------------------------- NET + FITS
ZM.Net = nil
spawn(function()
    local ok, m = pcall(function()
        return require(RS:WaitForChild("Modules", 15):WaitForChild("Core", 15):WaitForChild("Net", 15))
    end)
    if ok then ZM.Net = m end
end)

local PROPS = { "HeightScale", "WidthScale", "DepthScale", "HeadScale", "ProportionScale", "BodyTypeScale", "Shirt", "Pants", "GraphicTShirt", "Face", "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg",
    "WalkAnimation", "RunAnimation", "JumpAnimation", "FallAnimation", "ClimbAnimation", "IdleAnimation", "SwimAnimation" }

function ZM.capture(char)
    local hum = char and char:FindFirstChildOfClass("Humanoid"); if not hum then return nil end
    local ok, d = pcall(function() return hum:GetAppliedDescription() end)
    if not ok or not d then return nil end
    local props, accs, codes = {}, {}, {}
    for _, p in ipairs(PROPS) do props[p] = d[p] end
    for _, a in ipairs(d:GetAccessories(true)) do
        local tn = a.AccessoryType.Name
        if not string.match(tn, "Accessory") then tn = tn .. "Accessory" end
        accs[#accs + 1] = { AssetId = a.AssetId, AccessoryType = tn, IsLayered = a.IsLayered }
        codes[#codes + 1] = a.AssetId
    end
    local skin
    local head = char:FindFirstChild("Head")
    if head then skin = { head.Color.R, head.Color.G, head.Color.B } end
    return { properties = props, accessories = accs, codes = codes, skin = skin }
end

function ZM.wear(fit)
    if not ZM.Net then notify("Game Net not found - wait a moment", "bad"); return false end
    local ok = pcall(function() ZM.Net.send("wear_outfit_from_desc", { accessories = fit.accessories, properties = fit.properties }) end)
    if fit.skin then
        task.delay(0.25, function() pcall(function() ZM.Net.send("skin_tone", fit.skin[1], fit.skin[2], fit.skin[3]) end) end)
    end
    return ok
end

ZM.Fits = {}
local function cleanName(n) n = tostring(n or ""):gsub("[^%w _%-]", ""):gsub("^%s+", ""):gsub("%s+$", ""); return n:sub(1, 24) end
function ZM.Fits.path(name) return CFG.Folder .. "/Fits/" .. name .. ".json" end
function ZM.Fits.list()
    local names = {}
    if hasFS and listfiles then
        local ok, files = pcall(listfiles, CFG.Folder .. "/Fits")
        if ok and files then
            for _, f in ipairs(files) do local n = tostring(f):match("([^/\\]+)%.json$"); if n then names[#names + 1] = n end end
        end
    end
    if #names == 0 and ZM.Settings.fitIndex then for _, n in ipairs(ZM.Settings.fitIndex) do if isfile(ZM.Fits.path(n)) then names[#names + 1] = n end end end
    table.sort(names)
    return names
end
function ZM.Fits.save(name)
    name = cleanName(name)
    if name == "" then name = "ZM Fit " .. (#ZM.Fits.list() + 1) end
    local fit = ZM.capture(LP.Character)
    if not fit then notify("Could not read your avatar", "bad"); return end
    fit.name = name; fit.saved = os.time()
    if not hasFS then notify("Executor can't save files", "bad"); return end
    writeJSON(ZM.Fits.path(name), fit)
    local idx = ZM.Settings.fitIndex or {}
    local has = false; for _, n in ipairs(idx) do if n == name then has = true end end
    if not has then idx[#idx + 1] = name end
    ZM.Settings.fitIndex = idx; saveSettings()
    notify("Saved: " .. name .. " (" .. #fit.accessories .. " items)")
    return name
end
function ZM.Fits.load(name) return readJSON(ZM.Fits.path(name)) end
function ZM.Fits.delete(name)
    if delfile and isfile(ZM.Fits.path(name)) then pcall(delfile, ZM.Fits.path(name)) end
    local idx = ZM.Settings.fitIndex or {}
    for i = #idx, 1, -1 do if idx[i] == name then table.remove(idx, i) end end
    ZM.Settings.fitIndex = idx; saveSettings()
end

-- Fit Saver UI (used in the hub tab and in the phone app)
ZM.UI = {}
function ZM.UI.fits(parent, compact)
    local root = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0) }, parent)
    local nameBox = input(root, "Fit name (optional)", UDim2.new(1, -92, 0, 34), UDim2.fromOffset(0, 0))
    local cardsHolder = new("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -76), Position = UDim2.fromOffset(0, 74), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3 }, root)
    local cnt = text(root, "0 saved fits", 11, C.dim, F.med, nil, UDim2.new(1, 0, 0, 14), UDim2.fromOffset(2, 42))
    local hint = text(root, "Tap a fit to wear it. Files are kept in the executor folder.", 10, C.dim, F.reg, nil, UDim2.new(1, 0, 0, 14), UDim2.fromOffset(2, 56))
    new("UIGridLayout", { CellSize = compact and UDim2.new(0.5, -6, 0, 104) or UDim2.new(0, 118, 0, 112), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, cardsHolder)
    pad(cardsHolder, 0, 2, 0, 14)
    local function refresh()
        for _, c in ipairs(cardsHolder:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
        local names = ZM.Fits.list()
        cnt.Text = #names .. (#names == 1 and " saved fit" or " saved fits")
        for i, n in ipairs(names) do
            local card = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = C.bg2, BorderSizePixel = 0, LayoutOrder = i }, cardsHolder)
            corner(card, 14); stroke(card, C.bg3, 1, 0.1)
            local ic = new("Frame", { BackgroundColor3 = C.bg0, Size = UDim2.new(1, -16, 0, 56), Position = UDim2.fromOffset(8, 8), BorderSizePixel = 0 }, card); corner(ic, 10)
            local sh = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(38, 38), Position = UDim2.new(0.5, -19, 0.5, -19) }, ic)
            local ico = ZM.Icon.shirt(sh, ACC.a, C.bg0)
            onTheme(function() for _, d in ipairs(ico:GetChildren()) do if d:IsA("Frame") and d.BackgroundColor3 ~= C.bg0 then d.BackgroundColor3 = ACC.a end end end)
            text(card, n, 11, C.text, F.bold, Enum.TextXAlignment.Center, UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 68))
            local meta = text(card, "tap to wear", 9, C.dim, F.reg, Enum.TextXAlignment.Center, UDim2.new(1, -10, 0, 12), UDim2.fromOffset(5, 83))
            local del = new("TextButton", { Text = "x", Font = F.black, TextSize = 12, TextColor3 = C.bad, BackgroundColor3 = C.bg0, Size = UDim2.fromOffset(20, 20), Position = UDim2.new(1, -24, 0, 4), AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 3 }, card)
            round(del)
            del.Activated:Connect(function() ZM.Fits.delete(n); refresh(); notify("Deleted " .. n) end)
            card.Activated:Connect(function()
                local fit = ZM.Fits.load(n)
                if fit then meta.Text = "wearing..."; if ZM.wear(fit) then notify("Wearing " .. n) end; task.delay(1.5, function() if meta.Parent then meta.Text = "tap to wear" end end) else notify("File missing", "bad") end
            end)
        end
    end
    local save = button(root, "SAVE", UDim2.fromOffset(84, 34), UDim2.new(1, -84, 0, 0), function()
        local n = ZM.Fits.save(nameBox.Text); nameBox.Text = ""; refresh()
    end, true)
    refresh()
    return { root = root, refresh = refresh }
end

----------------------------------------------------------------- CHAT (relay based, hub users only)
ZM.Chat = { log = { s = {}, g = {} }, seen = {}, subs = {}, uis = {}, crew = {}, lastId = nil, online = false, unread = 0, lastSend = 0 }
local Chat = ZM.Chat
local JOB = (game.JobId ~= "" and game.JobId) or "local"
local function str(v, n) if type(v) ~= "string" then return nil end return v:sub(1, n) end

function Chat.add(m)
    if Chat.seen[m.k] then return end
    Chat.seen[m.k] = true
    if m.ty == "h" then Chat.crew[m.u] = os.time(); return end
    if m.ch == "s" and m.job ~= JOB then return end
    local lg = Chat.log[m.ch]; if not lg then return end
    lg[#lg + 1] = m
    if #lg > 120 then table.remove(lg, 1) end
    for _, fn in ipairs(Chat.subs) do pcall(fn, m) end
    if m.uid ~= LP.UserId then
        local any = false
        for _, ui in ipairs(Chat.uis) do if ui.root.Parent and isShown(ui.root) then any = true end end
        if not any and (os.time() - (m.ts or 0)) < 60 then Chat.unread = Chat.unread + 1; notify(m.d .. ": " .. m.t:sub(1, 40)) end
    end
end

function Chat.send(ch, txt)
    txt = tostring(txt or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if txt == "" then return end
    if tick() - Chat.lastSend < 1.2 then notify("Slow down", "bad"); return end
    Chat.lastSend = tick()
    local m = { k = HttpService:GenerateGUID(false), u = LP.Name, d = LP.DisplayName, uid = LP.UserId, t = txt:sub(1, 200), ts = os.time(), ch = ch, job = JOB }
    Chat.add(m)
    if httpreq then
        spawn(function() pcall(httpreq, { Url = CFG.Relay .. "/" .. CFG.Room, Method = "POST", Headers = { ["Content-Type"] = "text/plain" }, Body = HttpService:JSONEncode(m) }) end)
    else notify("No http support - message stays on your screen", "bad") end
end

local function pollOnce()
    if not httpreq then return end
    local ok, res = pcall(httpreq, { Url = CFG.Relay .. "/" .. CFG.Room .. "/json?poll=1&since=" .. (Chat.lastId or "20m"), Method = "GET" })
    if not ok or not res or res.StatusCode ~= 200 or type(res.Body) ~= "string" then Chat.online = false; return end
    Chat.online = true
    for line in res.Body:gmatch("[^\r\n]+") do
        local ok2, ev = pcall(function() return HttpService:JSONDecode(line) end)
        if ok2 and type(ev) == "table" and ev.event == "message" then
            if ev.id then Chat.lastId = ev.id end
            local ok3, m = pcall(function() return HttpService:JSONDecode(ev.message) end)
            if ok3 and type(m) == "table" and str(m.k, 64) and str(m.u, 32) then
                m.k = str(m.k, 64); m.u = str(m.u, 32); m.d = str(m.d, 32) or m.u; m.t = str(m.t, 200) or ""
                m.job = str(m.job, 64); m.ch = (m.ch == "g") and "g" or "s"; m.uid = tonumber(m.uid) or 0; m.ts = tonumber(m.ts) or 0
                if m.ty == "h" or m.t ~= "" then pcall(Chat.add, m) end
            end
        end
    end
end
spawn(function()
    task.wait(2)
    if httpreq then
        pcall(httpreq, { Url = CFG.Relay .. "/" .. CFG.Room, Method = "POST", Headers = { ["Content-Type"] = "text/plain" },
            Body = HttpService:JSONEncode({ k = HttpService:GenerateGUID(false), ty = "h", u = LP.Name, d = LP.DisplayName, uid = LP.UserId, ts = os.time(), ch = "g", t = "" }) })
    end
    while ZM.Alive do
        pollOnce()
        local active = false
        for _, ui in ipairs(Chat.uis) do if ui.root.Parent and isShown(ui.root) then active = true end end
        task.wait(active and 5 or 14)
    end
end)
Chat.subs[#Chat.subs + 1] = function(m)   -- spaceship terminal feed
    if m.ch ~= "s" then return end
    local lines = {}
    local lg = Chat.log.s
    for i = math.max(1, #lg - 5), #lg do lines[#lines + 1] = lg[i].d .. ": " .. lg[i].t end
    ZM.Ship.setFeed(lines)
end

local thumbCache = {}
local function headshot(uid, img)
    if thumbCache[uid] then img.Image = thumbCache[uid]; return end
    spawn(function()
        local ok, url = pcall(function() return Players:GetUserThumbnailAsync(uid, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48) end)
        if ok and url then thumbCache[uid] = url; if img.Parent then img.Image = url end end
    end)
end

function ZM.UI.chat(parent)
    local root = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0) }, parent)
    local ui = { root = root, ch = "s", frames = {} }
    local tabs = {}
    local function showCh(ch)
        ui.ch = ch
        for c, f in pairs(ui.frames) do f.Visible = (c == ch) end
        for c, b in pairs(tabs) do
            b.BackgroundColor3 = (c == ch) and ACC.a or C.bg3; b.TextColor3 = (c == ch) and C.bg0 or C.text
        end
    end
    tabs.s = button(root, "SERVER", UDim2.fromOffset(80, 26), UDim2.fromOffset(0, 0), function() showCh("s") end)
    tabs.g = button(root, "GLOBAL", UDim2.fromOffset(80, 26), UDim2.fromOffset(86, 0), function() showCh("g") end)
    local dot = frame(root, UDim2.fromOffset(8, 8), UDim2.new(1, -10, 0, 9), C.bad); round(dot)
    local st = text(root, "offline", 10, C.dim, F.med, Enum.TextXAlignment.Right, UDim2.fromOffset(70, 12), UDim2.new(1, -86, 0, 7))
    spawn(function() while root.Parent do dot.BackgroundColor3 = Chat.online and C.good or C.bad; st.Text = Chat.online and "live" or (httpreq and "connecting" or "local only"); task.wait(1) end end)
    for _, ch in ipairs({ "s", "g" }) do
        local sf = new("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -72), Position = UDim2.fromOffset(0, 32), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3, Visible = false }, root)
        list(sf, 8); pad(sf, 0, 2, 4, 6)
        ui.frames[ch] = sf
    end
    local function bubble(m)
        local sf = ui.frames[m.ch]; if not sf then return end
        local role = ZM.roleOf and nil
        local own = OWNERSET[(m.u or ""):lower()]
        local b = new("Frame", { BackgroundColor3 = C.bg2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, LayoutOrder = #sf:GetChildren() }, sf)
        corner(b, 12); pad(b, 8, 6, 8, 7)
        if own then local s = stroke(b, ACC.a, 1.2, 0.35) end
        local av = new("ImageLabel", { BackgroundColor3 = C.bg0, Size = UDim2.fromOffset(28, 28), BorderSizePixel = 0 }, b); round(av); headshot(m.uid, av)
        local col = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -36, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, b)
        list(col, 1)
        local nm = text(col, (own and "[OWNER] " or "") .. m.d .. "  @" .. m.u, 10, own and ACC.b or (m.uid == LP.UserId and C.ice or C.dim), F.bold, nil, UDim2.new(1, 0, 0, 13))
        local body = new("TextLabel", { Text = m.t, Font = F.med, TextSize = 13, TextColor3 = C.text, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, RichText = false, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, col)
        local kids = sf:GetChildren(); local cnt = 0
        for _, k in ipairs(kids) do if k:IsA("Frame") then cnt = cnt + 1 end end
        if cnt > 80 then for _, k in ipairs(kids) do if k:IsA("Frame") then k:Destroy(); break end end end
        task.defer(function() if sf.Parent then sf.CanvasPosition = Vector2.new(0, sf.AbsoluteCanvasSize.Y) end end)
    end
    for _, ch in ipairs({ "s", "g" }) do for _, m in ipairs(Chat.log[ch]) do bubble(m) end end
    Chat.subs[#Chat.subs + 1] = function(m) if root.Parent then bubble(m) end end
    Chat.uis[#Chat.uis + 1] = ui
    local box = input(root, "Message the crew ...", UDim2.new(1, -52, 0, 34), UDim2.new(0, 0, 1, -34))
    box.TextSize = 13
    local function send() local t = box.Text; box.Text = ""; Chat.send(ui.ch, t) end
    box.FocusLost:Connect(function(enter) if enter then send() end end)
    button(root, ">", UDim2.fromOffset(44, 34), UDim2.new(1, -44, 1, -34), send, true)
    onTheme(function() showCh(ui.ch) end)
    return ui
end

----------------------------------------------------------------- PHONE BRIDGE  (apps inside the Life Together phone)
ZM.Phone = { frame = nil, sg = nil, appFrames = {}, current = nil, injected = {} }
local AppsGui = new("ScreenGui", { Name = "ZM_Apps", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 9000 })
AppsGui.Parent = guiParent(); track(AppsGui)

local host = new("Frame", { Visible = false, BackgroundColor3 = C.bg0, BorderSizePixel = 0, ClipsDescendants = true, Size = UDim2.fromOffset(318, 680) }, AppsGui)
corner(host, 30); accentStroke(host, 2)
local hostTop = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 44) }, host)
local hostIcon = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(14, 14) }, hostTop)
local hostTitle = text(hostTop, "ZM", 14, C.text, F.head, nil, UDim2.new(1, -60, 0, 18), UDim2.fromOffset(48, 19))
local content = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -24, 1, -92), Position = UDim2.fromOffset(12, 50) }, host)
local homeBtn = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromOffset(112, 22), Position = UDim2.new(0.5, -56, 1, -32), BorderSizePixel = 0 }, host)
round(homeBtn); accentFill(homeBtn)
local hl = frame(homeBtn, UDim2.fromOffset(30, 4), UDim2.new(0.5, -15, 0.5, -2), C.bg0); round(hl)

local APPS = {
    { id = "fits", name = "Outfits", kind = "shirt", build = function(p) ZM.UI.fits(p, true) end },
    { id = "comms", name = "Comms", kind = "ship", build = function(p) ZM.UI.chat(p) end },
}
local function appIcon(app, parent, size, pos) return ZM.Icon.tile(parent, app.kind, size, pos) end

local function phoneRect()
    local vp = Camera.ViewportSize
    if ZM.Phone.frame and ZM.Phone.frame.Parent then
        local f, sg = ZM.Phone.frame, ZM.Phone.sg
        local inset = (sg and not sg.IgnoreGuiInset) and GuiService:GetGuiInset() or Vector2.new(0, 0)
        local p, s = f.AbsolutePosition + inset, f.AbsoluteSize
        return Vector2.new(p.X + 5, p.Y + 5), Vector2.new(s.X - 10, s.Y - 10), true
    end
    local h = math.min(vp.Y - 16, 700); local w = math.min(h * 0.47, 340)
    return Vector2.new(vp.X - w - 12, 8), Vector2.new(w, h), false
end

function ZM.Phone.close()
    ZM.Phone.current = nil; host.Visible = false
end
function ZM.Phone.open(id)
    local app; for _, a in ipairs(APPS) do if a.id == id then app = a end end
    if not app then return end
    if not ZM.Phone.appFrames[id] then
        local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Visible = false }, content)
        ZM.Phone.appFrames[id] = f; pcall(app.build, f)
    end
    for k, f in pairs(ZM.Phone.appFrames) do f.Visible = (k == id) end
    for _, c in ipairs(hostIcon:GetChildren()) do c:Destroy() end
    appIcon(app, hostIcon, UDim2.new(1, 0, 1, 0))
    hostTitle.Text = app.name:upper()
    ZM.Phone.current = id
    local pos, size = phoneRect()
    host.Position = UDim2.fromOffset(pos.X, pos.Y); host.Size = UDim2.fromOffset(size.X, size.Y)
    host.Visible = true
end
homeBtn.Activated:Connect(ZM.Phone.close)

-- left-of-phone dock (always works)
local dock = new("Frame", { Visible = false, BackgroundColor3 = C.bg1, Size = UDim2.fromOffset(60, 22 + #APPS * 54), BorderSizePixel = 0 }, AppsGui)
corner(dock, 18); accentStroke(dock, 1.6)
text(dock, "ZM", 10, ACC.a, F.head, Enum.TextXAlignment.Center, UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 5))
for i, app in ipairs(APPS) do
    local t = appIcon(app, dock, UDim2.fromOffset(44, 44), UDim2.fromOffset(8, 22 + (i - 1) * 54))
    local hit = new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), ZIndex = 5 }, t)
    hit.Activated:Connect(function() if ZM.Phone.current == app.id then ZM.Phone.close() else ZM.Phone.open(app.id) end end)
end

local PHONE_WORDS = { Friends = 1, Players = 1, ["Global Chat"] = 1, Outfits = 1, Settings = 1, Messages = 1, Chats = 1, Chat = 1 }
local function findPhone()
    local vp = Camera.ViewportSize
    for _, sg in ipairs(PG:GetChildren()) do
        if sg:IsA("ScreenGui") and sg.Enabled and not sg.Name:find("^ZM_") then
            for _, d in ipairs(sg:GetDescendants()) do
                if (d:IsA("TextLabel") or d:IsA("TextButton")) and PHONE_WORDS[d.Text] and isShown(d) then
                    local a = d.Parent
                    while a and a ~= sg do
                        if a:IsA("GuiObject") then
                            local s = a.AbsoluteSize
                            if s.Y > vp.Y * 0.6 and s.X < s.Y * 0.65 and s.X > vp.X * 0.1 then return a, sg end
                        end
                        a = a.Parent
                    end
                end
            end
        end
    end
end

local function injectTiles(phone)
    for _, d in ipairs(phone:GetDescendants()) do
        if d:IsA("UIGridLayout") and d.Parent then
            local par, kids = d.Parent, {}
            for _, k in ipairs(par:GetChildren()) do if k:IsA("GuiButton") and not k.Name:find("^ZM_") then kids[#kids + 1] = k end end
            if #kids >= 3 and not par:FindFirstChild("ZM_Tile_" .. APPS[1].id) then
                for i, app in ipairs(APPS) do
                    local t = kids[1]:Clone()
                    t.Name = "ZM_Tile_" .. app.id; t.LayoutOrder = 99990 + i; t.Visible = true
                    for _, c in ipairs(t:GetChildren()) do if not (c:IsA("UIAspectRatioConstraint") or c:IsA("UISizeConstraint")) then c:Destroy() end end
                    t.BackgroundTransparency = 1
                    if t:IsA("TextButton") then t.Text = "" end
                    if t:IsA("ImageButton") then t.Image = "" end
                    appIcon(app, t, UDim2.new(0.78, 0, 0.78, 0), UDim2.new(0.11, 0, 0, 0))
                    text(t, app.name, 11, Color3.new(1, 1, 1), F.bold, Enum.TextXAlignment.Center, UDim2.new(1, 0, 0, 14), UDim2.new(0, 0, 0.8, 0))
                    t.Activated:Connect(function() ZM.Phone.open(app.id) end)
                    t.Parent = par
                end
                return true
            end
        end
    end
end

local acc = 0
bind(RunService.Heartbeat, function(dt)
    acc = acc + dt
    if acc < 0.15 then return end
    local frameCount = acc; acc = 0
    local f = ZM.Phone.frame
    if f and (not f.Parent or not isShown(f)) then ZM.Phone.frame = nil; f = nil end
    if not f then
        ZM.Phone.scanT = (ZM.Phone.scanT or 0) + frameCount
        if ZM.Phone.scanT > 1.2 then
            ZM.Phone.scanT = 0
            local pf, psg = findPhone()
            if pf then ZM.Phone.frame, ZM.Phone.sg = pf, psg; pcall(injectTiles, pf) end
        end
    end
    f = ZM.Phone.frame
    local pos, size, real = phoneRect()
    if f then
        dock.Visible = true
        local dx = pos.X - 70
        dock.Position = UDim2.fromOffset(math.max(4, dx), pos.Y + size.Y * 0.3)
    else
        dock.Visible = ZM.Phone.standalone and true or false
        if dock.Visible then dock.Position = UDim2.fromOffset(pos.X - 70, pos.Y + size.Y * 0.3) end
    end
    if host.Visible then
        if not f and not ZM.Phone.standalone then ZM.Phone.close() else
            host.Position = UDim2.fromOffset(pos.X, pos.Y); host.Size = UDim2.fromOffset(size.X, size.Y)
        end
    end
end)
function ZM.Phone.toggleStandalone()
    ZM.Phone.standalone = not ZM.Phone.standalone
    if not ZM.Phone.standalone then ZM.Phone.close() end
    notify(ZM.Phone.standalone and "ZM phone dock on" or "ZM phone dock off")
end

----------------------------------------------------------------- WORLD / PLAYER features
ZM.F = { noclip = false, fly = false, infjump = false, flySpeed = 60, antivoid = false, fullbright = false }
local function char() return LP.Character end
local function hum() local c = LP.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function hrp() local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart") end

bind(RunService.Stepped, function()
    if ZM.F.noclip and LP.Character then
        for _, p in ipairs(LP.Character:GetDescendants()) do if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end end
    end
end)
bind(UIS.JumpRequest, function() if ZM.F.infjump then local h = hum(); if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end end end)
local flyBV
bind(RunService.Heartbeat, function()
    local r, h = hrp(), hum()
    if ZM.F.fly and r and h then
        if not flyBV or flyBV.Parent ~= r then
            if flyBV then flyBV:Destroy() end
            flyBV = new("BodyVelocity", { MaxForce = Vector3.new(1e9, 1e9, 1e9), Velocity = Vector3.new() }, r)
        end
        local md = h.MoveDirection
        if md.Magnitude > 0.05 then
            local look = Camera.CFrame.LookVector
            local flat = Vector3.new(look.X, 0, look.Z); flat = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1)
            local fwd = md:Dot(flat)
            flyBV.Velocity = md * ZM.F.flySpeed + Vector3.new(0, look.Y * fwd * ZM.F.flySpeed, 0)
        else flyBV.Velocity = Vector3.new() end
    elseif flyBV then flyBV:Destroy(); flyBV = nil end
end)
pcall(function()
    local vu = game:GetService("VirtualUser")
    bind(LP.Idled, function() vu:CaptureController(); vu:ClickButton2(Vector2.new()) end)
end)

local fbOld
local function setFullbright(on)
    ZM.F.fullbright = on
    if on then
        fbOld = fbOld or { Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd, Lighting.GlobalShadows, Lighting.Ambient }
        Lighting.Brightness = 2; Lighting.FogEnd = 1e6; Lighting.GlobalShadows = false; Lighting.Ambient = Color3.fromRGB(170, 170, 170)
    elseif fbOld then
        Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd, Lighting.GlobalShadows, Lighting.Ambient = fbOld[1], fbOld[2], fbOld[3], fbOld[4], fbOld[5]; fbOld = nil
    end
end
local function serverHop()
    if not httpreq then notify("Executor has no http", "bad"); return end
    notify("Searching servers ...")
    spawn(function()
        local ok, res = pcall(httpreq, { Url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100", Method = "GET" })
        if not ok or not res or not res.Body then notify("Server list failed", "bad"); return end
        local ok2, data = pcall(function() return HttpService:JSONDecode(res.Body) end)
        if ok2 and data and data.data then
            for _, s in ipairs(data.data) do
                if s.id ~= game.JobId and s.playing and s.maxPlayers and s.playing < s.maxPlayers - 1 then
                    pcall(function() TeleportSvc:TeleportToPlaceInstance(game.PlaceId, s.id, LP) end); return
                end
            end
        end
        notify("No other server found", "bad")
    end)
end

----------------------------------------------------------------- HUB WINDOW
local Hub = { tabs = {}, pages = {}, current = nil }
ZM.Hub = Hub
local panel, orb, tabInfo

local function buildHub()
    local vp = Camera.ViewportSize
    local panelW, panelH = 580, 340
    panel = new("Frame", { Name = "Panel", Size = UDim2.fromOffset(panelW, panelH), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 78, 0.5, 0), BackgroundColor3 = C.bg0, BorderSizePixel = 0, Visible = false, ClipsDescendants = false }, Root)
    corner(panel, 18)
    new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(16, 18, 36), Color3.fromRGB(5, 6, 12)), Rotation = 65 }, panel)
    local us = new("UIScale", { Scale = 1 }, panel)
    local function fit() us.Scale = math.clamp(math.min((Camera.ViewportSize.X - 110) / panelW, (Camera.ViewportSize.Y - 24) / panelH), 0.55, 1.1) end
    fit(); bind(Camera:GetPropertyChangedSignal("ViewportSize"), fit)
    local _, sg = accentStroke(panel, 1.8)
    bind(RunService.RenderStepped, function() if panel.Visible then sg.Rotation = (tick() * 45) % 360 end end)
    -- corner brackets
    for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
        local ax, ay = c[1], c[2]
        local h = frame(panel, UDim2.fromOffset(16, 2), UDim2.new(ax, ax == 0 and -4 or -12, ay, ay == 0 and -4 or 2), Color3.new(1, 1, 1)); accentFill(h)
        local v = frame(panel, UDim2.fromOffset(2, 16), UDim2.new(ax, ax == 0 and -4 or 0, ay, ay == 0 and -4 or -12), Color3.new(1, 1, 1)); accentFill(v)
        h.ZIndex = 5; v.ZIndex = 5
    end

    -- header
    local head = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 48) }, panel)
    draggable(head, panel)
    logoImage(head, UDim2.fromOffset(32, 32), UDim2.fromOffset(14, 8))
    local title = text(head, "ZM HUB", 16, Color3.new(1, 1, 1), F.head, nil, UDim2.fromOffset(110, 20), UDim2.fromOffset(54, 5))
    local tg = new("UIGradient", {}, title)
    onTheme(function() tg.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, ACC.a), ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, ACC.a) }) end)
    bind(RunService.RenderStepped, function() if panel.Visible then tg.Offset = Vector2.new(math.sin(tick() * 1.5) * 0.6, 0) end end)
    text(head, "ZERO MERCY  " .. CFG.Version, 9, C.dim, F.bold, nil, UDim2.fromOffset(150, 12), UDim2.fromOffset(55, 27))
    local chip = text(head, "", 10, C.ice, F.bold, Enum.TextXAlignment.Right, UDim2.fromOffset(150, 14), UDim2.new(1, -230, 0, 17))
    local fpsT, frames = 60, 0
    bind(RunService.RenderStepped, function(dt) fpsT = fpsT * 0.95 + (1 / math.max(dt, 1e-3)) * 0.05 end)
    spawn(function()
        while ZM.Alive do
            local ping = 0
            pcall(function() ping = math.floor(game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()) end)
            chip.Text = math.floor(fpsT) .. " fps   " .. ping .. " ms"; task.wait(1)
        end
    end)
    local function hbtn(txt, x, cb)
        local b = new("TextButton", { Text = txt, Font = F.black, TextSize = 14, TextColor3 = C.text, BackgroundColor3 = C.bg3, Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, x, 0, 10), AutoButtonColor = false, BorderSizePixel = 0 }, head)
        round(b); b.Activated:Connect(cb); return b
    end
    hbtn("-", -70, function() Hub.hide() end)
    local xb = hbtn("x", -38, function() Hub.hide() end); xb.TextColor3 = C.bad
    local sep = frame(panel, UDim2.new(1, -28, 0, 1), UDim2.fromOffset(14, 47), Color3.new(1, 1, 1)); accentFill(sep); sep.BackgroundTransparency = 0.6

    -- rail
    local rail = new("Frame", { BackgroundColor3 = C.bg1, Size = UDim2.new(0, 70, 1, -64), Position = UDim2.fromOffset(10, 54), BorderSizePixel = 0 }, panel)
    corner(rail, 14); list(rail, 4); pad(rail, 4, 6, 4, 6)
    local area = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -96, 1, -64), Position = UDim2.fromOffset(86, 54) }, panel)
    Hub.area = area

    local function addTab(name, emoji, build, scroll)
        local b = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = C.bg2, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), BorderSizePixel = 0, LayoutOrder = #Hub.tabs + 1 }, rail)
        corner(b, 10)
        text(b, emoji, 15, C.text, F.bold, Enum.TextXAlignment.Center, UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 3))
        local lb = text(b, name, 9, C.dim, F.bold, Enum.TextXAlignment.Center, UDim2.new(1, 0, 0, 11), UDim2.fromOffset(0, 24))
        local bar = frame(b, UDim2.fromOffset(3, 0), UDim2.new(0, 0, 0.5, 0), ACC.a); round(bar)
        onTheme(function() bar.BackgroundColor3 = ACC.a end)
        local pg = scroll and page(area) or new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Visible = false }, area)
        pcall(build, pg)
        Hub.tabs[name] = { btn = b, lb = lb, bar = bar, pg = pg }
        Hub.tabs[#Hub.tabs + 1] = name
        b.Activated:Connect(function() Hub.select(name) end)
    end
    function Hub.select(name)
        for _, n in ipairs(Hub.tabs) do
            local t = Hub.tabs[n]; local on = (n == name)
            t.pg.Visible = on
            tw(t.btn, 0.15, { BackgroundTransparency = on and 0.1 or 1 })
            t.lb.TextColor3 = on and ACC.b or C.dim
            tw(t.bar, 0.15, { Size = UDim2.fromOffset(3, on and 22 or 0), Position = UDim2.new(0, 0, 0.5, on and -11 or 0) })
        end
        Hub.current = name
        if name == "Comms" then Chat.unread = 0 end
    end

    -------- HOME
    addTab("Home", "🏠", function(p)
        local card = frame(p, UDim2.new(1, 0, 0, 92), nil, C.bg2); corner(card, 14); accentStroke(card, 1)
        local av = new("ImageLabel", { BackgroundColor3 = C.bg0, Size = UDim2.fromOffset(62, 62), Position = UDim2.fromOffset(14, 15), BorderSizePixel = 0 }, card); round(av); stroke(av, ACC.a, 2)
        headshot(LP.UserId, av)
        text(card, "Welcome back", 11, C.dim, F.med, nil, UDim2.new(1, -100, 0, 14), UDim2.fromOffset(90, 14))
        local nm = text(card, LP.DisplayName, 20, C.text, F.black, nil, UDim2.new(1, -100, 0, 26), UDim2.fromOffset(90, 28))
        text(card, "@" .. LP.Name, 11, C.ice, F.bold, nil, UDim2.new(1, -100, 0, 14), UDim2.fromOffset(90, 56))
        local role = ZM.roleOf(LP)
        if role then
            local rt = text(card, role == "owner" and "ULTRA INSTINCT OWNER" or "ZM STAFF", 9, C.bg0, F.black, Enum.TextXAlignment.Center, UDim2.fromOffset(130, 18), UDim2.new(1, -144, 0, 12)); rt.BackgroundTransparency = 0; rt.BackgroundColor3 = Color3.new(1, 1, 1); corner(rt, 9); accentFill(rt)
        end
        local grid = frame(p, UDim2.new(1, 0, 0, 56), nil, C.bg0, 1)
        new("UIGridLayout", { CellSize = UDim2.new(0.25, -6, 1, 0), CellPadding = UDim2.fromOffset(8, 0), FillDirectionMaxCells = 4 }, grid)
        local function chipc(a, b)
            local c = frame(grid, UDim2.new(), nil, C.bg2); corner(c, 10)
            text(c, a, 9, C.dim, F.bold, Enum.TextXAlignment.Center, UDim2.new(1, 0, 0, 12), UDim2.fromOffset(0, 8))
            local v = text(c, b, 13, ACC.a, F.head, Enum.TextXAlignment.Center, UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 26)); themedText(v); return v
        end
        chipc("STATUS", "ONLINE"); chipc("VERSION", CFG.Version); chipc("EDITION", CFG.Edition)
        local crewV = chipc("CREW SEEN", "0")
        spawn(function() while p.Parent do local n = 0; for _ in pairs(Chat.crew) do n = n + 1 end; crewV.Text = tostring(n); task.wait(3) end end)
        section(p, "QUICK LAUNCH")
        local row = frame(p, UDim2.new(1, 0, 0, 34), nil, C.bg0, 1)
        new("UIGridLayout", { CellSize = UDim2.new(0.25, -6, 1, 0), CellPadding = UDim2.fromOffset(8, 0) }, row)
        button(row, "SPACESHIP", UDim2.new(), nil, function() ZM.Ship.board() end, true)
        button(row, "COMMS", UDim2.new(), nil, function() Hub.select("Comms") end)
        button(row, "MY FITS", UDim2.new(), nil, function() Hub.select("Fits") end)
        button(row, "PHONE DOCK", UDim2.new(), nil, function() ZM.Phone.toggleStandalone() end)
        local dc = frame(p, UDim2.new(1, 0, 0, 46), nil, C.bg2); corner(dc, 12)
        text(dc, "JOIN DISCORD", 11, C.text, F.black, nil, UDim2.new(0.6, 0, 0, 14), UDim2.fromOffset(12, 7))
        text(dc, CFG.Discord, 10, C.ice, F.med, nil, UDim2.new(0.7, 0, 0, 14), UDim2.fromOffset(12, 24))
        button(dc, "COPY", UDim2.fromOffset(70, 28), UDim2.new(1, -82, 0.5, -14), function() copy(CFG.Discord) end, true)
    end, true)

    -------- PLAYER
    addTab("Player", "👤", function(p)
        section(p, "MOVEMENT")
        local h = hum()
        stepper(p, "Walk speed", 8, 200, 4, h and h.WalkSpeed or 16, function(v) local x = hum(); if x then x.WalkSpeed = v end end)
        stepper(p, "Jump power", 20, 300, 10, h and (h.UseJumpPower and h.JumpPower or 50) or 50, function(v) local x = hum(); if x then x.UseJumpPower = true; x.JumpPower = v end end)
        stepper(p, "Field of view", 40, 120, 5, 70, function(v) Camera.FieldOfView = v end)
        stepper(p, "Fly speed", 20, 200, 10, 60, function(v) ZM.F.flySpeed = v end)
        section(p, "ABILITIES")
        toggle(p, "Fly", "Move toward where the camera looks", false, function(v) ZM.F.fly = v end)
        toggle(p, "Noclip", "Walk through walls", false, function(v) ZM.F.noclip = v end)
        toggle(p, "Infinite jump", "Jump again in the air", false, function(v) ZM.F.infjump = v end)
        toggle(p, "Anti void", "Falling out of the map cannot kill you", false, function(v) pcall(function() workspace.FallenPartsDestroyHeight = v and -1e5 or -500 end) end)
    end, true)

    -------- AVATAR
    addTab("Avatar", "🧬", function(p)
        local top = frame(p, UDim2.new(1, 0, 0, 34), nil, C.bg0, 1)
        local sb = input(top, "Search players ...", UDim2.new(1, -184, 1, 0))
        button(top, "RESET", UDim2.fromOffset(86, 34), UDim2.new(1, -176, 0, 0), function() if ZM.origFit then ZM.wear(ZM.origFit); notify("Avatar reset") end end)
        button(top, "SAVE MINE", UDim2.fromOffset(86, 34), UDim2.new(1, -86, 0, 0), function() ZM.Fits.save(""); if Hub.fitsUI then Hub.fitsUI.refresh() end end, true)
        local holder = frame(p, UDim2.new(1, 0, 0, 0), nil, C.bg0, 1); holder.AutomaticSize = Enum.AutomaticSize.Y
        list(holder, 6)
        local rows = {}
        local function rebuild()
            for _, r in pairs(rows) do r:Destroy() end; rows = {}
            local q = sb.Text:lower()
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl ~= LP and (q == "" or pl.Name:lower():find(q, 1, true) or pl.DisplayName:lower():find(q, 1, true)) then
                    local r = frame(holder, UDim2.new(1, 0, 0, 46), nil, C.bg2); corner(r, 10)
                    local a = new("ImageLabel", { BackgroundColor3 = C.bg0, Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(8, 7), BorderSizePixel = 0 }, r); round(a); headshot(pl.UserId, a)
                    text(r, pl.DisplayName, 12, C.text, F.bold, nil, UDim2.new(1, -210, 0, 15), UDim2.fromOffset(46, 7))
                    text(r, "@" .. pl.Name, 9, C.dim, F.med, nil, UDim2.new(1, -210, 0, 12), UDim2.fromOffset(46, 24))
                    button(r, "COPY", UDim2.fromOffset(52, 28), UDim2.new(1, -170, 0.5, -14), function()
                        local fit = ZM.capture(pl.Character)
                        if fit then if ZM.wear(fit) then notify("Copied " .. pl.DisplayName) end else notify("Cannot read that avatar", "bad") end
                    end, true)
                    button(r, "TP", UDim2.fromOffset(38, 28), UDim2.new(1, -112, 0.5, -14), function()
                        local a2, b2 = hrp(), pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
                        if a2 and b2 then a2.CFrame = b2.CFrame * CFrame.new(0, 0, 3) end
                    end)
                    local spec = button(r, "SPEC", UDim2.fromOffset(44, 28), UDim2.new(1, -68, 0.5, -14), function()
                        if Camera.CameraSubject and pl.Character and pl.Character:FindFirstChildOfClass("Humanoid") and Camera.CameraSubject ~= pl.Character:FindFirstChildOfClass("Humanoid") then
                            Camera.CameraSubject = pl.Character:FindFirstChildOfClass("Humanoid")
                        else Camera.CameraSubject = hum() end
                    end)
                    rows[#rows + 1] = r
                end
            end
        end
        sb:GetPropertyChangedSignal("Text"):Connect(rebuild)
        bind(Players.PlayerAdded, function() task.wait(1); rebuild() end); bind(Players.PlayerRemoving, function() task.wait(0.2); rebuild() end)
        rebuild()
    end, true)

    -------- FITS
    addTab("Fits", "👕", function(p) Hub.fitsUI = ZM.UI.fits(p, false) end, false)

    -------- COMMS
    addTab("Comms", "🚀", function(p)
        local bar = frame(p, UDim2.new(1, 0, 0, 30), nil, C.bg0, 1)
        text(bar, "SPACESHIP COMMS", 11, ACC.a, F.head, nil, UDim2.new(0.5, 0, 0, 30));
        button(bar, "BOARD SHIP", UDim2.fromOffset(92, 26), UDim2.new(1, -190, 0, 2), function() ZM.Ship.board() end, true)
        button(bar, "GROUND", UDim2.fromOffset(86, 26), UDim2.new(1, -92, 0, 2), function() ZM.Ship.leave() end)
        local holder = frame(p, UDim2.new(1, 0, 1, -38), UDim2.fromOffset(0, 36), C.bg0, 1)
        ZM.UI.chat(holder)
    end, false)

    -------- WORLD
    addTab("World", "🌍", function(p)
        section(p, "SPACESHIP")
        toggle(p, "Show spaceship", "A command ship hovering above you (visible on your screen)", false, function(v)
            if v then ZM.Ship.build() elseif ZM.Ship.model then ZM.Ship.model:Destroy(); ZM.Ship.model = nil end
        end)
        local r1 = frame(p, UDim2.new(1, 0, 0, 34), nil, C.bg0, 1)
        new("UIGridLayout", { CellSize = UDim2.new(1 / 3, -6, 1, 0), CellPadding = UDim2.fromOffset(8, 0) }, r1)
        button(r1, "SUMMON OVER ME", UDim2.new(), nil, function() ZM.Ship.build(); notify("Ship summoned") end)
        button(r1, "BOARD", UDim2.new(), nil, function() ZM.Ship.board() end, true)
        button(r1, "BACK DOWN", UDim2.new(), nil, function() ZM.Ship.leave() end)
        section(p, "WORLD")
        toggle(p, "Fullbright", "Remove darkness and fog", false, setFullbright)
        stepper(p, "Time of day", 0, 24, 1, math.floor(Lighting.ClockTime), function(v) Lighting.ClockTime = v end)
        section(p, "SERVER")
        local r2 = frame(p, UDim2.new(1, 0, 0, 34), nil, C.bg0, 1)
        new("UIGridLayout", { CellSize = UDim2.new(0.25, -6, 1, 0), CellPadding = UDim2.fromOffset(8, 0) }, r2)
        button(r2, "REJOIN", UDim2.new(), nil, function() pcall(function() TeleportSvc:Teleport(game.PlaceId, LP) end) end)
        button(r2, "SERVER HOP", UDim2.new(), nil, serverHop)
        button(r2, "JOB ID", UDim2.new(), nil, function() copy(game.JobId) end)
        button(r2, "GAME LINK", UDim2.new(), nil, function() copy("https://www.roblox.com/games/" .. game.PlaceId) end)
    end, true)

    -------- CONFIG
    addTab("Config", "⚙", function(p)
        section(p, "THEME")
        local tr = frame(p, UDim2.new(1, 0, 0, 44), nil, C.bg2); corner(tr, 12)
        local x = 14
        for _, nm in ipairs({ "Gold", "Ice", "Violet", "Crimson" }) do
            local sw = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = THEMES[nm].a, Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(x, 8), BorderSizePixel = 0 }, tr)
            round(sw); stroke(sw, Color3.new(1, 1, 1), 1.5, 0.4)
            text(tr, nm, 10, C.dim, F.bold, nil, UDim2.fromOffset(60, 12), UDim2.fromOffset(x + 36, 16))
            sw.Activated:Connect(function() setTheme(nm); notify("Theme: " .. nm) end)
            x = x + 112
        end
        section(p, "HUB")
        button(p, "REPLAY INTRO", UDim2.new(1, 0, 0, 34), nil, function()
            Hub.hide(); spawn(function() ZM.Intro(function() end); Hub.show() end)
        end)
        button(p, "UNLOAD ZM HUB", UDim2.new(1, 0, 0, 34), nil, function() env.ZMHUB_UNLOAD() end)
        text(p, "PC: RightShift toggles the hub. Phone: tap the logo orb.", 10, C.dim, F.reg, nil, UDim2.new(1, 0, 0, 14))
        text(p, "Titles: OWNER / ULTRA INSTINCT shows over the owner accounts for hub users.", 10, C.dim, F.reg, nil, UDim2.new(1, 0, 0, 14))
    end, true)

    -- launcher orb
    orb = new("Frame", { BackgroundColor3 = C.bg0, Size = UDim2.fromOffset(58, 58), Position = UDim2.new(0, 12, 0.5, -29), BorderSizePixel = 0, Visible = false }, Root)
    round(orb)
    local os_, og = accentStroke(orb, 3)
    logoImage(orb, UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4))
    bind(RunService.RenderStepped, function() if orb.Visible then og.Rotation = (tick() * 200) % 360 end end)
    local ob = new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), ZIndex = 5 }, orb)
    draggable(ob, orb)
    local downAt
    ob.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then downAt = i.Position end end)
    ob.InputEnded:Connect(function(i)
        if downAt and (i.Position - downAt).Magnitude < 8 then if panel.Visible then Hub.hide() else Hub.show() end end
        downAt = nil
    end)

    function Hub.show()
        orb.Visible = true
        if panel.Visible then return end
        panel.Visible = true; us.Scale = us.Scale * 0.85
        local target = math.clamp(math.min((Camera.ViewportSize.X - 110) / panelW, (Camera.ViewportSize.Y - 24) / panelH), 0.55, 1.1)
        tw(us, 0.3, { Scale = target }, Enum.EasingStyle.Back)
    end
    function Hub.hide() panel.Visible = false end
    ZM.openTab = function(name) Hub.show(); Hub.select(name) end
    Hub.select("Home")
end

bind(UIS.InputBegan, function(i, gp)
    if gp then return end
    if i.KeyCode == CFG.ToggleKey and panel and ZM.Hub.show then if panel.Visible then ZM.Hub.hide() else ZM.Hub.show() end end
end)

----------------------------------------------------------------- unload + boot
env.ZMHUB_UNLOAD = function()
    ZM.Alive = false
    for _, c in ipairs(ZM.Conns) do pcall(function() c:Disconnect() end) end
    for p in pairs(ZM.Titles.tags) do clearTag(p) end
    if ZM.Ship.model then pcall(function() ZM.Ship.model:Destroy() end) end
    if flyBV then pcall(function() flyBV:Destroy() end) end
    setFullbright(false)
    for _, o in ipairs(ZM.Objs) do pcall(function() o:Destroy() end) end
    local ig = guiParent():FindFirstChild("ZM_Intro"); if ig then ig:Destroy() end
    env.ZMHUB_UNLOAD = nil
end

spawn(function()
    if LP.Character then ZM.origFit = ZM.capture(LP.Character) end
    local ok = pcall(buildHub)
    if not ok then notify("Hub failed to build", "bad") end
    local iok = pcall(function() ZM.Intro(function() if ZM.Hub.show then ZM.Hub.show() end end) end)
    if not iok and ZM.Hub.show then ZM.Hub.show() end
    notify("ZM HUB " .. CFG.Version .. " ready")
end)
