if getgenv and getgenv().DRL_Assistant and getgenv().DRL_Assistant.Stop then
    pcall(getgenv().DRL_Assistant.Stop)
    task.wait(0.25)
end

local ENV = (getgenv and getgenv()) or _G
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local State = {
    Running = true,
    ESP = true,
    AutoBonds = false,
    MaxDistance = 1500,
    CollectDistance = 30,
    Show = {
        Bonds = true,
        Valuables = true,
        Money = true,
        Medical = true,
        Ammo = true,
        Weapons = true,
        Other = false
    },
    Stats = {
        LootSeen = 0,
        BondsSeen = 0,
        BondsCollected = 0
    },
    Tracked = {},
    Seen = setmetatable({}, {__mode = "k"}),
    Pending = {},
    Attempts = {}
}

ENV.DRL_Assistant = State

local Colors = {
    Bonds = Color3.fromRGB(255, 70, 100),
    Valuables = Color3.fromRGB(255, 220, 70),
    Money = Color3.fromRGB(70, 220, 130),
    Medical = Color3.fromRGB(80, 190, 255),
    Ammo = Color3.fromRGB(255, 155, 65),
    Weapons = Color3.fromRGB(185, 130, 255),
    Other = Color3.fromRGB(210, 210, 220)
}

local GunNames = {
    mauser = true,
    crossbow = true,
    elephant_rifle = true,
    shotgun = true,
    bolt_action_rifle = true,
    blunderbuss = true,
    firework_gun = true,
    revolver = true,
    flintlock = true,
    springfield = true,
    sawed_off_shotgun = true,
    revolver_rifle = true,
    rifle = true,
    navy_revolver = true
}

local LootNames = {
    bond = {Category = "Bonds", Label = "Bond"},
    bankcombo = {Category = "Valuables", Label = "Bank Combo"},
    goldbar = {Category = "Valuables", Label = "Gold Bar"},
    money_bag = {Category = "Money", Label = "Money Bag"},
    snake_oil = {Category = "Medical", Label = "Snake Oil"},
    bandage = {Category = "Medical", Label = "Bandage"},
}

local function findChildPath(root, path)
    local current = root
    for _, name in ipairs(path) do
        if not current then
            return nil
        end
        current = current:FindFirstChild(name)
    end
    return current
end

local ActionRemote = findChildPath(ReplicatedStorage, {
    "Shared", "Universe", "Network", "RemoteEvent", "Actionable"
})

local LegacyCollectRemote = findChildPath(ReplicatedStorage, {
    "Packages", "ActivateObjectClient"
})

local function getFolder(name)
    return Workspace:FindFirstChild(name)
end

local function getCharacterRoot()
    local character = LocalPlayer.Character
    return character and character:FindFirstChild("HumanoidRootPart")
end

local function isInsideLootFolder(object)
    local objectModels = getFolder("ObjectModels")
    local runtimeItems = getFolder("RuntimeItems")
    local ok, result = pcall(function()
        return (objectModels and object:IsDescendantOf(objectModels))
            or (runtimeItems and object:IsDescendantOf(runtimeItems))
    end)
    return ok and result == true
end

local function getObjectPosition(object)
    if not object or not object.Parent then
        return nil
    end

    if object:IsA("BasePart") then
        return object.Position
    end

    if object:IsA("Model") then
        local ok, pivot = pcall(function()
            return object:GetPivot()
        end)
        if ok and pivot then
            return pivot.Position
        end
        local part = object.PrimaryPart or object:FindFirstChildWhichIsA("BasePart", true)
        return part and part.Position or nil
    end

    return nil
end

local function getAdornee(object)
    if object:IsA("BasePart") then
        return object
    end
    if object:IsA("Model") then
        return object.PrimaryPart or object:FindFirstChildWhichIsA("BasePart", true)
    end
    return nil
end

local function classify(object)
    local name = string.lower(object.Name)
    local direct = LootNames[name]
    if direct then
        return direct.Category, direct.Label, name == "bond"
    end

    if string.sub(name, 1, 5) == "ammo_" then
        return "Ammo", "Ammo", false
    end

    if GunNames[name] then
        return "Weapons", name:gsub("_", " "), false
    end

    if name == "bondcalculated" then
        return "Bonds", "Bond (processed)", false
    end

    if State.Show.Other and object:GetAttribute("serverEntity") ~= nil then
        return "Other", object.Name, false
    end

    return nil, nil, false
end

local GuiParent
if type(gethui) == "function" then
    local ok, result = pcall(gethui)
    if ok then
        GuiParent = result
    end
end
GuiParent = GuiParent or PlayerGui

local Screen = Instance.new("ScreenGui")
Screen.Name = "DRL_UltimateLootAssistant"
Screen.ResetOnSpawn = false
Screen.DisplayOrder = 10000
Screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local parentOK = pcall(function()
    Screen.Parent = GuiParent
end)
if not parentOK then
    Screen.Parent = PlayerGui
end

local Main = Instance.new("Frame")
Main.Name = "Main"
Main.Size = UDim2.fromOffset(300, 440)
Main.Position = UDim2.new(0.5, -150, 0.5, -220)
Main.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
Main.BorderSizePixel = 0
Main.Active = true
Main.Parent = Screen

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 12)
MainCorner.Parent = Main

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 42)
Header.BackgroundColor3 = Color3.fromRGB(29, 36, 48)
Header.BorderSizePixel = 0
Header.Parent = Main

local HeaderCorner = Instance.new("UICorner")
HeaderCorner.CornerRadius = UDim.new(0, 12)
HeaderCorner.Parent = Header

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -75, 1, 0)
Title.Position = UDim2.fromOffset(12, 0)
Title.BackgroundTransparency = 1
Title.Text = "DEAD RAILS  /  LOOT ASSISTANT"
Title.TextColor3 = Color3.fromRGB(255, 205, 85)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 12
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Header

local Minimize = Instance.new("TextButton")
Minimize.Size = UDim2.fromOffset(30, 28)
Minimize.Position = UDim2.new(1, -36, 0, 7)
Minimize.BackgroundColor3 = Color3.fromRGB(67, 78, 96)
Minimize.Text = "—"
Minimize.TextColor3 = Color3.new(1, 1, 1)
Minimize.Font = Enum.Font.GothamBold
Minimize.TextSize = 16
Minimize.Parent = Header
Instance.new("UICorner", Minimize).CornerRadius = UDim.new(0, 7)

local StatsLabel = Instance.new("TextLabel")
StatsLabel.Size = UDim2.new(1, -20, 0, 48)
StatsLabel.Position = UDim2.fromOffset(10, 48)
StatsLabel.BackgroundColor3 = Color3.fromRGB(28, 34, 45)
StatsLabel.TextColor3 = Color3.fromRGB(220, 228, 239)
StatsLabel.Font = Enum.Font.GothamSemibold
StatsLabel.TextSize = 11
StatsLabel.TextWrapped = true
StatsLabel.Parent = Main
Instance.new("UICorner", StatsLabel).CornerRadius = UDim.new(0, 8)

local StatusLabel = Instance.new("TextLabel")
StatusLabel.Size = UDim2.new(1, -20, 0, 26)
StatusLabel.Position = UDim2.fromOffset(10, 101)
StatusLabel.BackgroundTransparency = 1
StatusLabel.Text = "Status: scanning loot folders..."
StatusLabel.TextColor3 = Color3.fromRGB(145, 190, 220)
StatusLabel.Font = Enum.Font.Gotham
StatusLabel.TextSize = 10
StatusLabel.TextXAlignment = Enum.TextXAlignment.Left
StatusLabel.Parent = Main

local Scroll = Instance.new("ScrollingFrame")
Scroll.Size = UDim2.new(1, -20, 1, -145)
Scroll.Position = UDim2.fromOffset(10, 128)
Scroll.BackgroundColor3 = Color3.fromRGB(25, 30, 40)
Scroll.BorderSizePixel = 0
Scroll.ScrollBarThickness = 4
Scroll.CanvasSize = UDim2.fromOffset(0, 0)
Scroll.Parent = Main
Instance.new("UICorner", Scroll).CornerRadius = UDim.new(0, 8)

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 6)
Layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = Scroll

Layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    Scroll.CanvasSize = UDim2.fromOffset(0, Layout.AbsoluteContentSize.Y + 8)
end)

local function setStatus(message, color)
    StatusLabel.Text = "Status: " .. message
    StatusLabel.TextColor3 = color or Color3.fromRGB(145, 190, 220)
end

local function refreshStats()
    StatsLabel.Text = string.format(
        "Loot seen: %d     Bonds seen: %d\nBonds removed: %d     Range: %d",
        State.Stats.LootSeen,
        State.Stats.BondsSeen,
        State.Stats.BondsCollected,
        State.MaxDistance
    )
end

local scanAll

local function makeButton(text, order, callback)
    local button = Instance.new("TextButton")
    button.Name = "Control_" .. tostring(order)
    button.LayoutOrder = order
    button.Size = UDim2.new(1, -12, 0, 34)
    button.BackgroundColor3 = Color3.fromRGB(43, 52, 67)
    button.TextColor3 = Color3.fromRGB(235, 240, 248)
    button.Font = Enum.Font.GothamSemibold
    button.TextSize = 11
    button.Text = text
    button.AutoButtonColor = true
    button.Parent = Scroll
    Instance.new("UICorner", button).CornerRadius = UDim.new(0, 7)
    button.MouseButton1Click:Connect(callback)
    return button
end

local function toggleButton(label, getter, setter, order)
    local button
    local function update()
        local enabled = getter()
        button.Text = label .. (enabled and "   [ON]" or "   [OFF]")
        button.BackgroundColor3 = enabled
            and Color3.fromRGB(35, 105, 77)
            or Color3.fromRGB(43, 52, 67)
    end
    button = makeButton(label, order, function()
        setter(not getter())
        update()
    end)
    update()
    return update
end

local ToggleRefreshers = {}
ToggleRefreshers[#ToggleRefreshers + 1] = toggleButton("Loot ESP", function()
    return State.ESP
end, function(value)
    State.ESP = value
end, 1)

local CategoryOrder = {
    {"Bonds", "Bonds"},
    {"Valuables", "Valuables"},
    {"Money", "Money Bags"},
    {"Medical", "Medical"},
    {"Ammo", "Ammo"},
    {"Weapons", "Weapons"},
    {"Other", "Unknown server entities"}
}

for index, entry in ipairs(CategoryOrder) do
    local key = entry[1]
    local label = entry[2]
    ToggleRefreshers[#ToggleRefreshers + 1] = toggleButton(label, function()
        return State.Show[key]
    end, function(value)
        State.Show[key] = value
        if key == "Other" then
            for object in pairs(State.Tracked) do
                if object.Parent then
                    local category = classify(object)
                    if category == "Other" then
                        State.Tracked[object].Category = "Other"
                    end
                end
            end
        end
    end, index + 1)
end

ToggleRefreshers[#ToggleRefreshers + 1] = toggleButton("Auto collect Bonds", function()
    return State.AutoBonds
end, function(value)
    State.AutoBonds = value
    if value then
        setStatus("auto-bond enabled; collecting within " .. State.CollectDistance .. " studs")
    else
        setStatus("auto-bond paused")
    end
end, 9)

makeButton("SCAN NOW", 10, function()
    if scanAll then
        scanAll()
    end
    setStatus("manual scan complete")
end)

makeButton("ESP RANGE +500", 11, function()
    State.MaxDistance = math.min(State.MaxDistance + 500, 5000)
    refreshStats()
end)

makeButton("ESP RANGE -500", 12, function()
    State.MaxDistance = math.max(State.MaxDistance - 500, 250)
    refreshStats()
end)

local function removeTracked(object)
    local data = State.Tracked[object]
    if not data then
        return
    end
    if data.Highlight then
        pcall(function() data.Highlight:Destroy() end)
    end
    if data.Billboard then
        pcall(function() data.Billboard:Destroy() end)
    end
    State.Tracked[object] = nil
end

local function addTracked(object)
    if State.Tracked[object] or not object or not object.Parent then
        return
    end
    if not (object:IsA("Model") or object:IsA("BasePart")) then
        return
    end

    local category, label, isBond = classify(object)
    if not category then
        return
    end

    local adornee = getAdornee(object)
    if not adornee then
        return
    end

    local highlight = Instance.new("Highlight")
    highlight.Name = "DRL_LootHighlight"
    highlight.Adornee = object
    highlight.FillColor = Colors[category] or Colors.Other
    highlight.OutlineColor = Colors[category] or Colors.Other
    highlight.FillTransparency = 0.72
    highlight.OutlineTransparency = 0.05
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Parent = object

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "DRL_LootTag"
    billboard.Adornee = adornee
    billboard.Size = UDim2.fromOffset(170, 34)
    billboard.StudsOffset = Vector3.new(0, 2.5, 0)
    billboard.AlwaysOnTop = true
    billboard.Enabled = false
    billboard.Parent = Screen

    local text = Instance.new("TextLabel")
    text.Size = UDim2.fromScale(1, 1)
    text.BackgroundTransparency = 1
    text.TextColor3 = Colors[category] or Colors.Other
    text.TextStrokeColor3 = Color3.new(0, 0, 0)
    text.TextStrokeTransparency = 0.15
    text.Font = Enum.Font.GothamBold
    text.TextSize = 12
    text.Text = label
    text.Parent = billboard

    State.Tracked[object] = {
        Category = category,
        Label = label,
        IsBond = isBond,
        Highlight = highlight,
        Billboard = billboard,
        Text = text
    }

    if not State.Seen[object] then
        State.Seen[object] = true
        State.Stats.LootSeen = State.Stats.LootSeen + 1
        if isBond then
            State.Stats.BondsSeen = State.Stats.BondsSeen + 1
        end
    end
    refreshStats()
end

local function scanFolder(folder)
    if not folder then
        return
    end
    for _, object in ipairs(folder:GetChildren()) do
        addTracked(object)
    end
end

scanAll = function()
    scanFolder(getFolder("ObjectModels"))
    scanFolder(getFolder("RuntimeItems"))
end

local function tryCollectBond(object, data)
    local now = os.clock()
    local attempt = State.Attempts[object]
    if attempt and now - attempt.LastTry < 0.6 then
        return
    end

    if attempt and attempt.Count >= 3 and now - attempt.LastTry < 4 then
        return
    end

    local id = object:GetAttribute("serverEntity")
    local objectModels = getFolder("ObjectModels")
    local runtimeItems = getFolder("RuntimeItems")
    local inObjectModels = objectModels and object:IsDescendantOf(objectModels)
    local inRuntimeItems = runtimeItems and object:IsDescendantOf(runtimeItems)
    local success = false

    if inObjectModels and id ~= nil and ActionRemote and ActionRemote:IsA("RemoteEvent") then
        success = pcall(function()
            ActionRemote:FireServer(id)
        end)
    end

    if not success and inRuntimeItems and LegacyCollectRemote
        and LegacyCollectRemote:IsA("RemoteEvent") then
        success = pcall(function()
            LegacyCollectRemote:FireServer(object)
        end)
    end

    if not success and id ~= nil and ActionRemote and ActionRemote:IsA("RemoteEvent") then
        success = pcall(function()
            ActionRemote:FireServer(id)
        end)
    end

    if success then
        local count = attempt and attempt.Count or 0
        State.Attempts[object] = {
            Count = count + 1,
            LastTry = now
        }
        State.Pending[object] = true
    else
        setStatus("bond remote unavailable or item has no serverEntity", Color3.fromRGB(255, 175, 90))
    end
end

local function autoCollectStep()
    if not State.AutoBonds then
        return
    end

    local root = getCharacterRoot()
    if not root then
        return
    end

    for object, data in pairs(State.Tracked) do
        if data.IsBond and object.Parent and isInsideLootFolder(object) then
            local position = getObjectPosition(object)
            if position then
                local distance = (position - root.Position).Magnitude
                if distance <= State.CollectDistance then
                    tryCollectBond(object, data)
                end
            end
        end
    end
end

local function updateTracked()
    local root = getCharacterRoot()
    for object, data in pairs(State.Tracked) do
        if not object.Parent or not isInsideLootFolder(object) then
            if State.Pending[object] then
                State.Stats.BondsCollected = State.Stats.BondsCollected + 1
                refreshStats()
                setStatus("bond removed from loot folder", Color3.fromRGB(95, 220, 145))
            end
            State.Pending[object] = nil
            State.Attempts[object] = nil
            removeTracked(object)
        else
            local position = getObjectPosition(object)
            if position and root then
                local distance = (position - root.Position).Magnitude
                local visible = State.ESP
                    and State.Show[data.Category] == true
                    and distance <= State.MaxDistance
                data.Billboard.Enabled = visible
                data.Highlight.Enabled = visible
                data.Text.Text = string.format("%s  |  %dm", data.Label, math.floor(distance))
            else
                data.Billboard.Enabled = false
                data.Highlight.Enabled = false
            end
        end
    end
end

local function bindFolder(folder)
    if not folder then
        return
    end
    folder.ChildAdded:Connect(function(child)
        task.wait(0.08)
        if State.Running then
            addTracked(child)
        end
    end)
    folder.ChildRemoved:Connect(function(child)
        if State.Pending[child] then
            State.Stats.BondsCollected = State.Stats.BondsCollected + 1
            refreshStats()
            setStatus("bond removed from loot folder", Color3.fromRGB(95, 220, 145))
        end
        State.Pending[child] = nil
        State.Attempts[child] = nil
        removeTracked(child)
    end)
end

bindFolder(getFolder("ObjectModels"))
bindFolder(getFolder("RuntimeItems"))
scanAll()
refreshStats()

local Mini = Instance.new("TextButton")
Mini.Name = "DRL_OpenButton"
Mini.Size = UDim2.fromOffset(54, 42)
Mini.Position = UDim2.new(0, 15, 0.5, -21)
Mini.BackgroundColor3 = Color3.fromRGB(40, 105, 78)
Mini.Text = "DRL"
Mini.TextColor3 = Color3.new(1, 1, 1)
Mini.Font = Enum.Font.GothamBold
Mini.TextSize = 14
Mini.Visible = false
Mini.Parent = Screen
Instance.new("UICorner", Mini).CornerRadius = UDim.new(0, 10)

Minimize.MouseButton1Click:Connect(function()
    Main.Visible = false
    Mini.Visible = true
end)

Mini.MouseButton1Click:Connect(function()
    Main.Visible = true
    Mini.Visible = false
end)

local dragging = false
local dragInput = nil
local dragStart = nil
local startPosition = nil

Header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPosition = Main.Position
        dragInput = input
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end)

Header.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if dragging and dragStart and startPosition
        and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(
            startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y
        )
    end
end)

makeButton("STOP / CLOSE ASSISTANT", 13, function()
    State.Running = false
    State.AutoBonds = false
    for object in pairs(State.Tracked) do
        removeTracked(object)
    end
    pcall(function() Screen:Destroy() end)
    if ENV.DRL_Assistant == State then
        ENV.DRL_Assistant = nil
    end
end)

State.Stop = function()
    State.Running = false
    State.AutoBonds = false
    for object in pairs(State.Tracked) do
        removeTracked(object)
    end
    pcall(function() Screen:Destroy() end)
end

State.Scan = scanAll

 task.spawn(function()
    while State.Running do
        pcall(scanAll)
        task.wait(2)
    end
end)

task.spawn(function()
    while State.Running do
        pcall(updateTracked)
        task.wait(0.25)
    end
end)

task.spawn(function()
    while State.Running do
        pcall(autoCollectStep)
        task.wait(0.25)
    end
end)

print("Dead Rails Ultimate Loot Assistant loaded")
