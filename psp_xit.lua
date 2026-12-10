--[[
    PSP XIT | All-In-One (Client-Side)
    Version: v6.3 RAGE/LEGIT AIM PRO
    Credits: PSP XIT Team
    Discord: https://discord.gg/67WudqGEzG

    Aim Upgrades:
    - Aim sem botão (Activation: Always por padrão)
    - Modos: Always / HoldRMB / ToggleKey(V)
    - Prioridade: FOV / Distance / Health
    - Predição de movimento (Velocity lead)
    - Sticky lock + troca automática de alvo
    - Max distance + deadzone + team/visibility check
    - Parte alvo: Head / HumanoidRootPart / Nearest
    - Painel em cima, ESC abre, Z abre/fecha
]]

--==================== SERVICES ====================--
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")
local Camera = workspace.CurrentCamera
local LP = Players.LocalPlayer

--==================== FILE IO ====================--
local FS = {
    write = writefile or (syn and syn.writefile),
    read = readfile or (syn and syn.readfile),
    isfile = isfile or (syn and syn.isfile),
    isfolder = isfolder or (syn and syn.isfolder),
    makefolder = makefolder or (syn and syn.makefolder),
}
local CONFIG_DIR = "PSP_XIT"
local CONFIG_FILE = CONFIG_DIR .. "/config_v6_ragelegit.json"

local function canFS()
    return FS.write and FS.read and FS.isfile and FS.makefolder
end
local function ensureFolder()
    if not canFS() then return end
    local ok, exists = pcall(function() return FS.isfolder and FS.isfolder(CONFIG_DIR) end)
    if ok and not exists then pcall(function() FS.makefolder(CONFIG_DIR) end) end
end

--==================== UTILS ====================--
local function clamp(v,a,b) if v<a then return a end if v>b then return b end return v end
local function round(v) return math.floor(v + 0.5) end
local function safeDisconnect(c) if c then pcall(function() c:Disconnect() end) end end

local function notify(title, text, dur)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = title or "PSP XIT",
            Text = text or "",
            Duration = dur or 3
        })
    end)
end

local function copyText(text)
    if setclipboard then
        pcall(setclipboard, text)
        notify("PSP XIT", "Copiado: " .. tostring(text), 2)
    else
        notify("PSP XIT", "Clipboard indisponível.", 2)
    end
end

local function jsonEncode(tbl)
    local ok, res = pcall(function() return HttpService:JSONEncode(tbl) end)
    if ok then return res end
end
local function jsonDecode(str)
    local ok, res = pcall(function() return HttpService:JSONDecode(str) end)
    if ok and type(res) == "table" then return res end
end

local function isAlive(plr)
    local char = plr and plr.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    return hum and hrp and hum.Health > 0
end
local function getHRP(char) return char and char:FindFirstChild("HumanoidRootPart") end
local function getHum(char) return char and char:FindFirstChildOfClass("Humanoid") end
local function getHead(char) return char and char:FindFirstChild("Head") end

--==================== STATE ====================--
local State = {
    Master = true,
    UIVisible = true,
    Mode = "Legit", -- Legit / Rage

    UI = {
        MouseUnlock = true,
        PanelOpacity = 0,
        ShowMiniWhenClosed = true
    },

    ESP = {
        Enabled = true, Box = true, Name = true, Health = true, Distance = true,
        Tracer = false, TeamCheck = true, MaxDistance = 3000, Thickness = 1, TextSize = 13
    },

    Aim = {
        Enabled = true,
        Activation = "Always", -- Always / HoldRMB / ToggleV
        ToggleState = true,    -- usado quando Activation = ToggleV
        TeamCheck = true,
        VisibilityCheck = false,
        ShowFOV = true,
        FOV = 140,
        Smooth = 0.20,
        MaxDistance = 2500,
        TargetPart = "Head", -- Head / HumanoidRootPart / Nearest
        Prediction = true,
        PredictionStrength = 0.12, -- segundos aproximados
        Sticky = true,
        StickyTime = 0.35,
        Priority = "FOV", -- FOV / Distance / Health
        Deadzone = 2
    },

    Rage = {
        SpinBot = true, SpinSpeed = 28,
        ChaseTarget = true, ChaseDistance = 4, ChaseSpeed = 0.35,
        AutoAttack = true, AttackInterval = 0.12,
        TargetLock = true, TeleportBehind = false, BehindDistance = 3
    },

    Legit = {
        Smooth = 0.16, FOV = 95, MaxDistance = 1200,
        Activation = "Always", Prediction = false, PredictionStrength = 0.08,
        SpinBot = false, ChaseTarget = false, AutoAttack = false
    },

    Hitbox = { Enabled = false, Size = 12, Transparency = 0.6, Part = "HumanoidRootPart" },

    Move = {
        SpeedEnabled = false, WalkSpeed = 16,
        JumpEnabled = false, JumpPower = 50,
        Noclip = false, Fly = false, FlySpeed = 60
    },

    Misc = { FullBright = false, AntiAFK = true, FPSBoost = false, Crosshair = true },

    Meta = { Version = "v6.3", Discord = "https://discord.gg/67WudqGEzG", Credits = "PSP XIT Team" }
}

local function deepCopy(t)
    if type(t) ~= "table" then return t end
    local n = {}
    for k,v in pairs(t) do n[k] = deepCopy(v) end
    return n
end
local function merge(dst, src)
    for k,v in pairs(src) do
        if type(v) == "table" and type(dst[k]) == "table" then
            merge(dst[k], v)
        else
            dst[k] = v
        end
    end
end

local function saveConfig()
    if not canFS() then notify("PSP XIT","FS indisponível para salvar.",3) return false end
    ensureFolder()
    local encoded = jsonEncode(deepCopy(State))
    if not encoded then notify("PSP XIT","Falha ao serializar config.",3) return false end
    local ok = pcall(function() FS.write(CONFIG_FILE, encoded) end)
    if ok then notify("PSP XIT","Config salva.",2) return true end
    notify("PSP XIT","Falha ao salvar config.",3)
    return false
end

local function loadConfig()
    if not canFS() then return false end
    ensureFolder()
    local okFile, exists = pcall(function() return FS.isfile(CONFIG_FILE) end)
    if not okFile or not exists then return false end
    local okRead, content = pcall(function() return FS.read(CONFIG_FILE) end)
    if not okRead or type(content) ~= "string" or #content < 2 then return false end
    local decoded = jsonDecode(content)
    if not decoded then return false end
    merge(State, decoded)
    return true
end

local function resetConfig()
    local fresh = deepCopy({
        Master=true, UIVisible=true, Mode="Legit",
        UI={MouseUnlock=true, PanelOpacity=0, ShowMiniWhenClosed=true},
        ESP={Enabled=true,Box=true,Name=true,Health=true,Distance=true,Tracer=false,TeamCheck=true,MaxDistance=3000,Thickness=1,TextSize=13},
        Aim={Enabled=true,Activation="Always",ToggleState=true,TeamCheck=true,VisibilityCheck=false,ShowFOV=true,FOV=140,Smooth=0.20,MaxDistance=2500,TargetPart="Head",Prediction=true,PredictionStrength=0.12,Sticky=true,StickyTime=0.35,Priority="FOV",Deadzone=2},
        Rage={SpinBot=true,SpinSpeed=28,ChaseTarget=true,ChaseDistance=4,ChaseSpeed=0.35,AutoAttack=true,AttackInterval=0.12,TargetLock=true,TeleportBehind=false,BehindDistance=3},
        Legit={Smooth=0.16,FOV=95,MaxDistance=1200,Activation="Always",Prediction=false,PredictionStrength=0.08,SpinBot=false,ChaseTarget=false,AutoAttack=false},
        Hitbox={Enabled=false,Size=12,Transparency=0.6,Part="HumanoidRootPart"},
        Move={SpeedEnabled=false,WalkSpeed=16,JumpEnabled=false,JumpPower=50,Noclip=false,Fly=false,FlySpeed=60},
        Misc={FullBright=false,AntiAFK=true,FPSBoost=false,Crosshair=true},
        Meta={Version="v6.3",Discord="https://discord.gg/67WudqGEzG",Credits="PSP XIT Team"}
    })
    for k in pairs(State) do State[k] = nil end
    for k,v in pairs(fresh) do State[k] = v end
    saveConfig()
end

loadConfig()

--==================== MODE PROFILE ====================--
local function applyModeProfile()
    if State.Mode == "Legit" then
        State.Aim.Smooth = State.Legit.Smooth
        State.Aim.FOV = State.Legit.FOV
        State.Aim.MaxDistance = State.Legit.MaxDistance
        State.Aim.Activation = State.Legit.Activation or "Always"
        State.Aim.Prediction = State.Legit.Prediction
        State.Aim.PredictionStrength = State.Legit.PredictionStrength
        State.Rage.SpinBot = State.Legit.SpinBot
        State.Rage.ChaseTarget = State.Legit.ChaseTarget
        State.Rage.AutoAttack = State.Legit.AutoAttack
    else
        if State.Aim.Smooth > 0.35 then State.Aim.Smooth = 0.28 end
        if State.Aim.FOV < 160 then State.Aim.FOV = 180 end
        if State.Aim.MaxDistance < 1500 then State.Aim.MaxDistance = 3000 end
        if State.Aim.Activation == "HoldRMB" then State.Aim.Activation = "Always" end
    end
end

--==================== WORLD FUNCTIONS ====================--
local oldLighting = {
    Brightness = Lighting.Brightness,
    ClockTime = Lighting.ClockTime,
    FogEnd = Lighting.FogEnd,
    GlobalShadows = Lighting.GlobalShadows,
    Ambient = Lighting.Ambient,
    OutdoorAmbient = Lighting.OutdoorAmbient
}

function applyFullBright()
    if State.Misc.FullBright and State.Master then
        Lighting.Brightness = 2
        Lighting.ClockTime = 14
        Lighting.FogEnd = 100000
        Lighting.GlobalShadows = false
        Lighting.Ambient = Color3.fromRGB(180,180,180)
        Lighting.OutdoorAmbient = Color3.fromRGB(180,180,180)
    else
        Lighting.Brightness = oldLighting.Brightness
        Lighting.ClockTime = oldLighting.ClockTime
        Lighting.FogEnd = oldLighting.FogEnd
        Lighting.GlobalShadows = oldLighting.GlobalShadows
        Lighting.Ambient = oldLighting.Ambient
        Lighting.OutdoorAmbient = oldLighting.OutdoorAmbient
    end
end

local fpsBoostApplied = false
function applyFPSBoost()
    if State.Misc.FPSBoost and State.Master then
        fpsBoostApplied = true
        pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
        for _,v in ipairs(Lighting:GetChildren()) do
            if v:IsA("PostEffect") then v.Enabled = false end
        end
        for _,v in ipairs(workspace:GetDescendants()) do
            if v:IsA("ParticleEmitter") or v:IsA("Trail") then
                v.Enabled = false
            elseif v:IsA("Decal") or v:IsA("Texture") then
                v.Transparency = 1
            end
        end
    elseif fpsBoostApplied then
        fpsBoostApplied = false
    end
end

local noclipConn
function setNoclip(on)
    if noclipConn then safeDisconnect(noclipConn) noclipConn = nil end
    if not on then return end
    noclipConn = RunService.Stepped:Connect(function()
        if not (State.Master and State.Move.Noclip) then return end
        local char = LP.Character
        if not char then return end
        for _,part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then part.CanCollide = false end
        end
    end)
end

--==================== UI ROOT ====================--
local function destroyOld()
    for _,pg in ipairs({LP:FindFirstChildOfClass("PlayerGui"), game:GetService("CoreGui")}) do
        if pg then
            local ex = pg:FindFirstChild("PSP_XIT_UI")
            if ex then pcall(function() ex:Destroy() end) end
        end
    end
end
destroyOld()

local function resolveParent()
    if gethui then
        local ok, p = pcall(gethui)
        if ok and p then return p end
    end
    local okCg, cg = pcall(function() return game:GetService("CoreGui") end)
    if okCg and cg then
        local test = Instance.new("ScreenGui")
        local okParent = pcall(function() test.Parent = cg end)
        if okParent and test.Parent == cg then
            test:Destroy()
            return cg
        end
        pcall(function() test:Destroy() end)
    end
    return LP:WaitForChild("PlayerGui")
end

local gui = Instance.new("ScreenGui")
gui.Name = "PSP_XIT_UI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999999999
gui.Enabled = true
gui.Parent = resolveParent()

--==================== THEME / HELPERS ====================--
local Theme = {
    Bg = Color3.fromRGB(12,12,16),
    Panel = Color3.fromRGB(18,18,24),
    Card = Color3.fromRGB(28,28,36),
    Card2 = Color3.fromRGB(36,36,46),
    Stroke = Color3.fromRGB(65,65,85),
    Text = Color3.fromRGB(245,245,248),
    Muted = Color3.fromRGB(170,170,180),
    Accent = Color3.fromRGB(255,70,90),
    Accent2 = Color3.fromRGB(255,130,150),
    On = Color3.fromRGB(60,190,110),
    Off = Color3.fromRGB(95,95,105),
    Warn = Color3.fromRGB(255,190,70),
    Blue = Color3.fromRGB(80,160,255),
}

local function corner(parent, r) local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r or 8) c.Parent=parent return c end
local function stroke(parent, color, th, tr) local s=Instance.new("UIStroke") s.Color=color or Theme.Stroke s.Thickness=th or 1 s.Transparency=tr or 0 s.Parent=parent return s end
local function pad(parent,l,r,t,b) local p=Instance.new("UIPadding") p.PaddingLeft=UDim.new(0,l or 0) p.PaddingRight=UDim.new(0,r or 0) p.PaddingTop=UDim.new(0,t or 0) p.PaddingBottom=UDim.new(0,b or 0) p.Parent=parent return p end
local function label(parent,text,size,color,bold,align)
    local l=Instance.new("TextLabel")
    l.BackgroundTransparency=1
    l.Text=text or ""
    l.TextColor3=color or Theme.Text
    l.TextSize=size or 14
    l.Font=bold and Enum.Font.GothamBold or Enum.Font.Gotham
    l.TextXAlignment=align or Enum.TextXAlignment.Left
    l.TextWrapped=true
    l.Size=UDim2.new(1,0,0,20)
    l.Parent=parent
    return l
end
local function mkBtn(parent,text,bg,h)
    local b=Instance.new("TextButton")
    b.AutoButtonColor=false
    b.Size=UDim2.new(1,0,0,h or 34)
    b.BackgroundColor3=bg or Theme.Card2
    b.Text=text or "Button"
    b.TextColor3=Theme.Text
    b.TextSize=13
    b.Font=Enum.Font.GothamBold
    b.Parent=parent
    corner(b,8); stroke(b,Theme.Stroke,1,0.35)
    return b
end

--==================== MINI BUTTON ====================--
local mini = Instance.new("TextButton")
mini.Name = "MiniOpen"
mini.Size = UDim2.new(0, 54, 0, 54)
mini.Position = UDim2.new(0, 16, 0.5, -27)
mini.BackgroundColor3 = Theme.Accent
mini.Text = "PSP"
mini.TextColor3 = Color3.new(1,1,1)
mini.TextSize = 13
mini.Font = Enum.Font.GothamBlack
mini.Visible = not State.UIVisible
mini.Active = true
mini.ZIndex = 200
mini.Parent = gui
corner(mini, 16)
stroke(mini, Color3.fromRGB(255,160,170), 1, 0.15)

--==================== MAIN WINDOW ====================--
local main = Instance.new("Frame")
main.Name = "Main"
main.Size = UDim2.new(0, 760, 0, 500)
main.Position = UDim2.new(0.5, -380, 0.5, -250)
main.BackgroundColor3 = Theme.Panel
main.Visible = State.UIVisible
main.Active = true
main.ZIndex = 100
main.Parent = gui
corner(main, 14)
stroke(main, Theme.Stroke, 1, 0.2)

local top = Instance.new("Frame")
top.Name = "TopBar"
top.Size = UDim2.new(1,0,0,60)
top.BackgroundColor3 = Theme.Bg
top.Active = true
top.ZIndex = 101
top.Parent = main
corner(top, 14)
local topFix = Instance.new("Frame")
topFix.Size = UDim2.new(1,0,0,16)
topFix.Position = UDim2.new(0,0,1,-16)
topFix.BackgroundColor3 = Theme.Bg
topFix.BorderSizePixel = 0
topFix.ZIndex = 101
topFix.Parent = top

local accentLine = Instance.new("Frame")
accentLine.Size = UDim2.new(1, -24, 0, 2)
accentLine.Position = UDim2.new(0, 12, 1, -2)
accentLine.BackgroundColor3 = Theme.Accent
accentLine.BorderSizePixel = 0
accentLine.ZIndex = 102
accentLine.Parent = top
corner(accentLine, 2)

local title = label(top, "PSP XIT  •  v6.3  •  AIM PRO", 16, Theme.Text, true)
title.Position = UDim2.new(0, 16, 0, 8)
title.Size = UDim2.new(0.62, 0, 0, 20)
title.ZIndex = 102

local subtitle = label(top, "Discord: " .. State.Meta.Discord .. "  |  Credits: " .. State.Meta.Credits, 11, Theme.Muted, false)
subtitle.Position = UDim2.new(0, 16, 0, 32)
subtitle.Size = UDim2.new(0.75, 0, 0, 16)
subtitle.ZIndex = 102

local statusLbl = label(top, "MODE: LEGIT | MASTER: ON", 11, Theme.On, true, Enum.TextXAlignment.Right)
statusLbl.Position = UDim2.new(1, -270, 0, 9)
statusLbl.Size = UDim2.new(0, 170, 0, 16)
statusLbl.ZIndex = 102

local hintLbl = label(top, "Z/ESC painel | V aim toggle | ] modo", 10, Theme.Muted, false, Enum.TextXAlignment.Right)
hintLbl.Position = UDim2.new(1, -270, 0, 32)
hintLbl.Size = UDim2.new(0, 170, 0, 14)
hintLbl.ZIndex = 102

local btnClose = mkBtn(top, "X", Theme.Accent, 28)
btnClose.Size = UDim2.new(0, 34, 0, 28)
btnClose.Position = UDim2.new(1, -46, 0.5, -14)
btnClose.ZIndex = 103

local btnMin = mkBtn(top, "_", Theme.Card2, 28)
btnMin.Size = UDim2.new(0, 34, 0, 28)
btnMin.Position = UDim2.new(1, -86, 0.5, -14)
btnMin.ZIndex = 103

--==================== DRAG ====================--
local function makeDraggable(handle, target)
    local dragging = false
    local dragStart = nil
    local startPos = nil

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = target.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    handle.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if not dragging or not startPos then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
        local delta = input.Position - dragStart
        local newX = startPos.X.Offset + delta.X
        local newY = startPos.Y.Offset + delta.Y
        local vp = Camera.ViewportSize
        local size = target.AbsoluteSize
        local maxX = math.max(0, vp.X - math.max(80, size.X * 0.3))
        local maxY = math.max(0, vp.Y - 60)
        newX = clamp(newX, -math.max(0, size.X - 80), maxX)
        newY = clamp(newY, -20, maxY)
        target.Position = UDim2.new(startPos.X.Scale, newX, startPos.Y.Scale, newY)
    end)
end
makeDraggable(top, main)
makeDraggable(mini, mini)

--==================== BODY ====================--
local body = Instance.new("Frame")
body.BackgroundTransparency = 1
body.Position = UDim2.new(0, 12, 0, 72)
body.Size = UDim2.new(1, -24, 1, -84)
body.ZIndex = 101
body.Parent = main

local tabsCol = Instance.new("Frame")
tabsCol.BackgroundColor3 = Theme.Bg
tabsCol.Size = UDim2.new(0, 150, 1, 0)
tabsCol.ZIndex = 102
tabsCol.Parent = body
corner(tabsCol, 10); stroke(tabsCol, Theme.Stroke, 1, 0.3)
local tabsLayout = Instance.new("UIListLayout")
tabsLayout.Padding = UDim.new(0, 8)
tabsLayout.Parent = tabsCol
pad(tabsCol, 10,10,10,10)

local content = Instance.new("Frame")
content.BackgroundColor3 = Theme.Bg
content.Position = UDim2.new(0, 162, 0, 0)
content.Size = UDim2.new(1, -162, 1, 0)
content.ZIndex = 102
content.Parent = body
corner(content, 10); stroke(content, Theme.Stroke, 1, 0.3)

local pages = {}
local tabButtons = {}

local function showPage(name)
    for k,v in pairs(pages) do v.Visible = (k == name) end
    for k,b in pairs(tabButtons) do
        b.BackgroundColor3 = (k == name) and Theme.Accent or Theme.Card2
    end
end

local function makePage(name)
    local p = Instance.new("ScrollingFrame")
    p.Name = name
    p.BackgroundTransparency = 1
    p.Size = UDim2.new(1, -20, 1, -20)
    p.Position = UDim2.new(0, 10, 0, 10)
    p.CanvasSize = UDim2.new(0,0,0,0)
    p.AutomaticCanvasSize = Enum.AutomaticSize.Y
    p.ScrollBarThickness = 4
    p.ScrollBarImageColor3 = Theme.Accent
    p.Visible = false
    p.Active = true
    p.ZIndex = 103
    p.Parent = content
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = p
    pages[name] = p
    return p
end

local function makeTab(name)
    local b = mkBtn(tabsCol, name, Theme.Card2, 36)
    b.ZIndex = 103
    tabButtons[name] = b
    b.MouseButton1Click:Connect(function() showPage(name) end)
    return b
end

--==================== CONTROLS ====================--
local toggles = {}
local sliders = {}

local function setToggleVisual(key, on)
    local t = toggles[key]
    if not t then return end
    t.state = on
    t.btn.Text = on and "ON" or "OFF"
    t.btn.BackgroundColor3 = on and Theme.On or Theme.Off
end

local function addSection(page, txt)
    local l = label(page, txt, 13, Theme.Accent2, true)
    l.Size = UDim2.new(1, -6, 0, 22)
    l.ZIndex = 104
    return l
end

local function addToggle(page, key, titleText, desc, getFn, setFn)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -6, 0, 54)
    row.BackgroundColor3 = Theme.Card
    row.ZIndex = 104
    row.Parent = page
    corner(row, 8); stroke(row, Theme.Stroke, 1, 0.45)

    local t1 = label(row, titleText, 13, Theme.Text, true)
    t1.Position = UDim2.new(0, 12, 0, 8)
    t1.Size = UDim2.new(1, -120, 0, 18)
    t1.ZIndex = 105

    local t2 = label(row, desc or "", 11, Theme.Muted, false)
    t2.Position = UDim2.new(0, 12, 0, 28)
    t2.Size = UDim2.new(1, -120, 0, 16)
    t2.ZIndex = 105

    local b = mkBtn(row, "OFF", Theme.Off, 30)
    b.Size = UDim2.new(0, 72, 0, 30)
    b.Position = UDim2.new(1, -84, 0.5, -15)
    b.ZIndex = 106

    toggles[key] = {btn=b, state=false, get=getFn}
    local function refresh() setToggleVisual(key, getFn()) end
    b.MouseButton1Click:Connect(function()
        local nv = not getFn()
        setFn(nv)
        refresh()
    end)
    refresh()
    return row, refresh
end

local function addSlider(page, key, titleText, minV, maxV, getFn, setFn, step, suffix)
    step = step or 1
    suffix = suffix or ""
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -6, 0, 64)
    row.BackgroundColor3 = Theme.Card
    row.ZIndex = 104
    row.Parent = page
    corner(row, 8); stroke(row, Theme.Stroke, 1, 0.45)

    local t1 = label(row, titleText, 13, Theme.Text, true)
    t1.Position = UDim2.new(0, 12, 0, 8)
    t1.Size = UDim2.new(1, -120, 0, 18)
    t1.ZIndex = 105

    local val = label(row, "", 12, Theme.Accent2, true, Enum.TextXAlignment.Right)
    val.Position = UDim2.new(1, -110, 0, 8)
    val.Size = UDim2.new(0, 98, 0, 18)
    val.ZIndex = 105

    local minus = mkBtn(row, "-", Theme.Card2, 28)
    minus.Size = UDim2.new(0, 34, 0, 28)
    minus.Position = UDim2.new(1, -126, 0, 30)
    minus.ZIndex = 106

    local plus = mkBtn(row, "+", Theme.Card2, 28)
    plus.Size = UDim2.new(0, 34, 0, 28)
    plus.Position = UDim2.new(1, -86, 0, 30)
    plus.ZIndex = 106

    local barBg = Instance.new("Frame")
    barBg.Size = UDim2.new(1, -160, 0, 8)
    barBg.Position = UDim2.new(0, 12, 0, 42)
    barBg.BackgroundColor3 = Color3.fromRGB(45,45,55)
    barBg.ZIndex = 105
    barBg.Parent = row
    corner(barBg, 8)

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(0,0,1,0)
    fill.BackgroundColor3 = Theme.Accent
    fill.ZIndex = 106
    fill.Parent = barBg
    corner(fill, 8)

    local function refresh()
        local v = clamp(tonumber(getFn()) or minV, minV, maxV)
        val.Text = tostring(v) .. suffix
        local alpha = (v - minV) / math.max(0.0001, (maxV - minV))
        fill.Size = UDim2.new(alpha, 0, 1, 0)
    end

    minus.MouseButton1Click:Connect(function()
        local v = (tonumber(getFn()) or minV) - step
        v = clamp(round(v / step) * step, minV, maxV)
        setFn(v); refresh()
    end)
    plus.MouseButton1Click:Connect(function()
        local v = (tonumber(getFn()) or minV) + step
        v = clamp(round(v / step) * step, minV, maxV)
        setFn(v); refresh()
    end)

    sliders[key] = refresh
    refresh()
    return row, refresh
end

local function addButton(page, text, color, cb)
    local b = mkBtn(page, text, color or Theme.Card2, 36)
    b.ZIndex = 106
    b.MouseButton1Click:Connect(function() pcall(cb) end)
    return b
end

local function addInfo(page, txt)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1,-6,0,52)
    row.BackgroundColor3 = Theme.Card
    row.ZIndex = 104
    row.Parent = page
    corner(row, 8); stroke(row, Theme.Stroke, 1, 0.45)
    local t = label(row, txt, 12, Theme.Muted, false)
    t.Position = UDim2.new(0,12,0,8)
    t.Size = UDim2.new(1,-24,1,-16)
    t.ZIndex = 105
    return row, t
end

local function refreshAllControls()
    for k,t in pairs(toggles) do
        if t.get then setToggleVisual(k, t.get()) end
    end
    for _,fn in pairs(sliders) do pcall(fn) end
end

local function applyPanelStyle()
    local extra = clamp((State.UI.PanelOpacity or 0) / 100, 0, 0.4)
    main.BackgroundTransparency = extra
    top.BackgroundTransparency = extra
    content.BackgroundTransparency = math.clamp(extra + 0.05, 0, 0.6)
    tabsCol.BackgroundTransparency = math.clamp(extra + 0.05, 0, 0.6)
end

--==================== PAGES ====================--
makeTab("Main")
makeTab("Aimbot")
makeTab("Rage")
makeTab("Legit")
makeTab("Visuals")
makeTab("Move")
makeTab("Config")

local pMain = makePage("Main")
local pAim = makePage("Aimbot")
local pRage = makePage("Rage")
local pLegit = makePage("Legit")
local pVisuals = makePage("Visuals")
local pMove = makePage("Move")
local pConfig = makePage("Config")
showPage("Main")

-- MAIN
addSection(pMain, "Core")
addToggle(pMain, "MASTER", "Master ON/OFF", "Liga/desliga todo o sistema.", function() return State.Master end, function(v) State.Master = v end)
addToggle(pMain, "MODE_RAGE", "Mode: Rage (OFF = Legit)", "Alterna entre LEGIT e RAGE.", function() return State.Mode == "Rage" end, function(v)
    State.Mode = v and "Rage" or "Legit"
    applyModeProfile()
    refreshAllControls()
    notify("PSP XIT", "Modo: " .. State.Mode, 2)
end)

addSection(pMain, "Aim (rápido)")
addToggle(pMain, "AIM_ENABLED", "Aimbot", "Ativa aimbot.", function() return State.Aim.Enabled end, function(v) State.Aim.Enabled = v end)
addToggle(pMain, "AIM_ALWAYS", "Aim sem botão (Always)", "Se OFF, usa Hold RMB ou Toggle V.", function() return State.Aim.Activation == "Always" end, function(v)
    State.Aim.Activation = v and "Always" or "HoldRMB"
    refreshAllControls()
end)
addToggle(pMain, "AIM_TOGGLEMODE", "Modo Toggle por tecla (V)", "Quando ativo, V liga/desliga mira.", function() return State.Aim.Activation == "ToggleV" end, function(v)
    State.Aim.Activation = v and "ToggleV" or "Always"
    refreshAllControls()
end)
addInfo(pMain, "Aimbot melhorado: sem botão por padrão.\nV alterna quando ToggleV ativo. ESC abre painel.")

-- AIMBOT PAGE
addSection(pAim, "Aimbot Principal")
addToggle(pAim, "AIM_ENABLED2", "Aimbot Enabled", "Liga/desliga aimbot.", function() return State.Aim.Enabled end, function(v) State.Aim.Enabled = v refreshAllControls() end)
addToggle(pAim, "AIM_TEAM", "Team Check", "Ignora aliados.", function() return State.Aim.TeamCheck end, function(v) State.Aim.TeamCheck = v end)
addToggle(pAim, "AIM_VIS", "Visibility Check (Wall)", "Só mira alvos visíveis.", function() return State.Aim.VisibilityCheck end, function(v) State.Aim.VisibilityCheck = v end)
addToggle(pAim, "AIM_FOVSHOW", "Show FOV", "Mostra círculo FOV.", function() return State.Aim.ShowFOV end, function(v) State.Aim.ShowFOV = v end)
addToggle(pAim, "AIM_STICKY", "Sticky Lock", "Mantém alvo por curto tempo.", function() return State.Aim.Sticky end, function(v) State.Aim.Sticky = v end)
addToggle(pAim, "AIM_PRED", "Prediction", "Compensa movimento do alvo.", function() return State.Aim.Prediction end, function(v) State.Aim.Prediction = v end)

addSection(pAim, "Ajustes")
addSlider(pAim, "AIM_FOV", "Aimbot FOV", 20, 700, function() return State.Aim.FOV end, function(v) State.Aim.FOV = v end, 5, " px")
addSlider(pAim, "AIM_SMOOTH", "Smooth", 1, 100, function() return math.floor(State.Aim.Smooth * 100) end, function(v) State.Aim.Smooth = clamp(v/100, 0.01, 1) end, 1, "%")
addSlider(pAim, "AIM_MAXDIST", "Max Distance", 50, 10000, function() return State.Aim.MaxDistance end, function(v) State.Aim.MaxDistance = v end, 50, "m")
addSlider(pAim, "AIM_DEADZONE", "Deadzone", 0, 30, function() return State.Aim.Deadzone end, function(v) State.Aim.Deadzone = v end, 1, "px")
addSlider(pAim, "AIM_PREDSTR", "Prediction Strength", 0, 30, function() return math.floor(State.Aim.PredictionStrength * 100) end, function(v) State.Aim.PredictionStrength = v/100 end, 1, "")
addSlider(pAim, "AIM_STICKYTIME", "Sticky Time", 5, 100, function() return math.floor(State.Aim.StickyTime * 100) end, function(v) State.Aim.StickyTime = v/100 end, 1, "cs")

addSection(pAim, "Targeting")
addToggle(pAim, "AIM_PART_HEAD", "Target Part: Head (OFF=HRP)", "Alterna Head/HRP.", function() return State.Aim.TargetPart == "Head" end, function(v) State.Aim.TargetPart = v and "Head" or "HumanoidRootPart"; refreshAllControls() end)
addToggle(pAim, "AIM_PART_NEAREST", "Target Part: Nearest", "Usa parte mais próxima na tela.", function() return State.Aim.TargetPart == "Nearest" end, function(v) State.Aim.TargetPart = v and "Nearest" or "Head"; refreshAllControls() end)
addToggle(pAim, "AIM_PRIO_FOV", "Priority: FOV (OFF=Distance)", "Prioriza alvo mais perto do crosshair.", function() return State.Aim.Priority == "FOV" end, function(v) State.Aim.Priority = v and "FOV" or "Distance"; refreshAllControls() end)
addToggle(pAim, "AIM_PRIO_HP", "Priority: Health", "Prioriza menor vida.", function() return State.Aim.Priority == "Health" end, function(v) State.Aim.Priority = v and "Health" or "FOV"; refreshAllControls() end)
addButton(pAim, "Set Activation: ALWAYS (sem botão)", Theme.On, function()
    State.Aim.Activation = "Always"; refreshAllControls(); notify("PSP XIT","Aim: Always (sem botão)",2)
end)
addButton(pAim, "Set Activation: HOLD RMB", Theme.Card2, function()
    State.Aim.Activation = "HoldRMB"; refreshAllControls(); notify("PSP XIT","Aim: Hold RMB",2)
end)
addButton(pAim, "Set Activation: TOGGLE V", Theme.Blue, function()
    State.Aim.Activation = "ToggleV"; refreshAllControls(); notify("PSP XIT","Aim: Toggle por V",2)
end)

-- RAGE
addSection(pRage, "Rage Mode (agressivo)")
addToggle(pRage, "RAGE_SPIN", "SpinBot", "Gira o personagem em alta velocidade.", function() return State.Rage.SpinBot end, function(v) State.Rage.SpinBot = v end)
addSlider(pRage, "RAGE_SPINSPEED", "Spin Speed", 5, 80, function() return State.Rage.SpinSpeed end, function(v) State.Rage.SpinSpeed = v end, 1, "")
addToggle(pRage, "RAGE_CHASE", "Chase Target", "Vai até o alvo automaticamente.", function() return State.Rage.ChaseTarget end, function(v) State.Rage.ChaseTarget = v end)
addSlider(pRage, "RAGE_CHASEDIST", "Chase Stop Distance", 1, 20, function() return State.Rage.ChaseDistance end, function(v) State.Rage.ChaseDistance = v end, 1, "m")
addSlider(pRage, "RAGE_CHASESPEED", "Chase Speed", 5, 100, function() return math.floor(State.Rage.ChaseSpeed * 100) end, function(v) State.Rage.ChaseSpeed = v/100 end, 1, "%")
addToggle(pRage, "RAGE_BEHIND", "Teleport Behind Target", "Posiciona atrás do alvo (agressivo).", function() return State.Rage.TeleportBehind end, function(v) State.Rage.TeleportBehind = v end)
addSlider(pRage, "RAGE_BEHINDDIST", "Behind Distance", 1, 12, function() return State.Rage.BehindDistance end, function(v) State.Rage.BehindDistance = v end, 1, "m")
addToggle(pRage, "RAGE_AUTOATK", "Auto Attack (click)", "Clica automaticamente perto do alvo.", function() return State.Rage.AutoAttack end, function(v) State.Rage.AutoAttack = v end)
addSlider(pRage, "RAGE_ATKINT", "Attack Interval", 5, 50, function() return math.floor(State.Rage.AttackInterval * 100) end, function(v) State.Rage.AttackInterval = v/100 end, 1, "cs")
addToggle(pRage, "RAGE_LOCK", "Target Lock (Rage)", "Mantém foco no alvo atual.", function() return State.Rage.TargetLock end, function(v) State.Rage.TargetLock = v end)
addInfo(pRage, "Rage usa aim forte + chase + spin.\nAim sem botão já fica ativo.")

-- LEGIT
addSection(pLegit, "Legit Profile")
addSlider(pLegit, "LEGIT_FOV", "Legit FOV", 20, 250, function() return State.Legit.FOV end, function(v)
    State.Legit.FOV = v
    if State.Mode == "Legit" then State.Aim.FOV = v; if sliders["AIM_FOV"] then sliders["AIM_FOV"]() end end
end, 5, " px")
addSlider(pLegit, "LEGIT_SMOOTH", "Legit Smooth", 1, 100, function() return math.floor(State.Legit.Smooth * 100) end, function(v)
    State.Legit.Smooth = v/100
    if State.Mode == "Legit" then State.Aim.Smooth = v/100; if sliders["AIM_SMOOTH"] then sliders["AIM_SMOOTH"]() end end
end, 1, "%")
addSlider(pLegit, "LEGIT_MAXDIST", "Legit Max Distance", 50, 5000, function() return State.Legit.MaxDistance end, function(v)
    State.Legit.MaxDistance = v
    if State.Mode == "Legit" then State.Aim.MaxDistance = v; if sliders["AIM_MAXDIST"] then sliders["AIM_MAXDIST"]() end end
end, 50, "m")
addToggle(pLegit, "LEGIT_PRED", "Legit Prediction", "Predição leve no legit.", function() return State.Legit.Prediction end, function(v)
    State.Legit.Prediction = v
    if State.Mode == "Legit" then State.Aim.Prediction = v; refreshAllControls() end
end)
addToggle(pLegit, "LEGIT_ALWAYS", "Legit Aim sem botão", "No legit também mira sem botão.", function() return State.Legit.Activation == "Always" end, function(v)
    State.Legit.Activation = v and "Always" or "HoldRMB"
    if State.Mode == "Legit" then State.Aim.Activation = State.Legit.Activation; refreshAllControls() end
end)
addButton(pLegit, "Aplicar Perfil Legit Agora", Theme.Blue, function()
    State.Mode = "Legit"
    applyModeProfile()
    refreshAllControls()
    notify("PSP XIT", "Perfil Legit aplicado", 2)
end)

-- VISUALS
addSection(pVisuals, "ESP")
addToggle(pVisuals, "ESP_ENABLED", "ESP Master", "Liga/desliga ESP.", function() return State.ESP.Enabled end, function(v) State.ESP.Enabled = v end)
addToggle(pVisuals, "ESP_BOX", "ESP Box", "Caixa 2D.", function() return State.ESP.Box end, function(v) State.ESP.Box = v end)
addToggle(pVisuals, "ESP_NAME", "ESP Name", "Nome do jogador.", function() return State.ESP.Name end, function(v) State.ESP.Name = v end)
addToggle(pVisuals, "ESP_HP", "ESP Health", "Vida atual.", function() return State.ESP.Health end, function(v) State.ESP.Health = v end)
addToggle(pVisuals, "ESP_DIST", "ESP Distance", "Distância.", function() return State.ESP.Distance end, function(v) State.ESP.Distance = v end)
addToggle(pVisuals, "ESP_TRACER", "ESP Tracer", "Linha inferior.", function() return State.ESP.Tracer end, function(v) State.ESP.Tracer = v end)
addToggle(pVisuals, "ESP_TEAM", "ESP Team Check", "Ignora aliados.", function() return State.ESP.TeamCheck end, function(v) State.ESP.TeamCheck = v end)
addSlider(pVisuals, "ESP_MAXDIST", "ESP Max Distance", 100, 10000, function() return State.ESP.MaxDistance end, function(v) State.ESP.MaxDistance = v end, 100, "m")

addSection(pVisuals, "Mundo / HUD")
addToggle(pVisuals, "FULLBRIGHT", "FullBright", "Iluminação máxima.", function() return State.Misc.FullBright end, function(v) State.Misc.FullBright = v applyFullBright() end)
addToggle(pVisuals, "CROSSHAIR", "Crosshair", "Mira fixa no centro.", function() return State.Misc.Crosshair end, function(v) State.Misc.Crosshair = v end)
addToggle(pVisuals, "FPSBOOST", "FPS Boost", "Remove efeitos/decals.", function() return State.Misc.FPSBoost end, function(v) State.Misc.FPSBoost = v applyFPSBoost() end)

-- MOVE
addSection(pMove, "Movimento")
addToggle(pMove, "SPEED_ON", "WalkSpeed", "Ativa velocidade custom.", function() return State.Move.SpeedEnabled end, function(v) State.Move.SpeedEnabled = v end)
addSlider(pMove, "SPEED_VAL", "WalkSpeed Value", 8, 300, function() return State.Move.WalkSpeed end, function(v) State.Move.WalkSpeed = v end, 1, "")
addToggle(pMove, "JUMP_ON", "JumpPower", "Ativa pulo custom.", function() return State.Move.JumpEnabled end, function(v) State.Move.JumpEnabled = v end)
addSlider(pMove, "JUMP_VAL", "JumpPower Value", 20, 400, function() return State.Move.JumpPower end, function(v) State.Move.JumpPower = v end, 1, "")
addToggle(pMove, "NOCLIP", "Noclip", "Atravessa paredes.", function() return State.Move.Noclip end, function(v) State.Move.Noclip = v setNoclip(v and State.Master) end)
addToggle(pMove, "FLY", "Fly (WASD + Space/Ctrl)", "Voo simples.", function() return State.Move.Fly end, function(v) State.Move.Fly = v end)
addSlider(pMove, "FLY_SPEED", "Fly Speed", 10, 300, function() return State.Move.FlySpeed end, function(v) State.Move.FlySpeed = v end, 5, "")

-- CONFIG
addSection(pConfig, "Painel / Controles")
addToggle(pConfig, "UI_MOUSE_UNLOCK", "Mouse Unlock no Painel", "Libera o mouse ao abrir painel.", function() return State.UI.MouseUnlock end, function(v) State.UI.MouseUnlock = v end)
addToggle(pConfig, "UI_MINI", "Mostrar Mini Botão", "Mostra botão PSP quando fechado.", function() return State.UI.ShowMiniWhenClosed end, function(v) State.UI.ShowMiniWhenClosed = v end)
addSlider(pConfig, "UI_OPACITY", "Transparência do Painel", 0, 40, function() return State.UI.PanelOpacity end, function(v) State.UI.PanelOpacity = v applyPanelStyle() end, 1, "%")
addInfo(pConfig, "Config: " .. CONFIG_FILE .. "\nZ abre/fecha • ESC abre • V toggle aim (ToggleV)\n] troca modo • Aim sem botão por padrão")

addSection(pConfig, "Config / Sistema")
addButton(pConfig, "Salvar Config", Theme.On, function() saveConfig() end)
addButton(pConfig, "Carregar Config", Theme.Card2, function()
    local ok = loadConfig()
    if ok then
        applyModeProfile()
        refreshAllControls()
        applyPanelStyle()
        applyFullBright()
        applyFPSBoost()
        notify("PSP XIT", "Config carregada.", 2)
    else
        notify("PSP XIT", "Nenhuma config encontrada.", 2)
    end
end)
addButton(pConfig, "Reset Config", Theme.Warn, function()
    resetConfig()
    applyModeProfile()
    refreshAllControls()
    applyPanelStyle()
    applyFullBright()
    notify("PSP XIT", "Config resetada.", 2)
end)
addButton(pConfig, "Aplicar Rage Agora", Theme.Accent, function()
    State.Mode = "Rage"; applyModeProfile(); refreshAllControls(); notify("PSP XIT","Modo RAGE ativo",2)
end)
addButton(pConfig, "Aplicar Legit Agora", Theme.Blue, function()
    State.Mode = "Legit"; applyModeProfile(); refreshAllControls(); notify("PSP XIT","Modo LEGIT ativo",2)
end)
addButton(pConfig, "Copiar Discord", Theme.Card2, function() copyText(State.Meta.Discord) end)
addButton(pConfig, "Destruir UI", Color3.fromRGB(170,60,60), function() gui:Destroy() end)

--==================== PANEL VISIBILITY / MOUSE ====================--
local function applyMouseMode()
    if State.UIVisible and State.UI.MouseUnlock then
        pcall(function()
            UIS.MouseBehavior = Enum.MouseBehavior.Default
            UIS.MouseIconEnabled = true
        end)
    end
end

local function setUIVisible(v)
    State.UIVisible = v
    main.Visible = v
    mini.Visible = (not v) and State.UI.ShowMiniWhenClosed
    if v then applyMouseMode() end
end

btnClose.MouseButton1Click:Connect(function() setUIVisible(false) end)
btnMin.MouseButton1Click:Connect(function() setUIVisible(false) end)
mini.MouseButton1Click:Connect(function() setUIVisible(true) end)

UIS.InputBegan:Connect(function(input, gpe)
    if input.KeyCode == Enum.KeyCode.Escape then
        setUIVisible(true)
        applyMouseMode()
        return
    end
    if gpe then return end
    if input.KeyCode == Enum.KeyCode.Z then
        setUIVisible(not State.UIVisible)
    elseif input.KeyCode == Enum.KeyCode.RightBracket then
        State.Mode = (State.Mode == "Rage") and "Legit" or "Rage"
        applyModeProfile()
        refreshAllControls()
        notify("PSP XIT", "Modo: " .. State.Mode, 2)
    elseif input.KeyCode == Enum.KeyCode.V then
        if State.Aim.Activation == "ToggleV" then
            State.Aim.ToggleState = not State.Aim.ToggleState
            notify("PSP XIT", "Aim Toggle: " .. (State.Aim.ToggleState and "ON" or "OFF"), 1.5)
        end
    end
end)

--==================== CROSSHAIR ====================--
local crosshairH = Instance.new("Frame")
crosshairH.Size = UDim2.new(0, 12, 0, 2)
crosshairH.Position = UDim2.new(0.5, -6, 0.5, -1)
crosshairH.BackgroundColor3 = Theme.Accent
crosshairH.BorderSizePixel = 0
crosshairH.ZIndex = 300
crosshairH.Parent = gui

local crosshairV = Instance.new("Frame")
crosshairV.Size = UDim2.new(0, 2, 0, 12)
crosshairV.Position = UDim2.new(0.5, -1, 0.5, -6)
crosshairV.BackgroundColor3 = Theme.Accent
crosshairV.BorderSizePixel = 0
crosshairV.ZIndex = 300
crosshairV.Parent = gui

--==================== ANTI AFK ====================--
LP.Idled:Connect(function()
    if State.Master and State.Misc.AntiAFK then
        pcall(function()
            VirtualUser:Button2Down(Vector2.new(0,0), Camera.CFrame)
            task.wait(0.05)
            VirtualUser:Button2Up(Vector2.new(0,0), Camera.CFrame)
        end)
    end
end)

--==================== FLY ====================--
local flyBV, flyBG
local function stopFly()
    if flyBV then pcall(function() flyBV:Destroy() end) flyBV = nil end
    if flyBG then pcall(function() flyBG:Destroy() end) flyBG = nil end
end

local function ensureFly()
    local char = LP.Character
    local hrp = char and getHRP(char)
    if not hrp then return end
    if not flyBV or not flyBV.Parent then
        flyBV = Instance.new("BodyVelocity")
        flyBV.MaxForce = Vector3.new(1e9,1e9,1e9)
        flyBV.Velocity = Vector3.zero
        flyBV.Parent = hrp
    end
    if not flyBG or not flyBG.Parent then
        flyBG = Instance.new("BodyGyro")
        flyBG.MaxTorque = Vector3.new(1e9,1e9,1e9)
        flyBG.P = 10000
        flyBG.CFrame = hrp.CFrame
        flyBG.Parent = hrp
    end
end

local function updateFly()
    local char = LP.Character
    local hrp = char and getHRP(char)
    local hum = char and getHum(char)
    if not (State.Master and State.Move.Fly and hrp and hum) then
        stopFly()
        return
    end
    ensureFly()
    local dir = Vector3.zero
    local camCF = Camera.CFrame
    if UIS:IsKeyDown(Enum.KeyCode.W) then dir += camCF.LookVector end
    if UIS:IsKeyDown(Enum.KeyCode.S) then dir -= camCF.LookVector end
    if UIS:IsKeyDown(Enum.KeyCode.A) then dir -= camCF.RightVector end
    if UIS:IsKeyDown(Enum.KeyCode.D) then dir += camCF.RightVector end
    if UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.new(0,1,0) end
    if UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.C) then dir -= Vector3.new(0,1,0) end
    if dir.Magnitude > 0 then dir = dir.Unit end
    flyBV.Velocity = dir * State.Move.FlySpeed
    flyBG.CFrame = camCF
end

local function applyHumanoid()
    local char = LP.Character
    local hum = char and getHum(char)
    if not hum then return end
    if State.Master and State.Move.SpeedEnabled then hum.WalkSpeed = State.Move.WalkSpeed end
    if State.Master and State.Move.JumpEnabled then
        hum.UseJumpPower = true
        hum.JumpPower = State.Move.JumpPower
    end
end

LP.CharacterAdded:Connect(function()
    task.wait(0.5)
    stopFly()
    applyHumanoid()
    setNoclip(State.Master and State.Move.Noclip)
end)

--==================== HITBOX ====================--
local originalSizes = setmetatable({}, {__mode="k"})

local function restoreHitboxes()
    for part, size in pairs(originalSizes) do
        if part and part.Parent then
            pcall(function()
                part.Size = size
                part.Transparency = 0
                part.Material = Enum.Material.Plastic
            end)
        end
    end
    table.clear(originalSizes)
end

local function applyHitboxes()
    if not (State.Master and State.Hitbox.Enabled) then
        restoreHitboxes()
        return
    end
    for _,plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and isAlive(plr) then
            local sameTeam = (LP.Team ~= nil and plr.Team == LP.Team)
            if not (State.Aim.TeamCheck and sameTeam) then
                local part = plr.Character:FindFirstChild(State.Hitbox.Part)
                if part and part:IsA("BasePart") then
                    if not originalSizes[part] then originalSizes[part] = part.Size end
                    pcall(function()
                        part.Size = Vector3.new(State.Hitbox.Size, State.Hitbox.Size, State.Hitbox.Size)
                        part.Transparency = State.Hitbox.Transparency
                        part.CanCollide = false
                        part.Material = Enum.Material.ForceField
                    end)
                end
            end
        end
    end
end

--==================== ESP ====================--
local ESPObjects = {}

local function newDrawing(class, props)
    local ok, obj = pcall(function() return Drawing.new(class) end)
    if not ok or not obj then return nil end
    for k,v in pairs(props or {}) do pcall(function() obj[k] = v end) end
    return obj
end

local function createESP(plr)
    if ESPObjects[plr] then return end
    ESPObjects[plr] = {
        Box = newDrawing("Square", {Thickness=1, Filled=false, Visible=false, Color=Theme.Accent}),
        Name = newDrawing("Text", {Size=13, Center=true, Outline=true, Visible=false, Color=Color3.new(1,1,1)}),
        Dist = newDrawing("Text", {Size=12, Center=true, Outline=true, Visible=false, Color=Color3.fromRGB(220,220,220)}),
        HP = newDrawing("Text", {Size=12, Center=true, Outline=true, Visible=false, Color=Color3.fromRGB(120,255,120)}),
        Tracer = newDrawing("Line", {Thickness=1, Visible=false, Color=Theme.Accent2}),
    }
end

local function removeESP(plr)
    local obj = ESPObjects[plr]
    if not obj then return end
    for _,d in pairs(obj) do if d then pcall(function() d:Remove() end) end end
    ESPObjects[plr] = nil
end

local function hideESP(obj)
    if not obj then return end
    for _,d in pairs(obj) do if d then pcall(function() d.Visible = false end) end end
end

local function clearAllESP()
    for plr,_ in pairs(ESPObjects) do removeESP(plr) end
end

local function isEnemy(plr)
    if not State.ESP.TeamCheck then return true end
    if LP.Team == nil or plr.Team == nil then return true end
    return plr.Team ~= LP.Team
end

local function updateESP()
    if not (State.Master and State.ESP.Enabled) then
        for _,obj in pairs(ESPObjects) do hideESP(obj) end
        return
    end
    local myHRP = LP.Character and getHRP(LP.Character)
    local myPos = myHRP and myHRP.Position

    for _,plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP then
            createESP(plr)
            local obj = ESPObjects[plr]
            local char = plr.Character
            local hum = char and getHum(char)
            local hrp = char and getHRP(char)
            local head = char and char:FindFirstChild("Head")
            if not (char and hum and hrp and hum.Health > 0 and isEnemy(plr)) then
                hideESP(obj)
            else
                local dist = myPos and (myPos - hrp.Position).Magnitude or 0
                if dist > State.ESP.MaxDistance then
                    hideESP(obj)
                else
                    local headPos = (head and head.Position or (hrp.Position + Vector3.new(0,2.5,0))) + Vector3.new(0,0.5,0)
                    local legPos = hrp.Position - Vector3.new(0,3,0)
                    local topV, topOn = Camera:WorldToViewportPoint(headPos)
                    local botV, botOn = Camera:WorldToViewportPoint(legPos)
                    local rootV, rootOn = Camera:WorldToViewportPoint(hrp.Position)
                    if topOn and botOn and rootOn then
                        local h = math.abs(botV.Y - topV.Y)
                        local w = clamp(h * 0.55, 20, 220)
                        local x = topV.X - (w / 2)
                        local y = topV.Y

                        if obj.Box then
                            obj.Box.Visible = State.ESP.Box
                            obj.Box.Size = Vector2.new(w,h)
                            obj.Box.Position = Vector2.new(x,y)
                            obj.Box.Thickness = State.ESP.Thickness
                            obj.Box.Color = (State.Mode == "Rage") and Theme.Accent or Theme.Blue
                        end
                        if obj.Name then
                            obj.Name.Visible = State.ESP.Name
                            obj.Name.Text = plr.DisplayName or plr.Name
                            obj.Name.Size = State.ESP.TextSize
                            obj.Name.Position = Vector2.new(topV.X, y - 14)
                        end
                        if obj.HP then
                            obj.HP.Visible = State.ESP.Health
                            obj.HP.Text = "HP: " .. tostring(math.floor(hum.Health))
                            obj.HP.Position = Vector2.new(topV.X, y + h + 2)
                        end
                        if obj.Dist then
                            obj.Dist.Visible = State.ESP.Distance
                            obj.Dist.Text = tostring(math.floor(dist)) .. "m"
                            obj.Dist.Position = Vector2.new(topV.X, y + h + (State.ESP.Health and 14 or 2))
                        end
                        if obj.Tracer then
                            obj.Tracer.Visible = State.ESP.Tracer
                            obj.Tracer.From = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y)
                            obj.Tracer.To = Vector2.new(rootV.X, botV.Y)
                            obj.Tracer.Thickness = State.ESP.Thickness
                            obj.Tracer.Color = (State.Mode == "Rage") and Theme.Accent2 or Theme.Blue
                        end
                    else
                        hideESP(obj)
                    end
                end
            end
        end
    end
end

Players.PlayerRemoving:Connect(function(plr) removeESP(plr) end)

--==================== TARGETING / AIMBOT (PRO) ====================--
local fovCircle = newDrawing("Circle", {Thickness=1, Filled=false, Visible=false, Color=Theme.Accent2, NumSides=80})
local lockedTarget = nil
local lockedUntil = 0

local function aimIsActive()
    if not (State.Master and State.Aim.Enabled) then return false end
    if State.Aim.Activation == "Always" then return true end
    if State.Aim.Activation == "HoldRMB" then
        return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    end
    if State.Aim.Activation == "ToggleV" then
        return State.Aim.ToggleState == true
    end
    return true
end

local function isVisible(targetPart)
    if not State.Aim.VisibilityCheck then return true end
    local char = LP.Character
    if not char then return false end
    local origin = Camera.CFrame.Position
    local dir = (targetPart.Position - origin)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {char}
    params.IgnoreWater = true
    local hit = workspace:Raycast(origin, dir, params)
    if not hit then return true end
    return hit.Instance:IsDescendantOf(targetPart.Parent)
end

local function validTargetPlayer(plr)
    if not plr or plr == LP then return false end
    if not isAlive(plr) then return false end
    if State.Aim.TeamCheck and LP.Team ~= nil and plr.Team == LP.Team then return false end
    return true
end

local function getAimPartForPlayer(plr)
    local char = plr and plr.Character
    if not char then return nil end
    local hrp = getHRP(char)
    local head = getHead(char)

    if State.Aim.TargetPart == "Head" then
        return head or hrp
    elseif State.Aim.TargetPart == "HumanoidRootPart" then
        return hrp or head
    else
        local mousePos = UIS:GetMouseLocation()
        local bestPart, bestD = nil, math.huge
        for _,name in ipairs({"Head","UpperTorso","HumanoidRootPart","LowerTorso"}) do
            local part = char:FindFirstChild(name)
            if part and part:IsA("BasePart") then
                local sp, on = Camera:WorldToViewportPoint(part.Position)
                if on and sp.Z > 0 then
                    local d = (Vector2.new(sp.X, sp.Y) - mousePos).Magnitude
                    if d < bestD then
                        bestD = d
                        bestPart = part
                    end
                end
            end
        end
        return bestPart or head or hrp
    end
end

local function predictPartPosition(part)
    if not part then return nil end
    local pos = part.Position
    if not State.Aim.Prediction then return pos end
    local vel = part.AssemblyLinearVelocity or part.Velocity or Vector3.zero
    local strength = clamp(State.Aim.PredictionStrength or 0.12, 0, 0.5)
    return pos + (vel * strength)
end

local function getTargetScore(plr, part)
    local myHRP = LP.Character and getHRP(LP.Character)
    if not myHRP or not part then return nil end

    local worldPos = predictPartPosition(part)
    local sp, on = Camera:WorldToViewportPoint(worldPos)
    if not on or sp.Z <= 0 then return nil end

    local mousePos = UIS:GetMouseLocation()
    local fovDist = (Vector2.new(sp.X, sp.Y) - mousePos).Magnitude
    if fovDist > State.Aim.FOV then return nil end

    local worldDist = (myHRP.Position - worldPos).Magnitude
    if worldDist > State.Aim.MaxDistance then return nil end

    if not isVisible(part) then return nil end

    local hum = getHum(plr.Character)
    local hp = hum and hum.Health or 100

    local score = fovDist
    if State.Aim.Priority == "Distance" then
        score = worldDist * 0.05 + fovDist * 0.3
    elseif State.Aim.Priority == "Health" then
        score = hp * 2 + fovDist * 0.5
    else
        score = fovDist + (worldDist * 0.01)
    end

    return score, fovDist, worldDist
end

local function getBestTarget()
    local now = os.clock()

    if State.Aim.Sticky and validTargetPlayer(lockedTarget) and now <= lockedUntil then
        local part = getAimPartForPlayer(lockedTarget)
        if part then
            local score, fovDist = getTargetScore(lockedTarget, part)
            if score and fovDist <= (State.Aim.FOV * 1.15) then
                return lockedTarget, part
            end
        end
    end

    local bestPlr, bestPart, bestScore = nil, nil, math.huge
    for _,plr in ipairs(Players:GetPlayers()) do
        if validTargetPlayer(plr) then
            local part = getAimPartForPlayer(plr)
            if part then
                local score = getTargetScore(plr, part)
                if score and score < bestScore then
                    bestScore = score
                    bestPlr = plr
                    bestPart = part
                end
            end
        end
    end

    if bestPlr then
        lockedTarget = bestPlr
        lockedUntil = now + (State.Aim.StickyTime or 0.35)
    else
        lockedTarget = nil
    end
    return bestPlr, bestPart
end

local function aimAt(part)
    if not part then return end
    local predicted = predictPartPosition(part)
    if not predicted then return end
    local camPos = Camera.CFrame.Position
    local goal = CFrame.new(camPos, predicted)

    local screenPos, on = Camera:WorldToViewportPoint(predicted)
    if on then
        local mousePos = UIS:GetMouseLocation()
        local delta = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
        if delta <= (State.Aim.Deadzone or 0) then return end
    end

    local smooth = clamp(State.Aim.Smooth, 0.01, 1)
    Camera.CFrame = Camera.CFrame:Lerp(goal, smooth)
end

--==================== RAGE ACTIONS ====================--
local lastAttack = 0
local spinAngle = 0

local function doAutoAttack()
    local now = os.clock()
    if now - lastAttack < State.Rage.AttackInterval then return end
    lastAttack = now
    pcall(function()
        if mouse1click then mouse1click() return end
        if mouse1press and mouse1release then
            mouse1press()
            task.delay(0.02, function() pcall(mouse1release) end)
            return
        end
    end)
    pcall(function()
        VirtualUser:Button1Down(Vector2.new(0,0), Camera.CFrame)
        task.delay(0.02, function()
            pcall(function() VirtualUser:Button1Up(Vector2.new(0,0), Camera.CFrame) end)
        end)
    end)
end

local function rageSpinAndChase(targetPlr, targetPart, dt)
    local char = LP.Character
    local hrp = char and getHRP(char)
    local hum = char and getHum(char)
    if not hrp or not hum or not targetPart then return end

    if State.Rage.SpinBot then
        spinAngle += dt * State.Rage.SpinSpeed
        local pos = hrp.Position
        local base = CFrame.new(pos, Vector3.new(targetPart.Position.X, pos.Y, targetPart.Position.Z))
        hrp.CFrame = base * CFrame.Angles(0, spinAngle, 0)
    end

    local targetPos = targetPart.Position
    if State.Rage.TeleportBehind then
        local back = (targetPart.CFrame.LookVector * -1) * State.Rage.BehindDistance
        targetPos = targetPart.Position + back
    end

    local dist = (targetPos - hrp.Position).Magnitude
    if State.Rage.ChaseTarget and dist > State.Rage.ChaseDistance then
        local newPos = hrp.Position:Lerp(targetPos, clamp(State.Rage.ChaseSpeed, 0.01, 1))
        local lookAt = Vector3.new(targetPart.Position.X, hrp.Position.Y, targetPart.Position.Z)
        local cf = CFrame.new(newPos, lookAt)
        if State.Rage.SpinBot then
            hrp.CFrame = cf * CFrame.Angles(0, spinAngle, 0)
        else
            hrp.CFrame = cf
        end
    end

    if State.Rage.AutoAttack and dist <= (State.Rage.ChaseDistance + 12) then
        doAutoAttack()
    end
end

--==================== MAIN LOOP ====================--
local acc = 0
RunService.RenderStepped:Connect(function(dt)
    if not gui.Parent then return end

    statusLbl.Text = "MODE: " .. string.upper(State.Mode) .. " | AIM: " .. (aimIsActive() and "ON" or "OFF")
    statusLbl.TextColor3 = State.Master and ((State.Mode == "Rage") and Theme.Accent2 or Theme.On) or Theme.Muted

    crosshairH.Visible = State.Master and State.Misc.Crosshair
    crosshairV.Visible = State.Master and State.Misc.Crosshair
    crosshairH.BackgroundColor3 = (State.Mode == "Rage") and Theme.Accent or Theme.Blue
    crosshairV.BackgroundColor3 = (State.Mode == "Rage") and Theme.Accent or Theme.Blue

    if State.Master and State.Move.Noclip then
        if not noclipConn then setNoclip(true) end
    else
        if noclipConn then setNoclip(false) end
    end

    if State.UIVisible and State.UI.MouseUnlock then
        applyMouseMode()
    end

    updateFly()

    acc += dt
    if acc >= 0.25 then
        acc = 0
        if State.Master then applyHumanoid() end
        applyHitboxes()
    end

    updateESP()

    if fovCircle then
        fovCircle.Visible = State.Master and State.Aim.Enabled and State.Aim.ShowFOV
        fovCircle.Radius = State.Aim.FOV
        fovCircle.Position = UIS:GetMouseLocation()
        fovCircle.Color = (State.Mode == "Rage") and Theme.Accent2 or Theme.Blue
    end

    if not State.Master then return end

    local targetPlr, targetPart = nil, nil
    local needTarget = State.Aim.Enabled or (State.Mode == "Rage" and (State.Rage.ChaseTarget or State.Rage.SpinBot or State.Rage.AutoAttack))
    if needTarget then
        targetPlr, targetPart = getBestTarget()
        if targetPlr and not validTargetPlayer(targetPlr) then
            lockedTarget = nil
            targetPlr, targetPart = nil, nil
        end
    end

    if targetPart and aimIsActive() then
        aimAt(targetPart)
    end

    if State.Mode == "Rage" and targetPlr and targetPart then
        rageSpinAndChase(targetPlr, targetPart, dt)
    end
end)

--==================== CLEANUP ====================--
gui.AncestryChanged:Connect(function(_, parent)
    if parent then return end
    safeDisconnect(noclipConn)
    stopFly()
    clearAllESP()
    if fovCircle then pcall(function() fovCircle:Remove() end) end
    restoreHitboxes()
    applyFullBright()
end)

--==================== INIT ====================--
applyModeProfile()
refreshAllControls()
applyPanelStyle()
setUIVisible(State.UIVisible)
setNoclip(State.Master and State.Move.Noclip)
applyFullBright()
applyFPSBoost()
notify("PSP XIT", "v6.3 AIM PRO carregado | Aim sem botão ativo", 4)
