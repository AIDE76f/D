local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local old = LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("DeadRailsRouteProbe")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "DeadRailsRouteProbe"
gui.ResetOnSpawn = false
gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0.9, 0, 0.72, 0)
frame.Position = UDim2.new(0.05, 0, 0.14, 0)
frame.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
frame.BorderSizePixel = 0
frame.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = frame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -16, 0, 34)
title.Position = UDim2.new(0, 8, 0, 4)
title.BackgroundTransparency = 1
title.Text = "DEAD RAILS - ROUTE PROBE"
title.TextColor3 = Color3.fromRGB(110, 210, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.Parent = frame

local outputScroll = Instance.new("ScrollingFrame")
outputScroll.Size = UDim2.new(1, -16, 1, -92)
outputScroll.Position = UDim2.new(0, 8, 0, 42)
outputScroll.BackgroundColor3 = Color3.fromRGB(10, 13, 19)
outputScroll.BorderSizePixel = 0
outputScroll.ScrollBarThickness = 5
outputScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
outputScroll.Parent = frame

local output = Instance.new("TextLabel")
output.Size = UDim2.new(1, -12, 0, 30)
output.Position = UDim2.new(0, 6, 0, 6)
output.AutomaticSize = Enum.AutomaticSize.Y
output.BackgroundTransparency = 1
output.TextColor3 = Color3.fromRGB(225, 230, 238)
output.Font = Enum.Font.Code
output.TextSize = 12
output.TextXAlignment = Enum.TextXAlignment.Left
output.TextYAlignment = Enum.TextYAlignment.Top
output.TextWrapped = true
output.Text = "Scanning..."
output.Parent = outputScroll

local outputCorner = Instance.new("UICorner")
outputCorner.CornerRadius = UDim.new(0, 8)
outputCorner.Parent = outputScroll

local refresh = Instance.new("TextButton")
refresh.Size = UDim2.new(0.48, -8, 0, 36)
refresh.Position = UDim2.new(0, 8, 1, -42)
refresh.BackgroundColor3 = Color3.fromRGB(0, 130, 190)
refresh.TextColor3 = Color3.new(1, 1, 1)
refresh.Font = Enum.Font.GothamBold
refresh.TextSize = 14
refresh.Text = "REFRESH SCAN"
refresh.Parent = frame
Instance.new("UICorner", refresh).CornerRadius = UDim.new(0, 8)

local close = Instance.new("TextButton")
close.Size = UDim2.new(0.48, -8, 0, 36)
close.Position = UDim2.new(0.52, 0, 1, -42)
close.BackgroundColor3 = Color3.fromRGB(65, 70, 82)
close.TextColor3 = Color3.new(1, 1, 1)
close.Font = Enum.Font.GothamBold
close.TextSize = 14
close.Text = "CLOSE"
close.Parent = frame
Instance.new("UICorner", close).CornerRadius = UDim.new(0, 8)

local function getPosition(inst)
    if inst:IsA("Model") then
        local ok, pivot = pcall(function() return inst:GetPivot() end)
        if ok and pivot then return pivot.Position end
    elseif inst:IsA("BasePart") then
        return inst.Position
    end
    return nil
end

local function getTrainPart()
    local train = Workspace:FindFirstChild("Train")
    if not train then return nil end
    if train:IsA("BasePart") then return train end
    if train:IsA("Model") and train.PrimaryPart then return train.PrimaryPart end
    return train:FindFirstChildWhichIsA("BasePart", true)
end

local function isBankName(name)
    local n = string.lower(name):gsub("^model_", "")
    if n:find("bankcombo", 1, true) or n:find("banker", 1, true) or n:find("zombie", 1, true) then
        return false
    end
    return n == "bank" or n:match("^bank[_%w%-]*$") ~= nil or n:match("^[_%w%-]*_bank$") ~= nil
end

local function safeRequire(path)
    local current = ReplicatedStorage
    for _, name in ipairs(path) do
        current = current and current:FindFirstChild(name)
    end
    return current ~= nil
end

local function scan()
    local lines = {}
    local function add(s) lines[#lines + 1] = s end

    local trainPart = getTrainPart()
    local trainPos = trainPart and trainPart.Position or nil
    add("TRAIN: " .. (trainPart and "FOUND" or "NOT FOUND"))
    if trainPos then
        add(string.format("Train XYZ: %.1f, %.1f, %.1f", trainPos.X, trainPos.Y, trainPos.Z))
    end

    local runtime = Workspace:FindFirstChild("RuntimeItems")
    add("RuntimeItems: " .. (runtime and "FOUND" or "NOT FOUND"))
    local bondCount, comboCount = 0, 0
    local itemLines = {}
    if runtime then
        for _, item in ipairs(runtime:GetChildren()) do
            local name = string.lower(item.Name)
            if name == "bond" then
                bondCount += 1
                local p = getPosition(item)
                if p then
                    local d = trainPos and (p - trainPos).Magnitude or -1
                    itemLines[#itemLines + 1] = string.format("Bond | %.0f, %.0f, %.0f | train %.0f", p.X, p.Y, p.Z, d)
                else
                    itemLines[#itemLines + 1] = "Bond | position unavailable"
                end
            elseif name == "bankcombo" then
                comboCount += 1
                local p = getPosition(item)
                if p then
                    itemLines[#itemLines + 1] = string.format("BankCombo | %.0f, %.0f, %.0f", p.X, p.Y, p.Z)
                else
                    itemLines[#itemLines + 1] = "BankCombo | position unavailable"
                end
            end
        end
    end
    add(string.format("Runtime items: Bonds=%d | BankCombo=%d", bondCount, comboCount))
    for i = 1, math.min(#itemLines, 8) do add("  " .. itemLines[i]) end

    local banks = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") and isBankName(obj.Name) then
            local p = getPosition(obj)
            if p then
                local d = trainPos and (p - trainPos).Magnitude or -1
                banks[#banks + 1] = {name = obj:GetFullName(), pos = p, dist = d}
            end
        end
    end
    table.sort(banks, function(a, b)
        if a.dist < 0 then return false end
        if b.dist < 0 then return true end
        return a.dist < b.dist
    end)
    add("Bank models detected: " .. #banks)
    for i = 1, math.min(#banks, 10) do
        local b = banks[i]
        add(string.format("  %d) %s | %.0f studs from train", i, b.name, b.dist))
        add(string.format("     XYZ %.0f, %.0f, %.0f", b.pos.X, b.pos.Y, b.pos.Z))
    end

    local names = {"RuntimeItems", "ObjectModels", "Models", "Buildings", "Train"}
    local found = {}
    for _, name in ipairs(names) do
        found[#found + 1] = name .. "=" .. (Workspace:FindFirstChild(name) and "yes" or "no")
    end
    add("Workspace folders: " .. table.concat(found, " | "))

    add("Published Auto-Bond module paths:")
    add("  ECS world=" .. (safeRequire({"Shared", "Universe", "ECS", "world"}) and "yes" or "no"))
    add("  ECS components=" .. (safeRequire({"Shared", "Universe", "ECS", "components"}) and "yes" or "no"))
    add("  clientReplicator=" .. (safeRequire({"Client", "Universe", "Replication", "clientReplicator"}) and "yes" or "no"))
    add("  Remotes=" .. (safeRequire({"Shared", "Universe", "Remotes"}) and "yes" or "no"))
    add("  Actionable=" .. (safeRequire({"Shared", "Universe", "Network", "RemoteEvent", "Actionable"}) and "yes" or "no"))

    local guiTexts = {}
    local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if playerGui then
        for _, obj in ipairs(playerGui:GetDescendants()) do
            if obj:IsA("TextLabel") or obj:IsA("TextButton") then
                local t = tostring(obj.Text)
                if t:lower():find("km", 1, true) or t:lower():find("distance", 1, true) then
                    guiTexts[#guiTexts + 1] = obj:GetFullName() .. " = " .. t
                end
            end
        end
    end
    add("Distance UI labels: " .. #guiTexts)
    for i = 1, math.min(#guiTexts, 5) do add("  " .. guiTexts[i]) end

    add(" ")
    add("This probe only reads replicated objects. It does not teleport or collect.")
    output.Text = table.concat(lines, "\n")
    task.wait()
    outputScroll.CanvasSize = UDim2.new(0, 0, 0, output.AbsoluteSize.Y + 16)
    print("===== DEAD RAILS ROUTE PROBE =====")
    print(output.Text)
end

refresh.MouseButton1Click:Connect(scan)
close.MouseButton1Click:Connect(function() gui:Destroy() end)

task.wait(2)
scan()
