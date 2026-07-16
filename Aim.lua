local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local localPlayer = Players.LocalPlayer
local camera = workspace.CurrentCamera

local aimlockActive, aimlockToggleState = false, false
local lockedTarget = nil
local bindingName = "UniversalAimlock"
local TECLA_ATIVACAO = Enum.KeyCode.T
local CAMERA_OFFSET_BACK, CAMERA_OFFSET_UP = 9, 3.5

-- ** 1. ESP UNIVERSAL **
local espActive = false
local espConnection = nil

local function applyESP(character)
    if not character or character == localPlayer.Character then return end
    task.delay(0.1, function()
        if espActive and not character:FindFirstChild("UniversalESP") then
            local highlight = Instance.new("Highlight")
            highlight.Name = "UniversalESP"
            highlight.FillColor = Color3.fromRGB(255, 50, 50)
            highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
            highlight.FillTransparency = 0.5
            highlight.OutlineTransparency = 0
            highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            highlight.Parent = character
        end
    end)
end

local function toggleUniversalESP(state)
    espActive = state
    if not espActive then
        if espConnection then espConnection:Disconnect() espConnection = nil end
        for _, player in ipairs(Players:GetPlayers()) do
            if player.Character then
                local esp = player.Character:FindFirstChild("UniversalESP")
                if esp then esp:Destroy() end
            end
        end
        return
    end

    for _, player in ipairs(Players:GetPlayers()) do
        if player.Character then applyESP(player.Character) end
        player.CharacterAdded:Connect(applyESP)
    end

    espConnection = Players.PlayerAdded:Connect(function(player)
        player.CharacterAdded:Connect(applyESP)
    end)
end

-- ** 2. AIMLOCK UNIVERSAL (LÓGICA) **
local function getClosestPlayerToCenter()
    local closestCharacter, shortestDistance = nil, math.huge
    local screenCenter = Vector2.new(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer and player.Character then
            local root = player.Character:FindFirstChild("HumanoidRootPart")
            local hum = player.Character:FindFirstChildOfClass("Humanoid")
            
            if root and hum and hum.Health > 0 then
                local screenPos, onScreen = camera:WorldToViewportPoint(root.Position)
                if onScreen then
                    local distance = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
                    if distance < shortestDistance then
                        shortestDistance = distance
                        closestCharacter = root
                    end
                end
            end
        end
    end
    return closestCharacter
end

local function aimlockUpdate()
    if not aimlockActive then return end
    local myRoot = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
    
    if not lockedTarget or not lockedTarget.Parent or not lockedTarget.Parent:FindFirstChildOfClass("Humanoid") or lockedTarget.Parent:FindFirstChildOfClass("Humanoid").Health <= 0 then
        lockedTarget = getClosestPlayerToCenter()
    end
    
    if myRoot and lockedTarget then
        local targetFocus = lockedTarget.Position + Vector3.new(0, 1.5, 0)
        local lookVector = (targetFocus - myRoot.Position).Unit
        
        camera.CameraType = Enum.CameraType.Scriptable
        camera.CFrame = CFrame.lookAt(myRoot.Position - (lookVector * CAMERA_OFFSET_BACK) + Vector3.new(0, CAMERA_OFFSET_UP, 0), targetFocus)
        myRoot.CFrame = CFrame.new(myRoot.Position, myRoot.Position + Vector3.new(lookVector.X, 0, lookVector.Z))
    else
        camera.CameraType = Enum.CameraType.Custom
    end
end

-- ** 3. CRIAR BOTÃO FLUTUANTE DE AIM DO FELSSJ (REUTILIZADO) **
local function criarBotaoFlutuante()
    if CoreGui:FindFirstChild("AimlockButtonGui") then return end
    local btnGui = Instance.new("ScreenGui", CoreGui) btnGui.Name, btnGui.IgnoreGuiInset, btnGui.ResetOnSpawn, btnGui.ZIndexBehavior, btnGui.DisplayOrder = "AimlockButtonGui", true, false, Enum.ZIndexBehavior.Global, 999999
    local btn = Instance.new("TextButton", btnGui) btn.Name, btn.Size, btn.Position, btn.Text, btn.TextScaled, btn.Font, btn.BackgroundColor3, btn.TextColor3, btn.ZIndex, btn.AutoButtonColor = "AimlockBtn", UDim2.fromOffset(55, 55), UDim2.new(1, -85, 0.7, 0), "AIM(T)", true, Enum.Font.GothamBold, Color3.fromRGB(40, 40, 40), Color3.new(1, 1, 1), 999999, false
    Instance.new("UICorner", btn).CornerRadius = UDim.new(1, 0)
    local stroke = Instance.new("UIStroke", btn) stroke.Color, stroke.Thickness, stroke.Transparency = Color3.fromRGB(255, 255, 255), 1.5, 0.3
    
    local dragging, dragInput, dragStart, startPos
    btn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, dragStart, startPos = true, input.Position, btn.Position
            input.Changed:Connect(function() if input.UserInputState == Enum.UserInputState.End then dragging = false end end)
        end
    end)
    btn.InputChanged:Connect(function(input) if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then dragInput = input end end)
    UIS.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            btn.Position = UDim2.fromOffset(math.clamp(startPos.X.Offset + delta.X, 0, camera.ViewportSize.X - 55), math.clamp(startPos.Y.Offset + delta.Y, 0, camera.ViewportSize.Y - 55))
        end
    end)
    
    local function setAimlockState(active)
        aimlockActive = active
        if aimlockActive then
            btn.BackgroundColor3, btn.Text = Color3.fromRGB(255, 50, 50), "ON"
            RunService:BindToRenderStep(bindingName, Enum.RenderPriority.Camera.Value + 1, aimlockUpdate)
        else
            btn.BackgroundColor3, btn.Text = Color3.fromRGB(40, 40, 40), "AIM(T)"
            RunService:UnbindFromRenderStep(bindingName) camera.CameraType, lockedTarget = Enum.CameraType.Custom, nil
        end
    end

    btn.MouseButton1Click:Connect(function()
        setAimlockState(not aimlockActive)
    end)

    -- Tecla T no PC também ativa o mesmo botão
    UIS.InputBegan:Connect(function(input, gameProcessed)
        if not gameProcessed and aimlockToggleState and input.KeyCode == TECLA_ATIVACAO then
            setAimlockState(not aimlockActive)
        end
    end)
end

local function destruirBotaoFlutuante()
    RunService:UnbindFromRenderStep(bindingName) camera.CameraType, aimlockActive, lockedTarget = Enum.CameraType.Custom, false, nil
    local gui = CoreGui:FindFirstChild("AimlockButtonGui") if gui then gui:Destroy() end
end

-- ** 4. INTERFACE NATIVA COMPLETA COM BOTÃO DE MINIMIZAR ARRASTÁVEL **
local function criarMenuNativo()
    local antigo = CoreGui:FindFirstChild("UniversalMenuGui")
    if antigo then antigo:Destroy() end

    local menuGui = Instance.new("ScreenGui", CoreGui)
    menuGui.Name = "UniversalMenuGui"
    menuGui.ResetOnSpawn = false

    -- Container do Menu
    local frame = Instance.new("Frame", menuGui)
    frame.Size = UDim2.fromOffset(220, 150)
    frame.Position = UDim2.new(0.5, -110, 0.4, -75)
    frame.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
    frame.BorderSizePixel = 0
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
    
    local stroke = Instance.new("UIStroke", frame)
    stroke.Color = Color3.fromRGB(80, 80, 80)
    stroke.Thickness = 1.5

    -- Título do Menu
    local title = Instance.new("TextLabel", frame)
    title.Size = UDim2.new(1, 0, 0, 30)
    title.BackgroundTransparency = 1
    title.Text = "UNIVERSAL MENU"
    title.TextColor3 = Color3.new(1, 1, 1)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 14

    -- Botão ESP
    local btnESP = Instance.new("TextButton", frame)
    btnESP.Size = UDim2.new(0.9, 0, 0, 35)
    btnESP.Position = UDim2.new(0.05, 0, 0.25, 0)
    btnESP.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    btnESP.Text = "ESP: OFF"
    btnESP.TextColor3 = Color3.fromRGB(200, 200, 200)
    btnESP.Font = Enum.Font.GothamMedium
    btnESP.TextSize = 12
    Instance.new("UICorner", btnESP).CornerRadius = UDim.new(0, 5)

    local espLigado = false
    btnESP.MouseButton1Click:Connect(function()
        espLigado = not espLigado
        toggleUniversalESP(espLigado)
        btnESP.Text = espLigado and "ESP: ON" or "ESP: OFF"
        btnESP.BackgroundColor3 = espLigado and Color3.fromRGB(50, 150, 50) or Color3.fromRGB(45, 45, 45)
    end)

    -- Botão Aimlock (No menu ele apenas gerencia se o botão flutuante redondo do Felssj aparece na tela)
    local btnAimToggle = Instance.new("TextButton", frame)
    btnAimToggle.Size = UDim2.new(0.9, 0, 0, 35)
    btnAimToggle.Position = UDim2.new(0.05, 0, 0.55, 0)
    btnAimToggle.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    btnAimToggle.Text = "AIMLOCK: OFF"
    btnAimToggle.TextColor3 = Color3.fromRGB(200, 200, 200)
    btnAimToggle.Font = Enum.Font.GothamMedium
    btnAimToggle.TextSize = 12
    Instance.new("UICorner", btnAimToggle).CornerRadius = UDim.new(0, 5)

    btnAimToggle.MouseButton1Click:Connect(function()
        aimlockToggleState = not aimlockToggleState
        if aimlockToggleState then
            criarBotaoFlutuante()
            btnAimToggle.Text = "AIMLOCK: ON"
            btnAimToggle.BackgroundColor3 = Color3.fromRGB(50, 150, 50)
        else
            destruirBotaoFlutuante()
            btnAimToggle.Text = "AIMLOCK: OFF"
            btnAimToggle.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
        end
    end)

    -- Botão de Minimizar (≡) Arrastável
    local btnMin = Instance.new("TextButton", menuGui)
    btnMin.Size = UDim2.fromOffset(38, 38)
    btnMin.Position = UDim2.new(1, -58, 0.5, -19)
    btnMin.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    btnMin.Text = "≡"
    btnMin.TextColor3 = Color3.new(1, 1, 1)
    btnMin.Font = Enum.Font.GothamBold
    btnMin.TextSize = 18
    Instance.new("UICorner", btnMin).CornerRadius = UDim.new(1, 0)
    
    local minStroke = Instance.new("UIStroke", btnMin)
    minStroke.Color = Color3.fromRGB(150, 150, 150)
    minStroke.Thickness = 1.2

    -- Sistema de Arrastar do Botão de Minimizar (Otimizado para Mobile/PC)
    local dragging, dragInput, dragStart, startPos
    btnMin.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, dragStart, startPos = true, input.Position, btnMin.Position
            input.Changed:Connect(function() if input.UserInputState == Enum.UserInputState.End then dragging = false end end)
        end
    end)
    btnMin.InputChanged:Connect(function(input) if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then dragInput = input end end)
    UIS.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            btnMin.Position = UDim2.fromOffset(math.clamp(startPos.X.Offset + delta.X, 0, camera.ViewportSize.X - 38), math.clamp(startPos.Y.Offset + delta.Y, 0, camera.ViewportSize.Y - 38))
        end
    end)

    -- Função de Ocultar/Exibir Menu Principal
    local visivel = true
    btnMin.MouseButton1Click:Connect(function()
        visivel = not visivel
        frame.Visible = visivel
        btnMin.Text = visivel and "≡" or "▶"
    end)
end

criarMenuNativo()

