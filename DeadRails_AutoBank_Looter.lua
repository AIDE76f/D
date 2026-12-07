repeat task.wait() until game:IsLoaded()

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

local Config = {
    BankScanInterval = 5,
    ItemWaitTime = 0.35,
    ItemConfirmTime = 1.1,
    BankPadding = Vector3.new(22, 35, 22),
    TeleportHeight = 3,
    MaxBankSize = 260
}

local State = {
    Running = false,
    Closed = false,
    BondsCollected = 0,
    BanksChecked = 0,
    CurrentTarget = "None",
    Status = "Ready",
    Visited = {},
    FailedItems = {},
    ScanCount = 0
}

local function getCharacter()
    local character = LocalPlayer.Character
    if not character then
        character = LocalPlayer.CharacterAdded:Wait()
    end
    local root = character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart", 5)
    return character, root
end

local function getPosition(instance)
    if not instance or not instance.Parent then
        return nil
    end

    if instance:IsA("Model") then
        local ok, pivot = pcall(function()
            return instance:GetPivot()
        end)
        if ok then
            return pivot.Position
        end
    elseif instance:IsA("BasePart") then
        return instance.Position
    end

    local part = instance:FindFirstChildWhichIsA("BasePart", true)
    return part and part.Position or nil
end

local function getBankBounds(model)
    local ok, boxCFrame, boxSize = pcall(function()
        return model:GetBoundingBox()
    end)
    if not ok or not boxCFrame or not boxSize then
        return nil
    end
    if math.max(boxSize.X, boxSize.Y, boxSize.Z) > Config.MaxBankSize then
        return nil
    end
    if boxSize.X < 12 or boxSize.Z < 12 then
        return nil
    end
    return boxCFrame, boxSize
end

local function normalizedName(name)
    local value = string.lower(name or "")
    value = value:gsub("^model_", "")
    return value
end

local function isBankName(name)
    local value = normalizedName(name)
    if value:find("banker", 1, true) then return false end
    if value:find("bankcombo", 1, true) then return false end
    if value:find("banknote", 1, true) then return false end
    if value:find("vault", 1, true) then return false end
    if value:find("lobby", 1, true) then return false end
    return value == "bank" or value:match("^bank[%w_%-]*$") ~= nil or value:match("[%w_%-]+_bank$") ~= nil
end

local function hasLobbyAncestor(instance)
    local parent = instance.Parent
    while parent and parent ~= Workspace do
        local name = string.lower(parent.Name)
        if name:find("lobby", 1, true) or name:find("shop", 1, true) then
            return true
        end
        parent = parent.Parent
    end
    return false
end

local function scanBanks()
    local results = {}
    local added = {}

    for _, object in ipairs(Workspace:GetDescendants()) do
        if object:IsA("Model") and isBankName(object.Name) and not hasLobbyAncestor(object) then
            local bank = object
            local parent = object.Parent

            while parent and parent ~= Workspace do
                if parent:IsA("Model") and isBankName(parent.Name) and not hasLobbyAncestor(parent) then
                    bank = parent
                end
                parent = parent.Parent
            end

            if not added[bank] then
                local boxCFrame, boxSize = getBankBounds(bank)
                if boxCFrame and boxSize then
                    added[bank] = true
                    table.insert(results, {
                        Instance = bank,
                        Name = bank.Name,
                        CFrame = boxCFrame,
                        Size = boxSize
                    })
                end
            end
        end
    end

    if #results == 0 then
        local runtimeItems = Workspace:FindFirstChild("RuntimeItems")
        if runtimeItems then
            for _, item in ipairs(runtimeItems:GetChildren()) do
                if item.Name == "BankCombo" then
                    local position = getPosition(item)
                    if position then
                        table.insert(results, {
                            Instance = item,
                            Name = "Bank Area (BankCombo marker)",
                            CFrame = CFrame.new(position),
                            Size = Vector3.new(80, 45, 80)
                        })
                    end
                end
            end
        end
    end

    return results
end

local function countUnvisited(banks)
    local count = 0
    for _, bank in ipairs(banks) do
        if not State.Visited[bank.Instance] then
            count += 1
        end
    end
    return count
end

local function findNearestBank()
    local _, root = getCharacter()
    if not root then
        return nil, 0
    end

    local banks = scanBanks()
    local nearest = nil
    local nearestDistance = math.huge

    for _, bank in ipairs(banks) do
        if bank.Instance.Parent and not State.Visited[bank.Instance] then
            local distance = (bank.CFrame.Position - root.Position).Magnitude
            if distance < nearestDistance then
                nearestDistance = distance
                nearest = bank
            end
        end
    end

    return nearest, countUnvisited(banks)
end

local function teleportTo(position)
    local _, root = getCharacter()
    if not root then
        return false
    end

    local success = pcall(function()
        root.CFrame = CFrame.new(position + Vector3.new(0, Config.TeleportHeight, 0))
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end)

    return success
end

local function isInsideBank(position, bank)
    local localPosition = bank.CFrame:PointToObjectSpace(position)
    local padding = Config.BankPadding

    return math.abs(localPosition.X) <= bank.Size.X / 2 + padding.X
        and math.abs(localPosition.Y) <= bank.Size.Y / 2 + padding.Y
        and math.abs(localPosition.Z) <= bank.Size.Z / 2 + padding.Z
end

local function getBondItems()
    local runtimeItems = Workspace:FindFirstChild("RuntimeItems")
    if not runtimeItems then
        return {}
    end

    local items = {}
    for _, item in ipairs(runtimeItems:GetChildren()) do
        if item.Name == "Bond" then
            local position = getPosition(item)
            if position then
                table.insert(items, item)
            end
        end
    end
    return items
end

local function activatePrompts(item)
    local activated = false
    if typeof(fireproximityprompt) ~= "function" then
        return false
    end

    for _, descendant in ipairs(item:GetDescendants()) do
        if descendant:IsA("ProximityPrompt") then
            pcall(function()
                fireproximityprompt(descendant, 0)
            end)
            activated = true
        end
    end

    return activated
end

local function touchItem(item)
    if not item or not item.Parent then
        return false
    end

    local position = getPosition(item)
    if not position then
        return false
    end

    local _, root = getCharacter()
    if not root then
        return false
    end

    teleportTo(position)
    task.wait(0.12)

    activatePrompts(item)

    if typeof(firetouchinterest) == "function" then
        local part = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart", true)
        if part then
            pcall(function()
                firetouchinterest(root, part, 0)
                task.wait(0.12)
                firetouchinterest(root, part, 1)
            end)
        end
    end

    task.wait(Config.ItemConfirmTime)
    return not item:IsDescendantOf(Workspace)
end

local function collectBankBonds(bank)
    local collectedHere = 0
    local attempted = 0

    task.wait(0.65)
    local items = getBondItems()

    table.sort(items, function(a, b)
        local pa = getPosition(a)
        local pb = getPosition(b)
        if not pa then return false end
        if not pb then return true end
        return (pa - bank.CFrame.Position).Magnitude < (pb - bank.CFrame.Position).Magnitude
    end)

    for _, item in ipairs(items) do
        if not State.Running then
            break
        end

        local position = getPosition(item)
        if position and item.Parent and isInsideBank(position, bank) and not State.FailedItems[item] then
            attempted += 1
            State.Status = "Collecting Bond " .. attempted
            local collected = touchItem(item)

            if collected then
                State.BondsCollected += 1
                collectedHere += 1
            else
                State.FailedItems[item] = true
            end
        end
    end

    return collectedHere, attempted
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "DeadRailsAutoBankLooter"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999999
ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local Main = Instance.new("Frame")
Main.Name = "Main"
Main.Size = UDim2.new(0, 290, 0, 270)
Main.Position = UDim2.new(0.5, -145, 0.35, 0)
Main.BackgroundColor3 = Color3.fromRGB(17, 19, 25)
Main.BorderSizePixel = 0
Main.Active = true
Main.Draggable = true
Main.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 12)
MainCorner.Parent = Main

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(65, 72, 88)
MainStroke.Thickness = 1
MainStroke.Parent = Main

local function createLabel(name, text, position, size, textSize, color)
    local label = Instance.new("TextLabel")
    label.Name = name
    label.Position = position
    label.Size = size
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.GothamMedium
    label.Text = text
    label.TextSize = textSize
    label.TextColor3 = color or Color3.fromRGB(230, 233, 240)
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextYAlignment = Enum.TextYAlignment.Center
    label.Parent = Main
    return label
end

local function createButton(name, text, position, size, color)
    local button = Instance.new("TextButton")
    button.Name = name
    button.Position = position
    button.Size = size
    button.BackgroundColor3 = color
    button.BorderSizePixel = 0
    button.AutoButtonColor = true
    button.Font = Enum.Font.GothamBold
    button.Text = text
    button.TextSize = 13
    button.TextColor3 = Color3.fromRGB(255, 255, 255)
    button.Parent = Main

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = button
    return button
end

createLabel("Title", "DEAD RAILS  /  AUTO BANK", UDim2.new(0, 14, 0, 10), UDim2.new(1, -28, 0, 26), 14, Color3.fromRGB(255, 255, 255))
createLabel("Subtitle", "Nearest bank  •  Bond collector", UDim2.new(0, 14, 0, 35), UDim2.new(1, -28, 0, 18), 10, Color3.fromRGB(145, 153, 169))

local BondsLabel = createLabel("Bonds", "Bonds Collected: 0", UDim2.new(0, 15, 0, 67), UDim2.new(1, -30, 0, 22), 12)
local BanksLabel = createLabel("Banks", "Banks Checked: 0", UDim2.new(0, 15, 0, 91), UDim2.new(1, -30, 0, 22), 12)
local TargetLabel = createLabel("Target", "Current Target: None", UDim2.new(0, 15, 0, 115), UDim2.new(1, -30, 0, 22), 11)
local StatusLabel = createLabel("Status", "Status: Ready", UDim2.new(0, 15, 0, 140), UDim2.new(1, -30, 0, 34), 10, Color3.fromRGB(170, 185, 205))
StatusLabel.TextWrapped = true

local StartButton = createButton("Start", "START AUTO BANK", UDim2.new(0, 14, 0, 181), UDim2.new(0.5, -20, 0, 38), Color3.fromRGB(39, 132, 91))
local StopButton = createButton("Stop", "STOP", UDim2.new(0.5, 6, 0, 181), UDim2.new(0.5, -20, 0, 38), Color3.fromRGB(157, 61, 67))
local ScanButton = createButton("Scan", "SCAN BANKS", UDim2.new(0, 14, 0, 224), UDim2.new(1, -28, 0, 34), Color3.fromRGB(52, 65, 88))
ScanButton.Visible = true

local CloseButton = Instance.new("TextButton")
CloseButton.Name = "Close"
CloseButton.Size = UDim2.new(0, 26, 0, 26)
CloseButton.Position = UDim2.new(1, -36, 0, 8)
CloseButton.BackgroundColor3 = Color3.fromRGB(55, 59, 70)
CloseButton.BorderSizePixel = 0
CloseButton.Text = "X"
CloseButton.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseButton.TextSize = 12
CloseButton.Font = Enum.Font.GothamBold
CloseButton.Parent = Main
local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 7)
CloseCorner.Parent = CloseButton

local function refreshUI()
    if not ScreenGui.Parent then
        return
    end
    BondsLabel.Text = "Bonds Collected: " .. tostring(State.BondsCollected)
    BanksLabel.Text = "Banks Checked: " .. tostring(State.BanksChecked)
    TargetLabel.Text = "Current Target: " .. tostring(State.CurrentTarget)
    StatusLabel.Text = "Status: " .. tostring(State.Status)
end

local function runAutoBank()
    if State.Running then
        return
    end

    State.Running = true
    State.Status = "Scanning for the nearest bank"
    refreshUI()

    task.spawn(function()
        while State.Running and not State.Closed do
            local bank = findNearestBank()

            if bank then
                State.CurrentTarget = bank.Name
                State.Status = "Teleporting to nearest bank"
                refreshUI()

                local floorPosition = bank.CFrame:PointToWorldSpace(Vector3.new(0, -bank.Size.Y / 2 + 4, 0))
                local moved = teleportTo(floorPosition)

                if moved then
                    task.wait(1)
                    State.Status = "Searching this bank for Bonds"
                    refreshUI()

                    local collected, attempted = collectBankBonds(bank)
                    State.Visited[bank.Instance] = true
                    State.BanksChecked += 1

                    if attempted == 0 then
                        State.Status = "No loaded Bonds found in this bank"
                    elseif collected == 0 then
                        State.Status = "Bonds found, but pickup was not confirmed"
                    else
                        State.Status = "Collected " .. tostring(collected) .. " Bond(s)"
                    end
                else
                    State.Visited[bank.Instance] = true
                    State.Status = "Could not teleport to this bank"
                end

                State.CurrentTarget = "Waiting for next bank"
                refreshUI()
                task.wait(1.5)
            else
                State.CurrentTarget = "None"
                State.Status = "No loaded banks found; scanning again"
                refreshUI()
                task.wait(Config.BankScanInterval)
            end
        end

        State.Running = false
        if not State.Closed then
            State.CurrentTarget = "None"
            State.Status = "Stopped"
            refreshUI()
        end
    end)
end

StartButton.MouseButton1Click:Connect(function()
    runAutoBank()
end)

StopButton.MouseButton1Click:Connect(function()
    State.Running = false
    State.Status = "Stopping..."
    refreshUI()
end)

ScanButton.MouseButton1Click:Connect(function()
    local banks = scanBanks()
    State.ScanCount = #banks
    State.Status = "Detected " .. tostring(#banks) .. " loaded bank model(s)"
    refreshUI()
end)

CloseButton.MouseButton1Click:Connect(function()
    State.Running = false
    State.Closed = true
    ScreenGui:Destroy()
end)

refreshUI()
