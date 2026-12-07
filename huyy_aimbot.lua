--// ===================== SERVICES =====================
local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace    = game:GetService("Workspace")
local LocalPlayer  = Players.LocalPlayer
local Camera       = Workspace.CurrentCamera or Workspace:WaitForChild("CurrentCamera")

--// an script cu neu chay lai
pcall(function()
    local holder = (type(gethui) == "function") and gethui() or game:GetService("CoreGui")
    local old = holder:FindFirstChild("HuyyAimbot")
    if old then old:Destroy() end
end)
pcall(function() RunService:UnbindFromRenderStep("HuyyAim") end)

local Loaded      = true
local Connections = {}
local function On(c) table.insert(Connections, c) return c end

local function tween(inst, props, time)
    pcall(function()
        TweenService:Create(
            inst,
            TweenInfo.new(time or 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            props
        ):Play()
    end)
end

--// ===================== CONFIG =====================
local CFG = {
    UIKey          = Enum.KeyCode.RightShift,
    AimGun         = true,
    AimSkill       = true,
    SkillKeysText  = "ZXCVFG",
    SkillKeySet    = {},
    Smooth         = 0.35,
    AimDistance    = 900,
    AimPart        = "Head",
    TeamCheck      = false,
    FaceTarget     = true,

    IgnoreFriends  = true,
    IgnoreSafeZone = true,
    AutoSafeParts  = true,

    WalkSpeedOn    = false,
    WalkSpeed      = 190,
    JumpPowerOn    = false,
    JumpPower      = 115,
    WalkOnWater    = false,
    Jitter         = false,

    AntiBan        = false,
}

local DefaultWS, DefaultJP = 16, 50
local UIRefs = {}
local HeldKeys = {}

--// ===================== PERSIST: FRIEND LIST =====================
local Friends = {}
do
    local ok, data = pcall(function() return readfile("huyy_friends.txt") end)
    if ok and type(data) == "string" then
        for name in data:gmatch("[^,]+") do
            name = name:match("^%s*(.-)%s*$")
            if name ~= "" then Friends[name:lower()] = true end
        end
    end
end

local function saveFriends()
    local list = {}
    for n in pairs(Friends) do table.insert(list, n) end
    pcall(function() writefile("huyy_friends.txt", table.concat(list, ",")) end)
end

local friendCache = {}
local function isRealFriend(plr)
    if friendCache[plr.UserId] ~= nil then return friendCache[plr.UserId] end
    local ok, res = pcall(function() return LocalPlayer:IsFriendsWith(plr.UserId) end)
    friendCache[plr.UserId] = (ok and res) or false
    return friendCache[plr.UserId]
end

--// ===================== SAFE ZONES =====================
local Zones     = {}
local SafeParts = {}

task.spawn(function()
    while Loaded and task.wait(2) do
        local found = {}
        for _, d in ipairs(Workspace:GetDescendants()) do
            if d:IsA("BasePart") then
                local n = d.Name:lower()
                local smallEnough = d.Size.X <= 300 and d.Size.Y <= 300 and d.Size.Z <= 300
                if smallEnough and (n:find("safe") or n:find("lobby") or n:find("spawn")) then
                    table.insert(found, d)
                end
            end
        end
        SafeParts = found
    end
end)

local function inSafeZone(pos)
    if not CFG.IgnoreSafeZone then return false end
    if CFG.AutoSafeParts then
        for _, p in ipairs(SafeParts) do
            if p:IsDescendantOf(Workspace) then
                local lp = p.CFrame:PointToObjectSpace(pos)
                local hs = p.Size * 0.5
                if math.abs(lp.X) <= hs.X and math.abs(lp.Y) <= hs.Y and math.abs(lp.Z) <= hs.Z then
                    return true
                end
            end
        end
    end
    for _, z in ipairs(Zones) do
        if (pos - z.pos).Magnitude <= z.r then return true end
    end
    return false
end

--// ===================== MODEL CACHE =====================
local ModelCache = {}

task.spawn(function()
    while Loaded do
        local list = {}
        for _, d in ipairs(Workspace:GetDescendants()) do
            if d:IsA("Model") then
                local hum = d:FindFirstChildOfClass("Humanoid")
                if hum and d:FindFirstChild("HumanoidRootPart") then
                    table.insert(list, d)
                end
            end
        end
        ModelCache = list
        task.wait(0.5)
    end
end)

--// ===================== CORE: TARGET / AIM =====================
local function parseSkillKeys(str)
    local t = {}
    for ch in str:gmatch("%a") do
        local kc = Enum.KeyCode[string.upper(ch)]
        if kc then t[kc] = true end
    end
    return t
end
CFG.SkillKeySet = parseSkillKeys(CFG.SkillKeysText)

local function isValidModel(m)
    if not m:IsA("Model") or m == LocalPlayer.Character then return false end
    local hum = m:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return false end
    if not m:FindFirstChild("HumanoidRootPart") then return false end

    local plr = Players:GetPlayerFromCharacter(m)
    if plr then
        if plr == LocalPlayer then return false end
        if CFG.TeamCheck and LocalPlayer.Team and plr.Team == LocalPlayer.Team then return false end
        if CFG.IgnoreFriends then
            if Friends[plr.Name:lower()] or isRealFriend(plr) then return false end
        end
    end
    return true
end

local function getTargetPart(m)
    return m:FindFirstChild(CFG.AimPart)
        or m:FindFirstChild("Head")
        or m:FindFirstChild("HumanoidRootPart")
        or m:FindFirstChild("UpperTorso")
end

local function getNearestTarget()
    local myChar = LocalPlayer.Character
    local root = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not root then return nil end

    local cam = Workspace.CurrentCamera or Camera
    local center = cam.ViewportSize * 0.5
    local best, bestScore = nil, math.huge

    for _, m in ipairs(ModelCache) do
        if isValidModel(m) then
            local part = getTargetPart(m)
            if part then
                local dist = (part.Position - root.Position).Magnitude
                if dist <= CFG.AimDistance and not inSafeZone(part.Position) then
                    local sp, vis = cam:WorldToViewportPoint(part.Position)
                    if vis then
                        local score = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                        if score < bestScore then
                            bestScore = score
                            best = part
                        end
                    end
                end
            end
        end
    end
    return best
end

local function countTargets()
    local myChar = LocalPlayer.Character
    local root = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not root then return 0 end
    local n = 0
    for _, m in ipairs(ModelCache) do
        if isValidModel(m) then
            local part = getTargetPart(m)
            if part
                and (part.Position - root.Position).Magnitude <= CFG.AimDistance
                and not inSafeZone(part.Position) then
                n = n + 1
            end
        end
    end
    return n
end

local function aimAt(part, snap)
    if not part then return end
    local cam = Workspace.CurrentCamera or Camera
    local look = CFrame.lookAt(cam.CFrame.Position, part.Position)

    if snap then
        cam.CFrame = look
        if CFG.FaceTarget then
            local char = LocalPlayer.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if root and hum and hum.Health > 0 then
                local flat = Vector3.new(part.Position.X, root.Position.Y, part.Position.Z)
                root.CFrame = CFrame.lookAt(root.Position, flat)
            end
        end
    else
        cam.CFrame = cam.CFrame:Lerp(look, math.clamp(CFG.Smooth, 0.05, 1))
    end
end

--// ===================== CORE: STATS =====================
local function getHum()
    local char = LocalPlayer.Character
    return char and char:FindFirstChildOfClass("Humanoid")
end

local function restoreSpeed()
    CFG.WalkSpeedOn = false
    local hum = getHum()
    if hum then hum.WalkSpeed = DefaultWS end
    if UIRefs.ws then UIRefs.ws:Set(false) end
end

local function restoreJump()
    CFG.JumpPowerOn = false
    local hum = getHum()
    if hum then hum.JumpPower = DefaultJP end
    if UIRefs.jp then UIRefs.jp:Set(false) end
end

local function restoreAll()
    restoreSpeed()
    restoreJump()
    CFG.WalkOnWater = false
    if UIRefs.water then UIRefs.water:Set(false) end
end

--// ===================== CORE: WATER WALK PAD =====================
local waterPad = Instance.new("Part")
waterPad.Name = "huyy_waterpad"
waterPad.Size = Vector3.new(8, 1, 8)
waterPad.Anchored = true
waterPad.CanCollide = false
waterPad.Transparency = 1
waterPad.Material = Enum.Material.SmoothPlastic

local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Exclude
waterParams.FilterDescendantsInstances = { waterPad }
waterParams.IgnoreWater = false

--// ===================== CORE: ANTIBAN =====================
local antiBanHooked = false

local function enableAntiBan()
    if antiBanHooked then return true end
    local ok = pcall(function()
        local mt = getrawmetatable(game)
        local old = mt.__namecall
        setreadonly(mt, false)
        mt.__namecall = newcclosure(function(self, ...)
            local method = getnamecallmethod()
            if method == "Kick" and self == LocalPlayer then
                return nil
            end
            return old(self, ...)
        end)
        setreadonly(mt, true)
    end)
    antiBanHooked = ok
    return ok
end

--// ===================== UI CORE =====================
local C = {
    BG      = Color3.fromRGB(13, 14, 16),
    Panel   = Color3.fromRGB(24, 25, 29),
    Dark    = Color3.fromRGB(18, 19, 22),
    Row     = Color3.fromRGB(30, 31, 36),
    RowHov  = Color3.fromRGB(42, 44, 50),
    Page    = Color3.fromRGB(16, 17, 20),
    Gold    = Color3.fromRGB(255, 197, 61),
    GoldDim = Color3.fromRGB(190, 145, 45),
    Teal    = Color3.fromRGB(64, 208, 186),
    Text    = Color3.fromRGB(240, 240, 243),
    Sub     = Color3.fromRGB(148, 150, 158),
    Red     = Color3.fromRGB(240, 95, 95),
    Line    = Color3.fromRGB(255, 255, 255),
}

local function New(class, props)
    local inst = Instance.new(class)
    for k, v in pairs(props) do
        if k ~= "Parent" then inst[k] = v end
    end
    if props.Parent then inst.Parent = props.Parent end
    return inst
end

local function Corner(inst, r)
    return New("UICorner", { CornerRadius = UDim.new(0, r or 10) }, inst)
end

local function Stroke(inst, color, transp, thick)
    return New("UIStroke", {
        Color = color,
        Transparency = transp or 0,
        Thickness = thick or 1.2,
    }, inst)
end

local function Hairline(inst)
    return Stroke(inst, C.Line, 0.93, 1)
end

local Lib = {}
local StatusLabel = nil

local function tryBuild(label, fn)
    local ok, err = pcall(fn)
    if not ok then
        warn("[HuyyAimbot] " .. label .. " -> " .. tostring(err))
        if StatusLabel then
            StatusLabel.TextColor3 = C.Red
            StatusLabel.Text = "ERROR: " .. label .. " - " .. tostring(err)
        end
    end
end

local SearchMap = setmetatable({}, { __mode = "k" })

function Lib:register(tab, frame, searchText)
    SearchMap[frame] = searchText or ""
    table.insert(tab.Rows, frame)
end

function Lib:Filter(text)
    local tab = self.ActiveTab
    if not tab then return end
    text = (text or ""):lower()
    if text == "" then
        for _, row in ipairs(tab.Rows) do row.Visible = true end
        return
    end
    for _, row in ipairs(tab.Rows) do
        local t = SearchMap[row]
        if t == nil then
            row.Visible = true
        else
            row.Visible = t:lower():find(text, 1, true) ~= nil
        end
    end
end

function Lib:SelectTab(tab)
    for _, t in ipairs(self.Tabs) do
        local active = (t == tab)
        t.Page.Visible = active
        t.Button.BackgroundColor3 = active and C.Gold or C.Dark
        t.Button.TextColor3 = active and C.BG or C.Sub
    end
    self.ActiveTab = tab
    self:Filter(self.SearchBox.Text)
end

function Lib:AddTab(name)
    local btn = New("TextButton", {
        Size = UDim2.fromOffset(110, 28),
        BackgroundColor3 = C.Dark,
        Text = name,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = C.Sub,
        AutoButtonColor = false,
        Parent = self.TabBar,
        LayoutOrder = #self.Tabs + 1,
    })
    Corner(btn, 8)

    local page = New("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(12, 134),
        Size = UDim2.new(1, -24, 1, -166),
        ScrollBarThickness = 5,
        ScrollBarImageColor3 = C.GoldDim,
        ScrollBarImageTransparency = 0.25,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
        Parent = self.Main,
    })
    New("UIPadding", {
        PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 14),
        PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10),
    }, page)
    New("UIListLayout", {
        FillDirection = Enum.FillDirection.Vertical,
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = page,
    })

    local tab = { Button = btn, Page = page, Rows = {}, Name = name }
    btn.Activated:Connect(function() self:SelectTab(tab) end)
    table.insert(self.Tabs, tab)
    if #self.Tabs == 1 then self:SelectTab(tab) end
    return tab
end

function Lib:Section(tab, text)
    local f = New("Frame", {
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = C.Panel,
        Parent = tab.Page,
    })
    Corner(f, 10)
    Stroke(f, C.Gold, 0.7, 1)
    New("UIGradient", {
        Color = ColorSequence.new(Color3.fromRGB(36, 37, 43), Color3.fromRGB(25, 26, 30)),
        Rotation = 90,
    }, f)
    New("TextLabel", {
        Size = UDim2.new(1, 0, 1, -4),
        BackgroundTransparency = 1,
        Text = text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = C.Gold,
        Parent = f,
    })
    New("Frame", {
        Size = UDim2.new(1, -44, 0, 1),
        Position = UDim2.new(0, 22, 1, -3),
        BackgroundColor3 = C.Gold,
        Transparency = 0.55,
        Parent = f,
    })
    self:register(tab, f, text)
    return f
end

function Lib:Toggle(tab, text, default, cb)
    local row = New("TextButton", {
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = C.Row,
        Text = "",
        AutoButtonColor = false,
        Parent = tab.Page,
    })
    Corner(row, 10)
    Hairline(row)

    New("TextLabel", {
        Size = UDim2.new(1, -76, 1, 0),
        Position = UDim2.fromOffset(14, 0),
        BackgroundTransparency = 1,
        Text = text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = C.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })

    local box = New("Frame", {
        Size = UDim2.fromOffset(36, 22),
        Position = UDim2.new(1, -48, 0.5, 0),
        AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = C.Dark,
        Parent = row,
    })
    Corner(box, 7)
    local boxStroke = Stroke(box, C.Gold, 0.35, 1.3)

    local check = New("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "",
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextColor3 = C.BG,
        ZIndex = 2,
        Parent = box,
    })

    local state = default and true or false
    local function paint(animate)
        if animate then
            tween(box, { BackgroundColor3 = state and C.Gold or C.Dark }, 0.14)
            tween(boxStroke, { Transparency = state and 1 or 0.35 }, 0.14)
        else
            box.BackgroundColor3 = state and C.Gold or C.Dark
            boxStroke.Transparency = state and 1 or 0.35
        end
        check.Text = state and "✓" or ""
    end

    local obj = {}
    local function set(v, fire)
        v = v and true or false
        if v == state then paint(false) return end
        state = v
        paint(true)
        if fire and cb then cb(state) end
    end

    function obj:Set(v) set(v, true) end
    function obj:Get() return state end

    row.Activated:Connect(function() set(not state, true) end)
    row.MouseEnter:Connect(function() row.BackgroundColor3 = C.RowHov end)
    row.MouseLeave:Connect(function() row.BackgroundColor3 = C.Row end)
    paint(false)
    if cb then cb(state) end
    self:register(tab, row, text)
    return obj
end

function Lib:Slider(tab, text, min, max, default, cb)
    local row = New("Frame", {
        Size = UDim2.new(1, 0, 0, 58),
        BackgroundColor3 = C.Row,
        Parent = tab.Page,
    })
    Corner(row, 10)
    Hairline(row)

    New("TextLabel", {
        Size = UDim2.new(1, -116, 0, 18),
        Position = UDim2.fromOffset(14, 8),
        BackgroundTransparency = 1,
        Text = text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = C.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })

    local box = New("TextBox", {
        Size = UDim2.fromOffset(92, 22),
        Position = UDim2.new(1, -106, 0, 6),
        BackgroundColor3 = C.Dark,
        Text = tostring(default),
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextColor3 = C.Gold,
        ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Center,
        Parent = row,
    })
    Corner(box, 6)
    Stroke(box, C.Gold, 0.6, 1)

    local bar = New("Frame", {
        Size = UDim2.new(1, -28, 0, 6),
        Position = UDim2.new(0, 14, 0, 40),
        BackgroundColor3 = C.Dark,
        Parent = row,
    })
    Corner(bar, 3)

    local fill = New("Frame", {
        Size = UDim2.fromScale(0, 1),
        BackgroundColor3 = C.Gold,
        Parent = bar,
    })
    Corner(fill, 3)
    New("UIGradient", {
        Color = ColorSequence.new(C.Gold, C.GoldDim),
        Rotation = 90,
    }, fill)

    local knob = New("Frame", {
        Size = UDim2.fromOffset(16, 16),
        Position = UDim2.fromScale(0, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = C.Gold,
        ZIndex = 3,
        Parent = bar,
    })
    Corner(knob, 8)
    Stroke(knob, C.Line, 0.4, 1.5)

    local function setValue(v, fire)
        v = math.floor(math.clamp(v, min, max) + 0.5)
        local frac = (v - min) / math.max(1, max - min)
        fill.Size = UDim2.fromScale(frac, 1)
        knob.Position = UDim2.fromScale(frac, 0.5)
        box.Text = tostring(v)
        if fire and cb then cb(v) end
    end

    local function fromX(x)
        local rel = (x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X)
        setValue(min + math.clamp(rel, 0, 1) * (max - min), true)
    end

    local dragging = false
    bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Mouse1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            fromX(input.Position.X)
        end
    end)
    On(UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.Mouse1
            or input.UserInputType == Enum.UserInputType.Touch) then
            fromX(input.Position.X)
        end
    end))
    On(UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Mouse1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))

    box.FocusLost:Connect(function()
        local n = tonumber(box.Text)
        if n then setValue(n, true) else setValue(min, true) end
    end)

    setValue(default, false)
    self:register(tab, row, text)
    return { Set = function(_, v) setValue(v, false) end }
end

function Lib:Button(tab, text, cb)
    local btn = New("TextButton", {
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundColor3 = C.Row,
        Text = text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = C.Gold,
        AutoButtonColor = false,
        Parent = tab.Page,
    })
    Corner(btn, 10)
    Hairline(btn)
    local s = Stroke(btn, C.Gold, 1, 1.2)
    btn.MouseEnter:Connect(function()
        s.Transparency = 0.2
        btn.BackgroundColor3 = C.RowHov
        btn.TextColor3 = C.Text
    end)
    btn.MouseLeave:Connect(function()
        s.Transparency = 1
        btn.BackgroundColor3 = C.Row
        btn.TextColor3 = C.Gold
    end)
    btn.Activated:Connect(function() if cb then cb() end end)
    self:register(tab, btn, text)
    return btn
end

function Lib:InputRow(tab, text, placeholder, cb)
    local row = New("Frame", {
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundColor3 = C.Row,
        Parent = tab.Page,
    })
    Corner(row, 10)
    Hairline(row)

    New("TextLabel", {
        Size = UDim2.new(1, -210, 1, 0),
        Position = UDim2.fromOffset(14, 0),
        BackgroundTransparency = 1,
        Text = text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = C.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })

    local box = New("TextBox", {
        Size = UDim2.fromOffset(176, 26),
        Position = UDim2.new(1, -190, 0.5, 0),
        AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = C.Dark,
        PlaceholderText = placeholder,
        PlaceholderColor3 = C.Sub,
        Text = "",
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextColor3 = C.Text,
        ClearTextOnFocus = false,
        Parent = row,
    })
    Corner(box, 7)
    Stroke(box, C.Gold, 0.6, 1)
    box.FocusLost:Connect(function() if cb then cb(box.Text) end end)
    self:register(tab, row, text)
    return box
end

function Lib:Label(tab, text)
    local lbl = New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = C.Dark,
        Text = text,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextColor3 = C.Sub,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = tab.Page,
    })
    Corner(lbl, 10)
    Hairline(lbl)
    New("UIPadding", {
        PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9),
        PaddingLeft = UDim.new(0, 13), PaddingRight = UDim.new(0, 13),
    }, lbl)
    self:register(tab, lbl, text)
    return {
        Set = function(_, t)
            lbl.Text = t
            SearchMap[lbl] = t
        end,
    }
end

--// ===================== WINDOW =====================
function Lib:Window(cfg)
    local holder = (type(gethui) == "function") and gethui() or game:GetService("CoreGui")

    local screen = New("ScreenGui", {
        Name = cfg.Name or "HuyyAimbot",
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset = true,
        Parent = holder,
    })

    --// shadow
    local shadow = New("Frame", {
        Size = UDim2.fromOffset(592, 456),
        Position = UDim2.new(0.5, 5, 0.5, 8),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 0.45,
        Parent = screen,
    })
    Corner(shadow, 18)

    local main = New("Frame", {
        Size = UDim2.fromOffset(580, 444),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = C.BG,
        Parent = screen,
    })
    Corner(main, 16)
    Stroke(main, C.Teal, 0.3, 1.6)

    --// title bar
    local top = New("Frame", {
        Size = UDim2.new(1, 0, 0, 54),
        BackgroundColor3 = C.Panel,
        Parent = main,
    })
    Corner(top, 16)
    New("UIGradient", {
        Color = ColorSequence.new(Color3.fromRGB(34, 35, 41), Color3.fromRGB(22, 23, 26)),
        Rotation = 90,
    }, top)
    New("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        Position = UDim2.new(0, 0, 1, -1),
        BackgroundColor3 = C.Gold,
        Transparency = 0.7,
        Parent = top,
    })

    local logo = New("Frame", {
        Size = UDim2.fromOffset(30, 30),
        Position = UDim2.fromOffset(14, 12),
        BackgroundColor3 = C.Gold,
        Parent = top,
    })
    Corner(logo, 9)
    New("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "H",
        Font = Enum.Font.GothamBlack,
        TextSize = 17,
        TextColor3 = C.BG,
        Parent = logo,
    })

    New("TextLabel", {
        Size = UDim2.new(1, -230, 0, 22),
        Position = UDim2.fromOffset(54, 9),
        BackgroundTransparency = 1,
        Text = cfg.Title or "Huyy Aimbot",
        Font = Enum.Font.GothamBlack,
        TextSize = 19,
        TextColor3 = C.Gold,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = top,
    })
    New("TextLabel", {
        Size = UDim2.new(1, -230, 0, 14),
        Position = UDim2.fromOffset(54, 32),
        BackgroundTransparency = 1,
        Text = cfg.Sub or "",
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = C.Sub,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = top,
    })

    local keyPill = New("Frame", {
        Size = UDim2.fromOffset(96, 22),
        Position = UDim2.new(1, -148, 0.5, 0),
        AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = C.Dark,
        Parent = top,
    })
    Corner(keyPill, 11)
    Stroke(keyPill, C.Gold, 0.55, 1)
    New("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "RightShift: UI",
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextColor3 = C.Gold,
        Parent = keyPill,
    })

    local hideBtn = New("TextButton", {
        Size = UDim2.fromOffset(30, 30),
        Position = UDim2.new(1, -44, 0.5, 0),
        AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = C.Gold,
        Text = "×",
        Font = Enum.Font.GothamBold,
        TextSize = 20,
        TextColor3 = C.BG,
        AutoButtonColor = false,
        Parent = top,
    })
    Corner(hideBtn, 9)

    --// restore button (hien khi an menu)
    local restoreBtn = New("TextButton", {
        Size = UDim2.fromOffset(46, 46),
        Position = UDim2.new(1, -66, 0.5, 0),
        AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = C.Gold,
        Text = "H",
        Font = Enum.Font.GothamBlack,
        TextSize = 22,
        TextColor3 = C.BG,
        AutoButtonColor = false,
        Visible = false,
        Parent = screen,
    })
    Corner(restoreBtn, 23)
    Stroke(restoreBtn, C.BG, 0.25, 2)

    local function setHidden(hidden)
        main.Visible = not hidden
        shadow.Visible = not hidden
        restoreBtn.Visible = hidden
    end

    hideBtn.Activated:Connect(function() setHidden(true) end)
    restoreBtn.Activated:Connect(function() setHidden(false) end)

    --// drag: keo bang thanh title hoac thanh tab
    local function canDragAt(x, y)
        local ok, objs = pcall(function() return UIS:GetGuiObjectsAtPosition(x, y) end)
        if not ok or not objs then return true end
        for _, o in ipairs(objs) do
            if o:IsA("TextButton") or o:IsA("TextBox") then return false end
        end
        return true
    end

    local function beginDrag(input)
        if input.UserInputType ~= Enum.UserInputType.Mouse1
            and input.UserInputType ~= Enum.UserInputType.Touch then return end
        if not canDragAt(input.Position.X, input.Position.Y) then return end

        local center = main.AbsolutePosition + main.AbsoluteSize * 0.5
        main.Position = UDim2.fromOffset(center.X, center.Y)
        shadow.Position = UDim2.fromOffset(center.X + 5, center.Y + 8)

        local mainStart, shadowStart, start = main.Position, shadow.Position, input.Position
        local c2 = On(UIS.InputChanged:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.Mouse1
                or inp.UserInputType == Enum.UserInputType.Touch then
                local d = inp.Position - start
                main.Position = UDim2.fromOffset(mainStart.X.Offset + d.X, mainStart.Y.Offset + d.Y)
                shadow.Position = UDim2.fromOffset(shadowStart.X.Offset + d.X, shadowStart.Y.Offset + d.Y)
            end
        end))
        local c3 = On(UIS.InputEnded:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.Mouse1
                or inp.UserInputType == Enum.UserInputType.Touch then
                c2:Disconnect()
                c3:Disconnect()
            end
        end))
    end

    top.InputBegan:Connect(beginDrag)

    --// tab bar
    local tabBar = New("Frame", {
        Size = UDim2.new(1, -24, 0, 34),
        Position = UDim2.fromOffset(12, 60),
        BackgroundColor3 = C.Row,
        Parent = main,
    })
    Corner(tabBar, 10)
    Hairline(tabBar)
    New("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = tabBar,
    })
    New("UIPadding", {
        PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3),
    }, tabBar)

    tabBar.InputBegan:Connect(beginDrag)

    --// search
    local search = New("TextBox", {
        Size = UDim2.new(1, -24, 0, 28),
        Position = UDim2.fromOffset(12, 100),
        BackgroundColor3 = C.Row,
        PlaceholderText = "   Search features...",
        PlaceholderColor3 = C.Sub,
        Text = "",
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextColor3 = C.Text,
        ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = main,
    })
    Corner(search, 10)
    Hairline(search)
    local sStroke = Stroke(search, C.Gold, 0.7, 1.1)
    search.Focused:Connect(function() sStroke.Transparency = 0.05 end)
    search.FocusLost:Connect(function() sStroke.Transparency = 0.7 end)

    --// page background panel
    New("Frame", {
        Position = UDim2.fromOffset(12, 134),
        Size = UDim2.new(1, -24, 1, -166),
        BackgroundColor3 = C.Page,
        Parent = main,
    })
    -- (panel nay ve truoc cac page nen page luon nam tren)

    --// status pill
    local statusPill = New("Frame", {
        Position = UDim2.new(0, 12, 1, -32),
        Size = UDim2.new(1, -24, 0, 24),
        BackgroundColor3 = C.Row,
        Parent = main,
    })
    Corner(statusPill, 12)
    Hairline(statusPill)

    local statusTick = New("Frame", {
        Size = UDim2.fromOffset(3, 12),
        Position = UDim2.fromOffset(10, 6),
        BackgroundColor3 = C.Gold,
        Parent = statusPill,
    })
    Corner(statusTick, 2)

    StatusLabel = New("TextLabel", {
        Size = UDim2.new(1, -28, 1, 0),
        Position = UDim2.fromOffset(22, 0),
        BackgroundTransparency = 1,
        Text = "Kéo thanh tiêu đề / thanh tab để di chuyển   |   RightShift: ẩn menu",
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = C.Sub,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Parent = statusPill,
    })

    self.Main = main
    self.Shadow = shadow
    self.Screen = screen
    self.TabBar = tabBar
    self.SearchBox = search
    self.Restore = restoreBtn
    self.SetHidden = setHidden
    self.Tabs = {}
    self.ActiveTab = nil

    search:GetPropertyChangedSignal("Text"):Connect(function()
        self:Filter(search.Text)
    end)

    return self
end

--// ===================== BUILD =====================
local Hub = Lib:Window({
    Name = "HuyyAimbot",
    Title = "Huyy Aimbot",
    Sub = "Blox Fruit - v1.3 - Aimbot / Speed / Friends",
})

local PVP  = Hub:AddTab("PVP")
local MISC = Hub:AddTab("MISC")
local FRND = Hub:AddTab("FRIENDS")
local SET  = Hub:AddTab("SETTINGS")

--// ===================== PVP PAGE =====================
tryBuild("PVP page", function()
    Hub:Section(PVP, "AIMBOT")
    Hub:Toggle(PVP, "Auto Aimbot Gun  (giữ chuột trái)", CFG.AimGun, function(v) CFG.AimGun = v end)
    Hub:Toggle(PVP, "Skill Aimbot  (nhắm khi bấm skill)", CFG.AimSkill, function(v) CFG.AimSkill = v end)
    Hub:Toggle(PVP, "Face Target khi bấm skill", CFG.FaceTarget, function(v) CFG.FaceTarget = v end)
    Hub:Slider(PVP, "Aim Smoothness", 5, 100, math.floor(CFG.Smooth * 100), function(v)
        CFG.Smooth = v / 100
    end)
    Hub:Slider(PVP, "Aim Distance", 100, 3000, CFG.AimDistance, function(v)
        CFG.AimDistance = v
    end)

    local partBtn = Hub:Button(PVP, "Aim Part: " .. CFG.AimPart, nil)
    local parts = { "Head", "HumanoidRootPart", "UpperTorso" }
    local partIdx = 1
    partBtn.Activated:Connect(function()
        partIdx = partIdx % #parts + 1
        CFG.AimPart = parts[partIdx]
        partBtn.Text = "Aim Part: " .. CFG.AimPart
    end)

    Hub:InputRow(PVP, "Skill Keys", "ZXCVFG", function(txt)
        CFG.SkillKeysText = txt
        CFG.SkillKeySet = parseSkillKeys(txt)
    end)

    Hub:Toggle(PVP, "Team Check", CFG.TeamCheck, function(v) CFG.TeamCheck = v end)

    local detectLabel = Hub:Label(PVP, "Targets: đang quét...")
    task.spawn(function()
        while Loaded do
            detectLabel:Set("Targets trong vùng nhắm: " .. countTargets() .. "  (0 = không thấy quái/player)")
            task.wait(1)
        end
    end)

    Hub:Section(PVP, "TARGET FILTER")
    Hub:Toggle(PVP, "Ignore Friends", CFG.IgnoreFriends, function(v) CFG.IgnoreFriends = v end)
    Hub:Toggle(PVP, "Ignore player trong vùng Safe", CFG.IgnoreSafeZone, function(v)
        CFG.IgnoreSafeZone = v
    end)
    Hub:Toggle(PVP, "Auto nhận diện safe/spawn/lobby", CFG.AutoSafeParts, function(v)
        CFG.AutoSafeParts = v
    end)
end)

--// ===================== MISC PAGE =====================
tryBuild("MISC page", function()
    Hub:Section(MISC, "MISC PVP")
    Hub:Slider(MISC, "Input WalkSpeed", 16, 500, CFG.WalkSpeed, function(v)
        CFG.WalkSpeed = v
    end)
    Hub:Slider(MISC, "Input JumpPower", 50, 500, CFG.JumpPower, function(v)
        CFG.JumpPower = v
    end)

    UIRefs.jp = Hub:Toggle(MISC, "Change JumpPower", CFG.JumpPowerOn, function(v)
        CFG.JumpPowerOn = v
        if not v then
            local hum = getHum()
            if hum then hum.JumpPower = DefaultJP end
        end
    end)

    UIRefs.ws = Hub:Toggle(MISC, "Change WalkSpeed", CFG.WalkSpeedOn, function(v)
        CFG.WalkSpeedOn = v
        if not v then
            local hum = getHum()
            if hum then hum.WalkSpeed = DefaultWS end
        end
    end)

    UIRefs.water = Hub:Toggle(MISC, "Walk On Water", CFG.WalkOnWater, function(v)
        CFG.WalkOnWater = v
        waterPad.CanCollide = false
        waterPad.Parent = v and Workspace or nil
    end)

    Hub:Toggle(MISC, "Legit Jitter (speed dao động nhẹ)", CFG.Jitter, function(v)
        CFG.Jitter = v
    end)

    Hub:Section(MISC, "ANTIBAN")
    local abLabel = Hub:Label(MISC, "Status: chưa bật")
    Hub:Toggle(MISC, "Anti-Ban", CFG.AntiBan, function(v)
        CFG.AntiBan = v
        if v then
            local ok = enableAntiBan()
            abLabel:Set(ok
                and "Status: kick-hook ACTIVE - stats auto-restore ON"
                or "Status: executor không hỗ trợ hook - chỉ còn stat hygiene")
        else
            abLabel:Set("Status: chưa bật")
        end
    end)
    Hub:Button(MISC, "Reset Stats ngay", function()
        restoreAll()
    end)
end)

--// ===================== FRIENDS PAGE =====================
tryBuild("FRIENDS page", function()
    Hub:Section(FRND, "FRIEND LIST (không aim)")

    local friendLabel
    local function refreshFriendLabel()
        local list = {}
        for n in pairs(Friends) do table.insert(list, n) end
        table.sort(list)
        friendLabel:Set(#list > 0
            and ("Đang ignore: " .. table.concat(list, ", "))
            or "Danh sách rỗng")
    end

    local nameBox = Hub:InputRow(FRND, "Player Name", "ten_nguoi_choi", nil)
    Hub:Button(FRND, "Add Friend", function()
        local n = nameBox.Text:match("^%s*(.-)%s*$"):lower()
        if n ~= "" then
            Friends[n] = true
            saveFriends()
            refreshFriendLabel()
            nameBox.Text = ""
        end
    end)
    Hub:Button(FRND, "Remove Friend", function()
        local n = nameBox.Text:match("^%s*(.-)%s*$"):lower()
        if n ~= "" then
            Friends[n] = nil
            saveFriends()
            refreshFriendLabel()
            nameBox.Text = ""
        end
    end)
    Hub:Button(FRND, "Clear All", function()
        for k in pairs(Friends) do Friends[k] = nil end
        saveFriends()
        refreshFriendLabel()
    end)
    friendLabel = Hub:Label(FRND, "Danh sách rỗng")
    refreshFriendLabel()

    Hub:Section(FRND, "SAFE ZONES (không aim player đứng trong này)")
    local zoneLabel
    Hub:Slider(FRND, "Zone Radius", 10, 500, 60, function(v)
        CFG.ZoneRadius = v
        for _, z in ipairs(Zones) do z.r = v end
    end)
    CFG.ZoneRadius = 60

    Hub:Button(FRND, "Add zone tại vị trí hiện tại", function()
        local root = LocalPlayer.Character
            and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if root then
            table.insert(Zones, { pos = root.Position, r = CFG.ZoneRadius or 60 })
            zoneLabel:Set("Zones: " .. #Zones .. " | Radius: " .. (CFG.ZoneRadius or 60))
        end
    end)
    Hub:Button(FRND, "Clear zones", function()
        for i = #Zones, 1, -1 do Zones[i] = nil end
        zoneLabel:Set("Zones: 0")
    end)
    zoneLabel = Hub:Label(FRND, "Zones: 0 | Radius: 60")
end)

--// ===================== SETTINGS PAGE =====================
tryBuild("SETTINGS page", function()
    Hub:Section(SET, "GENERAL")
    Hub:Label(SET, "UI Key: RightShift (hiện/ẩn)\nKéo: thanh tiêu đề hoặc thanh tab\nAim gun: giữ chuột trái\nAim skill: Z X C V F G (đổi trong PVP)")
    Hub:Button(SET, "Unload", function()
        Loaded = false
        pcall(function() RunService:UnbindFromRenderStep("HuyyAim") end)
        for _, c in ipairs(Connections) do pcall(function() c:Disconnect() end) end
        restoreAll()
        waterPad:Destroy()
        Hub.Screen:Destroy()
    end)
    Hub:Label(SET, "Huyy Aimbot v1.3 - Blox Fruit")
end)

--// ===================== CHARACTER / DEFAULTS =====================
local function captureDefaults(char)
    local hum = char:WaitForChild("Humanoid", 5)
    if not hum then return end
    if hum.WalkSpeed <= 100 then DefaultWS = hum.WalkSpeed end
    if hum.JumpPower <= 200 then DefaultJP = hum.JumpPower end
    waterParams.FilterDescendantsInstances = { char, waterPad }
    if not CFG.WalkSpeedOn then hum.WalkSpeed = DefaultWS end
    if not CFG.JumpPowerOn then hum.JumpPower = DefaultJP end
end

if LocalPlayer.Character then
    task.spawn(captureDefaults, LocalPlayer.Character)
end
On(LocalPlayer.CharacterAdded:Connect(captureDefaults))

--// ===================== INPUT =====================
On(UIS.InputBegan:Connect(function(input, gp)
    if not Loaded then return end
    if input.KeyCode == CFG.UIKey then
        Hub.SetHidden(Hub.Main.Visible)
        return
    end
    if gp then return end
    if CFG.AimSkill and CFG.SkillKeySet[input.KeyCode] then
        HeldKeys[input.KeyCode] = true
        aimAt(getNearestTarget(), true)
    end
end))

On(UIS.InputEnded:Connect(function(input)
    HeldKeys[input.KeyCode] = nil
end))

--// ===================== AIM LOOP (sau camera) =====================
local function aimLoop()
    if not Loaded then return end

    local anyHeld = false
    for _, v in pairs(HeldKeys) do
        if v then anyHeld = true break end
    end

    if CFG.AimSkill and anyHeld then
        aimAt(getNearestTarget(), true)
    elseif CFG.AimGun and UIS:IsMouseButtonPressed(Enum.UserInputType.Mouse1) then
        aimAt(getNearestTarget(), false)
    end
end

local bound = pcall(function()
    RunService:BindToRenderStep("HuyyAim", Enum.RenderPriority.Camera.Value + 1, aimLoop)
end)
if not bound then
    On(RunService.RenderStepped:Connect(aimLoop))
end

--// ===================== STATS LOOP =====================
On(RunService.RenderStepped:Connect(function()
    if not Loaded then return end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")

    if hum then
        if CFG.WalkSpeedOn then
            local v = CFG.WalkSpeed
            if CFG.Jitter then v = math.max(16, v + math.random(-2, 2)) end
            hum.WalkSpeed = v
        end
        if CFG.JumpPowerOn then
            hum.UseJumpPower = true
            hum.JumpPower = CFG.JumpPower
        end
    end

    if CFG.WalkOnWater and char then
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then
            local hit = Workspace:Raycast(root.Position, Vector3.new(0, -25, 0), waterParams)
            if hit and hit.Material == Enum.Material.Water then
                waterPad.CFrame = CFrame.new(root.Position.X, hit.Position.Y + 1.2, root.Position.Z)
                waterPad.CanCollide = true
            else
                waterPad.CanCollide = false
            end
        end
    elseif waterPad then
        waterPad.CanCollide = false
    end
end))

print("[Huyy Aimbot v1.3] loaded | RightShift = UI")
