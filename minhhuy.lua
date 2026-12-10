-- minhhuy - Blox Fruit PVP Hub  (version marker: minhhuy v1.0)
-- Reworked from runnable.lua: key/HWID authentication REMOVED completely.
-- No key, no HWID, no luarmor, no banana-hub.xyz requests, no kick.

if getgenv().LoadScript then
    print("Double UI")
    return
end
getgenv().LoadScript = true

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

repeat task.wait() until game:IsLoaded
repeat task.wait() until game:FindFirstChild("CoreGui")
repeat task.wait() until not (LocalPlayer:FindFirstChild("PlayerGui") and LocalPlayer.PlayerGui:FindFirstChild("LoadingScreen"))
repeat task.wait() until game:IsLoaded
repeat task.wait() until LocalPlayer:FindFirstChild("DataLoaded")

---------------------------------------------------------------------
-- Settings (persisted, rebranded folder)
---------------------------------------------------------------------
local FOLDER = "minhhuy"
local FILE = FOLDER .. "/" .. LocalPlayer.Name .. "-BFPVP.json"
local Settings = {}

local function SaveSettings(key, value)
    if key ~= nil then
        Settings[key] = value
    end
    if not isfolder(FOLDER) then
        makefolder(FOLDER)
    end
    writefile(FILE, HttpService:JSONEncode(Settings))
end

local function ReadSetting()
    if not isfolder(FOLDER) then
        makefolder(FOLDER)
    end
    local ok, data = pcall(function()
        return HttpService:JSONDecode(readfile(FILE))
    end)
    if ok and type(data) == "table" then
        return data
    end
    SaveSettings()
    return {}
end

if getgenv().Config then
    Settings = getgenv().Config
    SaveSettings()
end
Settings = ReadSetting()
getgenv().Settings = Settings

---------------------------------------------------------------------
-- Anti idle
---------------------------------------------------------------------
spawn(function()
    local VirtualUser = game:GetService("VirtualUser")
    LocalPlayer.Idled:Connect(function()
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:Button2Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
            task.wait(1)
            VirtualUser:Button2Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
        end)
    end)
end)

---------------------------------------------------------------------
-- UI (Fluent)
---------------------------------------------------------------------
local Fluent = loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()

local Window = Fluent:CreateWindow({
    Title = "minhhuy - Blox Fruit PVP",
    SubTitle = "by minhhuy",
    TabWidth = 125,
    Size = UDim2.fromOffset(500, 350),
    Acrylic = false,
    Theme = "Dark",
    MinimizeKey = Enum.KeyCode.LeftControl,
})
getgenv().Window = Window

local Translate = function(str)
    return str
end

local Tabs = {}
Tabs.ShopMain = Window:AddTab({ Title = "Tab Shop", Icon = "" })
Tabs.PvpTab = Window:AddTab({ Title = "Tab PVP", Icon = "" })
Tabs.TabESPPlayer = Window:AddTab({ Title = "Tab ESP Player", Icon = "" })
Tabs.TabSettingOther = Window:AddTab({ Title = "Tab Setting Other", Icon = "" })

getgenv().Options = Window.Options
local Options = Window.Options

---------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------
local function Remote(a, b, c)
    local CommF_ = game:GetService("ReplicatedStorage").Remotes.CommF_
    if (not a) and c then
        return CommF_:InvokeServer(b, true)
    end
    return CommF_:InvokeServer(a, b, c)
end

local function DetectNamePlayer()
    local list = {}
    for _, plr in ipairs(Players:GetChildren()) do
        if plr.Name ~= LocalPlayer.Name and not table.find(list, plr.Name) then
            table.insert(list, plr.Name)
        end
    end
    return list
end

local function getAlly(name)
    local allies = Settings["Select Aliies Player"]
    if type(allies) ~= "table" then
        return false
    end
    return allies[name] == true or table.find(allies, name) ~= nil
end

-- game mouse module (aim hook writes Hit/Target into it)
local MouseMod = nil
spawn(function()
    local ok, mod = pcall(function()
        return require(game:GetService("ReplicatedStorage").Mouse)
    end)
    if ok then
        MouseMod = mod
    end
end)

---------------------------------------------------------------------
-- TAB SHOP
---------------------------------------------------------------------
local ShopMain = Tabs.ShopMain

local function buyButton(title, callback)
    ShopMain:AddButton({
        Title = title,
        Description = "",
        Callback = callback,
    })
end

ShopMain:AddParagraph({ Title = "Fighting Shop", Content = "-----" })

local fightingStyles = {
    "Black Leg", "Fishman Karate", "Electro", "SuperHuman", "Death Step",
    "Sharkman Karate", "Electric Claw", "Dragon Talon", "God Human", "Sanguine Art",
}
local buyNames = {
    ["Black Leg"] = "BuyBlackLeg",
    ["Fishman Karate"] = "BuyFishmanKarate",
    ["Electro"] = "BuyElectro",
    ["SuperHuman"] = "BuySuperhuman",
    ["Death Step"] = "BuyDeathStep",
    ["Sharkman Karate"] = "BuySharkmanKarate",
    ["Electric Claw"] = "BuyElectricClaw",
    ["Dragon Talon"] = "BuyDragonTalon",
    ["God Human"] = "BuyGodhuman",
    ["Sanguine Art"] = "BuySanguineArt",
}
for _, styleName in ipairs(fightingStyles) do
    local remoteName = buyNames[styleName]
    buyButton(styleName, function()
        Remote(remoteName, true)
        Remote(remoteName)
    end)
end

buyButton("Dragon Breath", function()
    Remote("BlackbeardReward", "DragonClaw", "1")
    Remote("BlackbeardReward", "DragonClaw", "2")
end)

ShopMain:AddParagraph({ Title = "Abilities Shop", Content = "-----" })

buyButton("Skyjump [ $10,000 Beli ]", function()
    Remote("BuyHaki", "Geppo")
end)
buyButton("Buso Haki [ $25,000 Beli ]", function()
    Remote("BuyHaki", "Buso")
end)
buyButton("Observation haki [ $50,000 Beli ]", function()
    Remote("KenTalk", "Buy")
end)
buyButton("Soru [ $100,000 Beli ]", function()
    Remote("BuyHaki", "Soru")
end)

ShopMain:AddParagraph({ Title = "Misc Shop", Content = "-----" })

buyButton("Buy Dual Flintlock", function()
    Remote("BuyItem", "Dual Flintlock")
end)
buyButton("Reroll Race", function()
    Remote("BlackbeardReward", "Reroll", "2")
end)
buyButton("Reset Stats", function()
    Remote("BlackbeardReward", "Refund", "1")
    Remote("BlackbeardReward", "Refund", "2")
end)
buyButton("Buy Race Cyborg", function()
    Remote("CyborgTrainer", "Buy")
end)
buyButton("Buy Race Ghoul", function()
    Remote("Ectoplasm", "BuyCheck", 4)
    Remote("Ectoplasm", "Change", 4)
end)

---------------------------------------------------------------------
-- TAB PVP
---------------------------------------------------------------------
local PvpTab = Tabs.PvpTab

PvpTab:AddDropdown({
    Title = "Select Player PVP",
    Values = DetectNamePlayer(),
    Multi = false,
    Default = Settings["Select Player PVP"],
    Callback = function(value)
        SaveSettings("Select Player PVP", value)
    end,
})

PvpTab:AddDropdown({
    Title = "Select Aliies Player",
    Values = DetectNamePlayer(),
    Multi = true,
    Default = Settings["Select Aliies Player"] or {},
    Callback = function(value)
        SaveSettings("Select Aliies Player", value)
    end,
})

PvpTab:AddButton({
    Title = "Refresh List Player",
    Callback = function()
        Options["Select Player PVP"]:SetValues(DetectNamePlayer())
        Options["Select Aliies Player"]:SetValues(DetectNamePlayer())
    end,
})

-- FOV circle
local fovCircle = Drawing.new("Circle")
fovCircle.Thickness = 1
fovCircle.NumSides = 100
fovCircle.Radius = tonumber(Settings["Radius FOV"]) or 300
fovCircle.Filled = false
fovCircle.Visible = false
fovCircle.ZIndex = 999
fovCircle.Transparency = 0
fovCircle.Color = Color3.fromRGB(237, 5, 5)

PvpTab:AddDropdown({
    Title = "Select Method Target",
    Values = { "Select Player", "Target nearest Player", "FOV" },
    Multi = false,
    Default = Settings["Select Method Target"] or "",
    Callback = function(value)
        fovCircle.Visible = (value == "FOV")
        SaveSettings("Select Method Target", value)
    end,
})
if Settings["Select Method Target"] == "FOV" then
    fovCircle.Visible = true
end

PvpTab:AddButton({
    Title = "Refresh List Player",
    Callback = function()
        Options["Select Player PVP"]:SetValues(DetectNamePlayer())
    end,
})

PvpTab:AddInput({
    Title = "Radius FOV",
    Default = tostring(Settings["Radius FOV"] or 300),
    Numeric = true,
    Finished = false,
    Callback = function(value)
        local radius = tonumber(value)
        if radius then
            fovCircle.Radius = radius
        end
        SaveSettings("Radius FOV", tonumber(value))
    end,
})

-- keep FOV circle under the mouse
spawn(function()
    local mouse = LocalPlayer:GetMouse()
    mouse.Move:Connect(function()
        if fovCircle.Visible then
            fovCircle.Position = UserInputService:GetMouseLocation()
        end
    end)
end)

---------------------------------------------------------------------
-- Target selection
---------------------------------------------------------------------
local function findFOVTarget()
    local radius = tonumber(Settings["Radius FOV"]) or 300
    local best, bestDist = nil, radius
    local mouseLoc = UserInputService:GetMouseLocation()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and not getAlly(plr.Name) then
            local char = plr.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if hrp then
                local sp, onScreen = workspace.CurrentCamera:WorldToViewportPoint(hrp.Position)
                if onScreen then
                    local dist = (Vector2.new(sp.X, sp.Y) - mouseLoc).Magnitude
                    if dist < bestDist then
                        bestDist = dist
                        best = char
                    end
                end
            end
        end
    end
    getgenv().CheckPlayerFOV = best ~= nil
    return best
end

local function closestByDistance()
    local myChar = LocalPlayer.Character
    local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myHRP then
        return nil
    end
    local myPos = myHRP.Position
    local myTeam = LocalPlayer.Team
    local best, bestDist = nil, math.huge
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and not getAlly(plr.Name) then
            local skipTeam = (myTeam == game.Teams.Marines) and (plr.Team == game.Teams.Marines)
            if not skipTeam then
                local char = plr.Character
                local hrp = char and char:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local dist = (myPos - hrp.Position).Magnitude
                    if dist < bestDist then
                        bestDist = dist
                        best = char
                    end
                end
            end
        end
    end
    return best
end

local function getTargetCharacter()
    local method = Settings["Select Method Target"]
    if method == "Select Player" then
        local name = Settings["Select Player PVP"]
        if type(name) == "string" and name ~= "" then
            return workspace.Characters:FindFirstChild(name)
        end
        return nil
    elseif method == "FOV" then
        return findFOVTarget()
    end
    return closestByDistance()
end

local function updateAimPos()
    local char = getTargetCharacter()
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then
        return
    end
    local aimCFrame = CFrame.new(hrp.CFrame.p, hrp.Position + hrp.Velocity / 0.5)
    getgenv().AimPos = aimCFrame
    if MouseMod then
        pcall(function()
            MouseMod.Hit = hrp.CFrame
            MouseMod.Target = char
        end)
    end
end

---------------------------------------------------------------------
-- Aim hook (rewrite remote args to AimPos)
---------------------------------------------------------------------
spawn(function()
    local ok = pcall(function()
        local MT = getrawmetatable(game)
        local OldNameCall = MT.__namecall
        setreadonly(MT, false)
        MT.__namecall = newcclosure(function(self, ...)
            local Method = getnamecallmethod()
            local Args = {...}
            local env = getgenv()
            if Method == "FireServer" and self.Name == "RemoteEvent" and env.AimPos
                and tostring(env.AimPos.X) ~= "nan"
                and ((env.Settings["Select Method Target"] == "FOV" and env.CheckPlayerFOV)
                    or env.Settings["Select Method Target"] ~= "FOV")
                and env.dontAimbot then
                if #Args == 1 and typeof(Args[1]) == "Vector3" then
                    Args[1] = env.AimPos.Position
                end
                if #Args == 1 and typeof(Args[1]) == "CFrame" then
                    Args[1] = env.AimPos
                end
            end
            return OldNameCall(self, unpack(Args))
        end)
        setreadonly(MT, true)
    end)
    if not ok then
        warn("[minhhuy] aim hook failed")
    end
end)

-- CombatUtil.GetTargetPosition override (Auto Aimbot Gun)
spawn(function()
    local ok, CombatUtil = pcall(function()
        return require(game:GetService("ReplicatedStorage").Modules.CombatUtil)
    end)
    if not ok or type(CombatUtil) ~= "table" then
        warn("[minhhuy] CombatUtil hook failed")
        return
    end
    local original = CombatUtil.GetTargetPosition
    CombatUtil.GetTargetPosition = function(...)
        if not Settings["Auto Aimbot Gun"] then
            return original(...)
        end
        local char = getTargetCharacter()
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp then
            return hrp.Position
        end
        return original(...)
    end
end)

-- BodyMover.Create hook (No Stun)
spawn(function()
    local ok, BodyMover = pcall(function()
        return require(game:GetService("ReplicatedStorage").Util.BodyMover)
    end)
    if not ok or type(BodyMover) ~= "table" then
        warn("[minhhuy] No Stun hook failed")
        return
    end
    local holder = debug.getupvalues(BodyMover.new)[4]
    if type(holder) ~= "table" or type(holder.Create) ~= "function" then
        warn("[minhhuy] No Stun hook failed")
        return
    end
    local originalCreate = holder.Create
    holder.Create = function(...)
        local args = {...}
        if Settings["No Stun"] and type(args[3]) == "table" then
            args[3].Duration = 0
        end
        return originalCreate(table.unpack(args))
    end
end)

---------------------------------------------------------------------
-- PVP toggles
---------------------------------------------------------------------
PvpTab:AddToggle({
    Title = "Auto Aimbot",
    Default = Settings["Auto Aimbot"] or false,
    Callback = function(value)
        getgenv().dontAimbot = value
        SaveSettings("Auto Aimbot", value)
    end,
})
getgenv().dontAimbot = Settings["Auto Aimbot"] or false

PvpTab:AddToggle({
    Title = "Auto Aimbot Gun",
    Default = Settings["Auto Aimbot Gun"] or false,
    Callback = function(value)
        SaveSettings("Auto Aimbot Gun", value)
    end,
})

PvpTab:AddToggle({
    Title = "Aimbot Soru",
    Default = Settings["Aimbot Soru"] or false,
    Callback = function(value)
        SaveSettings("Aimbot Soru", value)
    end,
})

PvpTab:AddToggle({
    Title = "No Stun",
    Default = Settings["No Stun"] or false,
    Callback = function(value)
        SaveSettings("No Stun", value)
    end,
})

---------------------------------------------------------------------
-- getgc based no-cd workers (Dash / Soru / Geppo)
---------------------------------------------------------------------
local function scanFunctions(onFunction)
    local ok, objects = pcall(getgc)
    if not ok then
        return
    end
    for _, obj in ipairs(objects) do
        if typeof(obj) == "function" then
            pcall(onFunction, obj)
        end
    end
end

local function runWorker(enabled, targetScriptName, toggleKey, patch)
    if not enabled then
        return
    end
    spawn(function()
        local patched = {}
        scanFunctions(function(fn)
            local envOk, env = pcall(getfenv, fn)
            if not envOk or not env or tostring(env.script) ~= targetScriptName then
                return
            end
            patch(fn, patched)
        end)
        while task.wait() and Settings[toggleKey] do
            for _, rec in ipairs(patched) do
                if rec.update then
                    pcall(rec.update)
                end
            end
        end
        for _, rec in ipairs(patched) do
            pcall(rec.restore)
        end
    end)
end

-- Dash no Cd: zero the dodge cooldown constant (0.3 < x <= 0.4)
local function patchDash(fn, patched)
    local ok, constants = pcall(debug.getconstants, fn)
    if not ok or type(constants) ~= "table" then
        return
    end
    for idx, const in ipairs(constants) do
        if type(const) == "number" and const > 0.3 and const <= 0.4 then
            pcall(debug.setconstant, fn, idx, 0)
            table.insert(patched, {
                restore = function()
                    debug.setconstant(fn, idx, const)
                end,
            })
            return
        end
    end
end

PvpTab:AddToggle({
    Title = "Dash no Cd",
    Default = Settings["Dash no Cd"] or false,
    Callback = function(value)
        SaveSettings("Dash no Cd", value)
        if value then
            runWorker(true, "Dodge", "Dash no Cd", patchDash)
        end
    end,
})

-- Inf Soru: keep LastUse upvalue table reset
local function patchSoru(fn, patched)
    local upvalues = debug.getupvalues(fn)
    for upIndex, upValue in pairs(upvalues) do
        if type(upValue) == "table" and type(upValue.LastUse) == "number" then
            local newTable = function()
                return { LastAfter = 0, LastUse = tick() - 15 }
            end
            pcall(debug.setupvalue, fn, upIndex, newTable())
            table.insert(patched, {
                update = function()
                    debug.setupvalue(fn, upIndex, newTable())
                end,
                restore = function()
                    debug.setupvalue(fn, upIndex, newTable())
                end,
            })
            return
        end
    end
end

PvpTab:AddToggle({
    Title = "Inf Soru",
    Default = Settings["Inf Soru"] or false,
    Callback = function(value)
        SaveSettings("Inf Soru", value)
        if value then
            local char = LocalPlayer.Character
            local soru = char and char:FindFirstChild("Soru")
            if soru then
                runWorker(true, tostring(soru), "Inf Soru", patchSoru)
            end
        end
    end,
})

-- Inf Geppo: zero the geppo constant (value == 1)
local function patchGeppo(fn, patched)
    local ok, constants = pcall(debug.getconstants, fn)
    if not ok or type(constants) ~= "table" then
        return
    end
    for idx, const in ipairs(constants) do
        if type(const) == "number" and const == 1 then
            pcall(debug.setconstant, fn, idx, 0)
            table.insert(patched, {
                restore = function()
                    debug.setconstant(fn, idx, const)
                end,
            })
            return
        end
    end
end

PvpTab:AddToggle({
    Title = "Inf Geppo",
    Default = Settings["Inf Geppo"] or false,
    Callback = function(value)
        SaveSettings("Inf Geppo", value)
        if value then
            runWorker(true, "Skyjump", "Inf Geppo", patchGeppo)
        end
    end,
})

---------------------------------------------------------------------
-- Walk On Water
---------------------------------------------------------------------
local waterPart = nil

PvpTab:AddToggle({
    Title = "Walk On Water",
    Default = Settings["Walk On Water"] ~= false,
    Callback = function(value)
        if value then
            if not (waterPart and waterPart.Parent) then
                waterPart = workspace:FindFirstChild("WaterWalk")
                if not waterPart then
                    waterPart = Instance.new("Part")
                    waterPart.Name = "WaterWalk"
                    waterPart.Size = Vector3.new(math.huge, 1, math.huge)
                    waterPart.Transparency = 1
                    waterPart.Anchored = true
                    waterPart.Parent = workspace
                end
            end
            waterPart.CanCollide = true
            spawn(function()
                while task.wait() and Settings["Walk On Water"] do
                    pcall(function()
                        local hrp = LocalPlayer.Character.HumanoidRootPart
                        waterPart.Position = Vector3.new(hrp.Position.X, -5, hrp.Position.Z)
                    end)
                end
                pcall(function()
                    waterPart.CanCollide = false
                end)
            end)
        elseif waterPart then
            pcall(function()
                waterPart.CanCollide = false
            end)
        end
        SaveSettings("Walk On Water", value)
    end,
})

PvpTab:AddButton({
    Title = "infinite Range observation [ Haki Ken ]",
    Description = "",
    Callback = function()
        pcall(function()
            LocalPlayer.VisionRadius.Value = math.huge
        end)
    end,
})

---------------------------------------------------------------------
-- WalkSpeed / JumpPower
---------------------------------------------------------------------
PvpTab:AddToggle({
    Title = "Change WalkSpeed",
    Default = Settings["Change WalkSpeed"] or false,
    Callback = function(value)
        SaveSettings("Change WalkSpeed", value)
    end,
})

PvpTab:AddInput({
    Title = "Input WalkSpeed",
    Default = tostring(Settings["Input WalkSpeed"] or 100),
    Numeric = true,
    Finished = false,
    Callback = function(value)
        SaveSettings("Input WalkSpeed", value)
    end,
})

PvpTab:AddToggle({
    Title = "Change JumpPower",
    Default = Settings["Change JumpPower"] or false,
    Callback = function(value)
        SaveSettings("Change JumpPower", value)
    end,
})

PvpTab:AddInput({
    Title = "Input JumpPower",
    Default = tostring(Settings["Input JumpPower"] or 100),
    Numeric = true,
    Finished = false,
    Callback = function(value)
        SaveSettings("Input JumpPower", value)
    end,
})

---------------------------------------------------------------------
-- TAB ESP PLAYER
---------------------------------------------------------------------
local ESPTab = Tabs.TabESPPlayer

ESPTab:AddToggle({
    Title = "Check Player Turn on Ken",
    Default = Settings["Check Player Turn on Ken"] or false,
    Callback = function(value)
        SaveSettings("Check Player Turn on Ken", value)
    end,
})

local espDrawings = {}

local function removeESP(name)
    local rec = espDrawings[name]
    if rec then
        pcall(function()
            rec.text:Remove()
        end)
        espDrawings[name] = nil
    end
end

local function updateESPFor(plr)
    local char = plr.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local humanoid = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not humanoid then
        removeESP(plr.Name)
        return
    end
    local rec = espDrawings[plr.Name]
    if not rec then
        rec = { text = Drawing.new("Text") }
        rec.text.Visible = false
        rec.text.Transparency = 0
        rec.text.Color = Color3.fromRGB(255, 255, 255)
        rec.text.Size = 20
        rec.text.Outline = true
        rec.text.OutlineColor = Color3.fromRGB(0, 0, 0)
        rec.text.Center = true
        rec.text.Font = 1
        espDrawings[plr.Name] = rec
    end

    local distance = math.round(LocalPlayer:DistanceFromCharacter(hrp.Position))
    local kenText = ""
    if Settings["Check Player Turn on Ken"] then
        local ok, active = pcall(function()
            return plr:GetAttribute("KenActive")
        end)
        kenText = (ok and active) and "\nKen : ON" or "\nKen : OFF"
    end
    rec.text.Text = string.format(
        "%s (%d) (%d / %d)%s",
        plr.Name, distance,
        math.floor(humanoid.Health), math.floor(humanoid.MaxHealth),
        kenText
    )

    local sp, onScreen = workspace.CurrentCamera:WorldToViewportPoint(hrp.Position)
    if onScreen then
        rec.text.Position = Vector2.new(sp.X, sp.Y - 20)
        rec.text.Visible = true
    else
        rec.text.Visible = false
    end
end

ESPTab:AddToggle({
    Title = "ESP Player",
    Default = Settings["ESP Player"] or false,
    Callback = function(value)
        SaveSettings("ESP Player", value)
        if value then
            spawn(function()
                while task.wait(1) and Settings["ESP Player"] do
                    pcall(function()
                        local seen = {}
                        for _, plr in ipairs(Players:GetPlayers()) do
                            if plr ~= LocalPlayer then
                                seen[plr.Name] = true
                                updateESPFor(plr)
                            end
                        end
                        for name in pairs(espDrawings) do
                            if not seen[name] then
                                removeESP(name)
                            end
                        end
                    end)
                end
                for name in pairs(espDrawings) do
                    removeESP(name)
                end
            end)
        end
    end,
})

---------------------------------------------------------------------
-- TAB SETTING OTHER
---------------------------------------------------------------------
local SettingTab = Tabs.TabSettingOther

SettingTab:AddButton({
    Title = "Fix UI Button Game",
    Description = "but you will die for Fix Button",
    Callback = function()
        spawn(function()
            pcall(function()
                local LastInput = require(game:GetService("ReplicatedStorage").Modules.LastInput)
                LastInput.IsMobile = function()
                    return true
                end
            end)
            task.wait(0.5)
            pcall(function()
                LocalPlayer.Character.Humanoid.Health = 0
            end)
        end)
    end,
})

---------------------------------------------------------------------
-- Render loop: aim + walkspeed/jump
---------------------------------------------------------------------
RunService.RenderStepped:Connect(function()
    local ok = pcall(function()
        if Settings["Auto Aimbot"] then
            updateAimPos()
        end
        local character = LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not humanoid then
            return
        end
        if Settings["Change WalkSpeed"] then
            local speed = tonumber(Settings["Input WalkSpeed"]) or Settings["Input WalkSpeed"]
            if speed then
                humanoid.WalkSpeed = speed
            end
        end
        if Settings["Change JumpPower"] then
            local power = tonumber(Settings["Input JumpPower"]) or Settings["Input JumpPower"]
            if power then
                humanoid.JumpPower = power
            end
        end
    end)
end)

---------------------------------------------------------------------
-- Floating hide / restore button
---------------------------------------------------------------------
spawn(function()
    getgenv().UIToggled = true

    local gui = Instance.new("ScreenGui")
    gui.Name = "minhhuy Btn"
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = game:GetService("CoreGui")

    local frame = Instance.new("Frame")
    frame.AnchorPoint = Vector2.new(0, 1)
    frame.Size = UDim2.fromOffset(50, 50)
    frame.Position = UDim2.new(0, 15, 1, -5)
    frame.Name = "MinhhuyHide"
    frame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    frame.BackgroundTransparency = getgenv().UIToggled and 0.25 or 0
    frame.Parent = gui
    Instance.new("UICorner", frame).CornerRadius = UDim.new(1, 0)

    local button = Instance.new("TextButton")
    button.Size = UDim2.fromScale(1, 1)
    button.BackgroundTransparency = 1
    button.Text = "H"
    button.TextColor3 = Color3.fromRGB(0, 0, 0)
    button.TextSize = 22
    button.Font = Enum.Font.GothamBold
    button.Parent = frame

    button.MouseButton1Click:Connect(function()
        getgenv().UIToggled = not getgenv().UIToggled
        local visible = getgenv().UIToggled
        local goal = visible and UDim2.fromOffset(40, 40) or UDim2.fromOffset(30, 30)
        game:GetService("TweenService"):Create(button, TweenInfo.new(0.25), { Size = goal }):Play()
        game:GetService("TweenService"):Create(frame, TweenInfo.new(0.25), {
            BackgroundTransparency = visible and 0.25 or 0,
        }):Play()
        pcall(function()
            local VIM = game:GetService("VirtualInputManager")
            VIM:SendKeyEvent(true, Enum.KeyCode.LeftControl, false, game)
            task.wait()
            VIM:SendKeyEvent(false, Enum.KeyCode.LeftControl, false, game)
        end)
    end)
end)

print("[minhhuy] loaded - no key required")
