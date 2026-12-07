--// ===================== SERVICES =====================
local Players     = game:GetService("Players")
local RunService  = game:GetService("RunService")
local UIS         = game:GetService("UserInputService")
local Workspace   = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer
local Camera      = Workspace.CurrentCamera or Workspace:WaitForChild("CurrentCamera")

local Loaded      = true
local Connections = {}
local function On(c) table.insert(Connections, c) return c end

--// ===================== CONFIG =====================
local CFG = {
    UIKey          = Enum.KeyCode.RightShift, -- hiện/ẩn GUI
    AimGun         = true,   -- aimbot súng (giữ chuột trái)
    AimSkill       = true,   -- aimbot chiêu (bấm Z/X/C/V...)
    SkillKeysText  = "ZXCVFG",
    SkillKeySet    = {},
    Smooth         = 0.35,   -- độ mượt khi aim súng
    AimDistance    = 900,
    AimPart        = "Head",
    TeamCheck      = false,
    FaceTarget     = true,   -- xoay người nhìn target khi bấm skill

    IgnoreFriends  = true,
    IgnoreSafeZone = true,
    AutoSafeParts  = true,   -- tự nhận vùng safe/spawn/lobby trong map

    WalkSpeedOn    = false,
    WalkSpeed      = 190,
    JumpPowerOn    = false,
    JumpPower      = 115,
    WalkOnWater    = false,
    Jitter         = false,  -- dao động nhẹ speed cho tự nhiên

    AntiBan        = false,
}

local DefaultWS, DefaultJP = 16, 50
local UIRefs = {}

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
local Zones     = {} -- {pos = Vector3, r = number}
local SafeParts = {}

task.spawn(function()
    while Loaded and task.wait(2) do
        local found = {}
        for _, d in ipairs(Workspace:GetDescendants()) do
            if d:IsA("BasePart") then
                local n = d.Name:lower()
                if n:find("safe") or n:find("lobby") or n:find("spawn") then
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

    local containers = { Workspace }
    for _, n in ipairs({"Enemies", "NPC", "Monsters"}) do
        local f = Workspace:FindFirstChild(n)
        if f then table.insert(containers, f) end
    end

    for _, c in ipairs(containers) do
        for _, m in ipairs(c:GetChildren()) do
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
    end
    return best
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

--// ===================== UI LIBRARY =====================
local C = {
    BG     = Color3.fromRGB(16, 16, 18),
    Panel  = Color3.fromRGB(26, 26, 28),
    Dark   = Color3.fromRGB(20, 20, 22),
    Row    = Color3.fromRGB(33, 33, 36),
    RowHov = Color3.fromRGB(43, 43, 47),
    Gold   = Color3.fromRGB(245, 187, 44),
    Teal   = Color3.fromRGB(70, 200, 170),
    Text   = Color3.fromRGB(238, 238, 238),
    Sub    = Color3.fromRGB(145, 145, 150),
}

local function New(class, props)
    local inst = Instance.new(class)
    for k, v in pairs(props) do
        if k ~= "Parent" then inst[k] = v end
    end
    if props.Parent then inst.Parent = props.Parent end
    return inst
end

local Lib = {}

function Lib:register(tab, frame, searchText)
    frame.SearchText = searchText or ""
    table.insert(tab.Rows, frame)
end

function Lib:Filter(text)
    local tab = self.ActiveTab
    if not tab then return end
    text = (text or ""):lower()
    for _, row in ipairs(tab.Rows) do
        local t = (row.SearchText or ""):lower()
        row.Visible = (text == "") or (t:find(text, 1, true) ~= nil)
    end
end

function Lib:SelectTab(tab)
    for _, t in ipairs(self.Tabs) do
        local active = (t == tab)
        t.Page.Visible = active
        t.Button.TextColor3 = active and C.Gold or C.Sub
        t.Button.BackgroundColor3 = active and C.Row or C.Dark
        t.Underline.Visible = active
    end
    self.ActiveTab = tab
    self:Filter(self.SearchBox.Text)
end

function Lib:AddTab(name)
    local btn = New("TextButton", {
        Size = UDim2.fromOffset(96, 26),
        BackgroundColor3 = C.Dark,
        Text = name,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = C.Sub,
        AutoButtonColor = false,
        Parent = self.TabBar,
        LayoutOrder = #self.Tabs + 1,
    })
    New("UICorner", { CornerRadius = UDim.new(0, 6) }, btn)

    local underline = New("Frame", {
        Size = UDim2.new(1, -18, 0, 2),
        Position = UDim2.new(0, 9, 1, -3),
        BackgroundColor3 = C.Gold,
        Visible = false,
        Parent = btn,
    })

    local page = New("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 126),
        Size = UDim2.new(1, 0, 1, -136),
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = C.Gold,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
        Parent = self.Main,
    })
    New("UIPadding", {
        PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 12),
        PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
    }, page)
    New("UIListLayout", {
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = page,
    })

    local tab = { Button = btn, Page = page, Underline = underline, Rows = {}, Name = name }
    btn.Activated:Connect(function() self:SelectTab(tab) end)
    table.insert(self.Tabs, tab)
    if #self.Tabs == 1 then self:SelectTab(tab) end
    return tab
end

function Lib:Section(tab, text)
    local f = New("Frame", {
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = C.Row,
        Parent = tab.Page,
    })
    New("UICorner", { CornerRadius = UDim.new(0, 6) }, f)
    New("TextLabel", {
        Size = UDim2.new(1, 0, 1, -3),
        BackgroundTransparency = 1,
        Text = text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = C.Gold,
        Parent = f,
    })
    New("Frame", {
        Size = UDim2.new(1, -24, 0, 1),
        Position = UDim2.new(0, 12, 1, -3),
        BackgroundColor3 = C.Gold,
        Transparency = 0.55,
        Parent = f,
    })
    self:register(tab, f, text)
    return f
end

function Lib:Toggle(tab, text, default, cb)
    local row = New("TextButton", {
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundColor3 = C.Row,
        Text = "",
        AutoButtonColor = false,
        Parent = tab.Page,
    })
    New("UICorner", { CornerRadius = UDim.new(0, 6) }, row)
    New("TextLabel", {
        Size = UDim2.new(1, -70, 1, 0),
        Position = UDim2.fromOffset(12, 0),
        BackgroundTransparency = 1,
        Text = text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = C.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })

    local box = New("Frame", {
        Size = UDim2.fromOffset(30, 22),
        Position = UDim2.new(1, -42, 0.5, 0),
        AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = C.Dark,
        Parent = row,
    })
    New("UICorner", { CornerRadius = UDim.new(0, 5) }, box)
    local stroke = New("UIStroke", { Color = C.Gold, Thickness = 1.4 }, box)

    local state = default and true or false
    local function paint()
        box.BackgroundColor3 = state and C.Gold or C.Dark
        stroke.Transparency = state and 1 or 0
    end

    local obj = {}
    local function set(v, fire)
        v = v and true or false
        if v == state then paint() return end
        state = v
        paint()
        if fire and cb then cb(state) end
    end

    function obj:Set(v) set(v, true) end
    function obj:Get() return state end

    row.Activated:Connect(function() set(not state, true) end)
    paint()
    if cb then cb(state) end
    self:register(tab, row, text)
    return obj
end

function Lib:Slider(tab, text, min, max, default, cb)
    local row = New("Frame", {
        Size = UDim2.new(1, 0, 0, 54),
        BackgroundColor3 = C.Row,
        Parent = tab.Page,
    })
    New("UICorner", { CornerRadius = UDim.new(0, 6) }, row)
    New("TextLabel", {
        Size = UDim2.new(1, -110, 0, 18),
        Position = UDim2.fromOffset(12, 7),
        BackgroundTransparency = 1,
        Text = text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = C.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })

    local box = New("TextBox", {
        Size = UDim2.fromOffset(84, 20),
        Position = UDim2.new(1, -96, 0, 6),
        BackgroundColor3 = C.Dark,
        Text = tostring(default),
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextColor3 = C.Text,
        ClearTextOnFocus = false,
        Parent = row,
    })
    New("UICorner", { CornerRadius = UDim.new(0, 4) }, box)
    New("UIStroke", { Color = C.Gold, Transparency = 0.65 }, box)

    local bar = New("Frame", {
        Size = UDim2.new(1, -24, 0, 6),
        Position = UDim2.new(0, 12, 0, 37),
        BackgroundColor3 = C.Dark,
        Parent = row,
    })
    New("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)

    local fill = New("Frame", {
        Size = UDim2.fromScale(0, 1),
        BackgroundColor3 = C.Gold,
        Parent = bar,
    })
    New("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)

    local function setValue(v, fire)
        v = math.floor(math.clamp(v, min, max) + 0.5)
        fill.Size = UDim2.fromScale((v - min) / math.max(1, max - min), 1)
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
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = C.Row,
        Text = text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = C.Text,
        AutoButtonColor = false,
        Parent = tab.Page,
    })
    New("UICorner", { CornerRadius = UDim.new(0, 6) }, btn)
    local stroke = New("UIStroke", { Color = C.Gold, Transparency = 1 }, btn)
    btn.MouseEnter:Connect(function()
        stroke.Transparency = 0.15
        btn.BackgroundColor3 = C.RowHov
    end)
    btn.MouseLeave:Connect(function()
        stroke.Transparency = 1
        btn.BackgroundColor3 = C.Row
    end)
    btn.Activated:Connect(function() if cb then cb() end end)
    self:register(tab, btn, text)
    return btn
end

function Lib:InputRow(tab, text, placeholder, cb)
    local row = New("Frame", {
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = C.Row,
        Parent = tab.Page,
    })
    New("UICorner", { CornerRadius = UDim.new(0, 6) }, row)
    New("TextLabel", {
        Size = UDim2.new(1, -200, 1, 0),
        Position = UDim2.fromOffset(12, 0),
        BackgroundTransparency = 1,
        Text = text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = C.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })
    local box = New("TextBox", {
        Size = UDim2.fromOffset(168, 24),
        Position = UDim2.new(1, -180, 0.5, 0),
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
    New("UICorner", { CornerRadius = UDim.new(0, 4) }, box)
    New("UIStroke", { Color = C.Gold, Transparency = 0.65 }, box)
    box.FocusLost:Connect(function() if cb then cb(box.Text) end end)
    self:register(tab, row, text)
    return box
end

function Lib:Label(tab, text)
    local lbl = New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = C.Row,
        Text = text,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextColor3 = C.Sub,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = tab.Page,
    })
    New("UICorner", { CornerRadius = UDim.new(0, 6) }, lbl)
    New("UIPadding", {
        PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
    }, lbl)
    self:register(tab, lbl, text)
    return {
        Set = function(_, t)
            lbl.Text = t
            lbl.SearchText = t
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

    local main = New("Frame", {
        Size = UDim2.fromOffset(560, 432),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = C.BG,
        Parent = screen,
    })
    New("UICorner", { CornerRadius = UDim.new(0, 10) }, main)
    New("UIStroke", { Color = C.Teal, Thickness = 1.6, Transparency = 0.2 }, main)

    local top = New("Frame", {
        Size = UDim2.new(1, 0, 0, 50),
        BackgroundColor3 = C.Panel,
        Parent = main,
    })
    New("UICorner", { CornerRadius = UDim.new(0, 10) }, top)

    New("TextLabel", {
        Size = UDim2.new(1, -140, 0, 20),
        Position = UDim2.fromOffset(14, 8),
        BackgroundTransparency = 1,
        Text = cfg.Title or "Huyy Aimbot",
        Font = Enum.Font.GothamBold,
        TextSize = 18,
        TextColor3 = C.Gold,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = top,
    })
    New("TextLabel", {
        Size = UDim2.new(1, -140, 0, 14),
        Position = UDim2.fromOffset(14, 29),
        BackgroundTransparency = 1,
        Text = cfg.Sub or "",
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = C.Sub,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = top,
    })

    local hideBtn = New("TextButton", {
        Size = UDim2.fromOffset(26, 26),
        Position = UDim2.new(1, -36, 0.5, 0),
        AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = C.Gold,
        Text = "×",
        Font = Enum.Font.GothamBold,
        TextSize = 18,
        TextColor3 = C.BG,
        AutoButtonColor = false,
        Parent = top,
    })
    New("UICorner", { CornerRadius = UDim.new(0, 6) }, hideBtn)
    hideBtn.Activated:Connect(function() main.Visible = false end)

    --// drag
    top.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Mouse1
            or input.UserInputType == Enum.UserInputType.Touch then
            local center = main.AbsolutePosition + main.AbsoluteSize * 0.5
            main.Position = UDim2.fromOffset(center.X, center.Y)
            local startPos = main.Position
            local start = input.Position
            local c2 = On(UIS.InputChanged:Connect(function(inp)
                if inp.UserInputType == Enum.UserInputType.Mouse1
                    or inp.UserInputType == Enum.UserInputType.Touch then
                    local d = inp.Position - start
                    main.Position = UDim2.fromOffset(startPos.X.Offset + d.X, startPos.Y.Offset + d.Y)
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
    end)

    --// tab bar
    local tabBar = New("Frame", {
        Size = UDim2.new(1, 0, 0, 34),
        Position = UDim2.fromOffset(0, 50),
        BackgroundColor3 = C.Dark,
        Parent = main,
    })
    New("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = tabBar,
    })
    New("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingTop = UDim.new(0, 4) }, tabBar)

    --// search
    local search = New("TextBox", {
        Size = UDim2.new(1, -24, 0, 26),
        Position = UDim2.new(0, 12, 0, 90),
        BackgroundColor3 = C.Row,
        PlaceholderText = "Search features...",
        PlaceholderColor3 = C.Sub,
        Text = "",
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextColor3 = C.Text,
        ClearTextOnFocus = false,
        Parent = main,
    })
    New("UICorner", { CornerRadius = UDim.new(0, 6) }, search)
    local sStroke = New("UIStroke", { Color = C.Gold, Transparency = 0.7 }, search)
    search.Focused:Connect(function() sStroke.Transparency = 0.1 end)
    search.FocusLost:Connect(function() sStroke.Transparency = 0.7 end)

    self.Main = main
    self.Screen = screen
    self.TabBar = tabBar
    self.SearchBox = search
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
    Sub = "Blox Fruit - Aimbot / Speed / Friends",
})

local PVP   = Hub:AddTab("PVP")
local MISC  = Hub:AddTab("MISC")
local FRND  = Hub:AddTab("FRIENDS")
local SET   = Hub:AddTab("SETTINGS")

--// ===================== PVP PAGE =====================
Hub:Section(PVP, "AIMBOT")
Hub:Toggle(PVP, "Auto Aimbot Gun", CFG.AimGun, function(v) CFG.AimGun = v end)
Hub:Toggle(PVP, "Skill Aimbot (nhắm khi bấm skill)", CFG.AimSkill, function(v) CFG.AimSkill = v end)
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

Hub:Section(PVP, "TARGET FILTER")
Hub:Toggle(PVP, "Ignore Friends", CFG.IgnoreFriends, function(v) CFG.IgnoreFriends = v end)
Hub:Toggle(PVP, "Ignore player trong vùng Safe", CFG.IgnoreSafeZone, function(v)
    CFG.IgnoreSafeZone = v
end)
Hub:Toggle(PVP, "Auto nhận diện safe/spawn/lobby", CFG.AutoSafeParts, function(v)
    CFG.AutoSafeParts = v
end)

--// ===================== MISC PAGE =====================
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
UIRefs.ab = Hub:Toggle(MISC, "Anti-Ban", CFG.AntiBan, function(v)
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

--// ===================== FRIENDS PAGE =====================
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
    table.clear(Friends)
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
    table.clear(Zones)
    zoneLabel:Set("Zones: 0")
end)
zoneLabel = Hub:Label(FRND, "Zones: 0 | Radius: 60")

--// ===================== SETTINGS PAGE =====================
Hub:Section(SET, "GENERAL")
Hub:Label(SET, "UI Key: RightShift (hiện/ẩn) | Aim gun: giữ chuột trái | Aim skill: Z X C V F G")
Hub:Button(SET, "Unload", function()
    Loaded = false
    for _, c in ipairs(Connections) do pcall(function() c:Disconnect() end) end
    restoreAll()
    waterPad:Destroy()
    Hub.Screen:Destroy()
end)
Hub:Label(SET, "Huyy Aimbot v1.0 - Blox Fruit")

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

--// ===================== MAIN LOOPS =====================
local HeldKeys = {}

On(UIS.InputBegan:Connect(function(input, gp)
    if not Loaded then return end
    if input.KeyCode == CFG.UIKey then
        Hub.Main.Visible = not Hub.Main.Visible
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

On(RunService.RenderStepped:Connect(function()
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
end))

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

print("[Huyy Aimbot] loaded | RightShift = UI")
