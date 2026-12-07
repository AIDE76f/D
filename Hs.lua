
-- Dead Rails Ultimate Loot Assistant
-- Delta Executor | Android

if getgenv().DeadRailsRunning then
    getgenv().DeadRailsRunning = false
    task.wait(0.5)
end

getgenv().DeadRailsRunning = true

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

local Settings = {
    ESP = true,
    Bonds = true,
    Money = true,
    Weapons = true,
    Ammo = true,
    Medical = true,
    Fuel = true,
    AutoCollect = false,
    MaxDistance = 2500
}

local Stats = {
    Found = 0,
    Collected = 0,
    Bonds = 0
}

local Objects = {}
local CollectedObjects = {}

local Colors = {
    Bonds = Color3.fromRGB(255, 210, 40),
    Money = Color3.fromRGB(50, 220, 100),
    Weapons = Color3.fromRGB(255, 80, 80),
    Ammo = Color3.fromRGB(255, 150, 50),
    Medical = Color3.fromRGB(70, 190, 255),
    Fuel = Color3.fromRGB(180, 120, 255)
}

local Keywords = {
    Bonds = {"bond", "bonds"},
    Money = {"money", "cash", "bag", "dollar"},
    Weapons = {"gun", "rifle", "shotgun", "revolver", "weapon"},
    Ammo = {"ammo", "bullet", "shell"},
    Medical = {"bandage", "medkit", "health", "medicine"},
    Fuel = {"coal", "fuel", "oil", "gas", "wood"}
}

local function getCategory(name)
    name = string.lower(name)

    for category, words in pairs(Keywords) do
        for _, word in ipairs(words) do
            if string.find(name, word, 1, true) then
                return category
            end
        end
    end

    return nil
end

local function getPart(object)
    if object:IsA("BasePart") then
        return object
    end

    if object:IsA("Model") then
        return object.PrimaryPart
            or object:FindFirstChildWhichIsA("BasePart", true)
    end

    return nil
end

local function getRoot()
    local character = Player.Character
    return character and character:FindFirstChild("HumanoidRootPart")
end

local function getPosition(object)
    local part = getPart(object)
    return part and part.Position
end

local Screen = Instance.new("ScreenGui")
Screen.Name = "DeadRailsAssistant"
Screen.ResetOnSpawn = false
Screen.DisplayOrder = 999
Screen.Parent = PlayerGui

local Main = Instance.new("Frame")
Main.Size = UDim2.fromOffset(290, 390)
Main.Position = UDim2.new(0.5, -145, 0.5, -195)
Main.BackgroundColor3 = Color3.fromRGB(20, 23, 31)
Main.BorderSizePixel = 0
Main.Active = true
Main.Draggable = true
Main.Parent = Screen

local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(0, 12)
Corner.Parent = Main

local function createLabel(parent, text, size, position, color)
    local label = Instance.new("TextLabel")
    label.Size = size
    label.Position = position
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = color or Color3.new(1, 1, 1)
    label.Font = Enum.Font.GothamBold
    label.TextSize = 13
    label.Parent = parent
    return label
end

createLabel(
    Main,
    "DEAD RAILS  |  LOOT ASSISTANT",
    UDim2.new(1, -40, 0, 40),
    UDim2.fromOffset(10, 0),
    Color3.fromRGB(255, 200, 60)
)

local Close = Instance.new("TextButton")
Close.Size = UDim2.fromOffset(30, 30)
Close.Position = UDim2.new(1, -35, 0, 5)
Close.Text = "X"
Close.TextColor3 = Color3.new(1, 1, 1)
Close.BackgroundColor3 = Color3.fromRGB(170, 45, 45)
Close.Parent = Main

Instance.new("UICorner", Close)

local StatsLabel = createLabel(
    Main,
    "Bonds: 0  |  Found: 0  |  Collected: 0",
    UDim2.new(1, -20, 0, 35),
    UDim2.fromOffset(10, 42),
    Color3.fromRGB(100, 220, 150)
)

local Scroll = Instance.new("ScrollingFrame")
Scroll.Size = UDim2.new(1, -20, 1, -120)
Scroll.Position = UDim2.fromOffset(10, 82)
Scroll.BackgroundColor3 = Color3.fromRGB(29, 33, 43)
Scroll.BorderSizePixel = 0
Scroll.ScrollBarThickness = 4
Scroll.CanvasSize = UDim2.fromOffset(0, 410)
Scroll.Parent = Main

Instance.new("UICorner", Scroll)

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 7)
Layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
Layout.Parent = Scroll

local function createButton(text, callback)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1, -12, 0, 36)
    button.BackgroundColor3 = Color3.fromRGB(47, 54, 68)
    button.TextColor3 = Color3.new(1, 1, 1)
    button.Font = Enum.Font.GothamSemibold
    button.TextSize = 12
    button.Text = text
    button.Parent = Scroll

    Instance.new("UICorner", button)

    button.MouseButton1Click:Connect(callback)
    return button
end

local function updateStats()
    StatsLabel.Text = string.format(
        "Bonds: %d  |  Found: %d  |  Collected: %d",
        Stats.Bonds,
        Stats.Found,
        Stats.Collected
    )
end

local function createESP(object, category)
    if Objects[object] then return end

    local part = getPart(object)
    if not part then return end

    local highlight = Instance.new("Highlight")
    highlight.Adornee = object
    highlight.FillColor = Colors[category]
    highlight.OutlineColor = Colors[category]
    highlight.FillTransparency = 0.65
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Parent = Workspace

    local billboard = Instance.new("BillboardGui")
    billboard.Adornee = part
    billboard.Size = UDim2.fromOffset(150, 40)
    billboard.StudsOffset = Vector3.new(0, 2.5, 0)
    billboard.AlwaysOnTop = true
    billboard.Parent = PlayerGui

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.TextColor3 = Colors[category]
    label.TextStrokeTransparency = 0.2
    label.Font = Enum.Font.GothamBold
    label.TextSize = 12
    label.Parent = billboard

    Objects[object] = {
        Highlight = highlight,
        Billboard = billboard,
        Label = label,
        Category = category
    }

    Stats.Found += 1
    updateStats()
end

local function removeESP(object)
    local data = Objects[object]
    if not data then return end

    data.Highlight:Destroy()
    data.Billboard:Destroy()
    Objects[object] = nil
end

local function scan()
    for _, object in ipairs(Workspace:GetDescendants()) do
        if not getgenv().DeadRailsRunning then break end

        if object:IsA("Model") or object:IsA("BasePart") then
            if not Objects[object] then
                local category = getCategory(object.Name)

                if category and Settings[category] then
                    createESP(object, category)
                end
            end
        end
    end
end

local function updateESP()
    local root = getRoot()
    if not root then return end

    for object, data in pairs(Objects) do
        if not object.Parent then
            removeESP(object)
        else
            local position = getPosition(object)

            if position then
                local distance = (root.Position - position).Magnitude

                data.Label.Text = string.format(
                    "%s  |  %d m",
                    object.Name,
                    distance
                )

                data.Billboard.Enabled =
                    Settings.ESP
                    and Settings[data.Category]
                    and distance <= Settings.MaxDistance

                data.Highlight.Enabled = data.Billboard.Enabled
            end
        end
    end
end

local function getNearestBond()
    local root = getRoot()
    if not root then return nil end

    local nearest = nil
    local nearestDistance = math.huge

    for object, data in pairs(Objects) do
        if data.Category == "Bonds"
            and object.Parent
            and not CollectedObjects[object] then

            local position = getPosition(object)

            if position then
                local distance = (root.Position - position).Magnitude

                if distance < nearestDistance then
                    nearest = object
                    nearestDistance = distance
                end
            end
        end
    end

    return nearest
end

local function collectBond(object)
    if not object or not object.Parent then return false end

    local root = getRoot()
    local part = getPart(object)

    if not root or not part then return false end

    local originalPosition = root.CFrame

    -- Move to the target
    root.CFrame = part.CFrame + Vector3.new(0, 3, 0)
    task.wait(0.25)

    local prompt = object:FindFirstChildWhichIsA(
        "ProximityPrompt",
        true
    )

    if prompt and typeof(fireproximityprompt) == "function" then
        fireproximityprompt(prompt)
    end

    if typeof(firetouchinterest) == "function" then
        pcall(function()
            firetouchinterest(root, part, 0)
            task.wait(0.15)
            firetouchinterest(root, part, 1)
        end)
    end

    task.wait(0.5)

    if not object.Parent then
        CollectedObjects[object] = true
        Stats.Collected += 1
        Stats.Bonds += 1
        updateStats()
        return true
    end

    -- Restore position if pickup failed
    if root.Parent then
        root.CFrame = originalPosition
    end

    return false
end

createButton("Toggle Loot ESP", function()
    Settings.ESP = not Settings.ESP
end)

for _, category in ipairs({
    "Bonds",
    "Money",
    "Weapons",
    "Ammo",
    "Medical",
    "Fuel"
}) do
    createButton("Toggle " .. category, function()
        Settings[category] = not Settings[category]

        for object, data in pairs(Objects) do
            if data.Category == category then
                data.Billboard.Enabled =
                    Settings.ESP and Settings[category]
            end
        end
    end)
end

createButton("Toggle AUTO BOND COLLECT", function()
    Settings.AutoCollect = not Settings.AutoCollect
end)

createButton("Clear Loot Markers", function()
    for object in pairs(Objects) do
        removeESP(object)
    end
end)

createButton("STOP ALL", function()
    Settings.AutoCollect = false
    Settings.ESP = false

    for object in pairs(Objects) do
        removeESP(object)
    end
end)

local Mini = Instance.new("TextButton")
Mini.Size = UDim2.fromOffset(55, 45)
Mini.Position = UDim2.new(0, 15, 0.5, 0)
Mini.Text = "DR"
Mini.TextColor3 = Color3.new(1, 1, 1)
Mini.BackgroundColor3 = Color3.fromRGB(35, 105, 75)
Mini.Font = Enum.Font.GothamBold
Mini.TextSize = 16
Mini.Visible = false
Mini.Parent = Screen
Instance.new("UICorner", Mini)

Close.MouseButton1Click:Connect(function()
    Main.Visible = false
    Mini.Visible = true
end)

Mini.MouseButton1Click:Connect(function()
    Main.Visible = true
    Mini.Visible = false
end)

-- Main scanning loop
task.spawn(function()
    while getgenv().DeadRailsRunning do
        pcall(scan)
        task.wait(2)
    end
end)

-- ESP distance loop
task.spawn(function()
    while getgenv().DeadRailsRunning do
        pcall(updateESP)
        task.wait(0.3)
    end
end)

-- Automatic bond collection
task.spawn(function()
    while getgenv().DeadRailsRunning do
        if Settings.AutoCollect then
            local target = getNearestBond()

            if target then
                pcall(function()
                    collectBond(target)
                end)
            end
        end

        task.wait(0.8)
    end
end)

-- Cleanup
Screen.Destroying:Connect(function()
    getgenv().DeadRailsRunning = false
end)

print("Dead Rails Assistant Loaded")
