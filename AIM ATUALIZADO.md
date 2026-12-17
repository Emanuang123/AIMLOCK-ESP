local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local localPlayer = Players.LocalPlayer

local function getCamera()
	return workspace.CurrentCamera
end

local aimlockActive, aimlockToggleState = false, false
local aimlockBound = false
local lockedTarget = nil
local bindingName = "UniversalAimlock"
local TECLA_ATIVACAO = Enum.KeyCode.T
local CAMERA_OFFSET_BACK, CAMERA_OFFSET_UP = 9, 3.5

-- ** 1. ESP UNIVERSAL **
local espActive = false
local espPlayerAddedConn = nil
local espCharAddedConns = {}

local function clearESPConnections()
	if espPlayerAddedConn then
		espPlayerAddedConn:Disconnect()
		espPlayerAddedConn = nil
	end
	for _, conn in ipairs(espCharAddedConns) do
		conn:Disconnect()
	end
	table.clear(espCharAddedConns)
end

local function applyESP(character)
	if not character or character == localPlayer.Character then return end
	task.delay(0.1, function()
		if not espActive then return end
		if not character or not character.Parent or character == localPlayer.Character then return end
		if not character:FindFirstChild("UniversalESP") then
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

local function hookPlayerESP(player)
	if player == localPlayer then return end
	if player.Character then
		applyESP(player.Character)
	end
	local conn = player.CharacterAdded:Connect(function(char)
		applyESP(char)
	end)
	table.insert(espCharAddedConns, conn)
end

local function toggleUniversalESP(state)
	espActive = state
	clearESPConnections()

	if not espActive then
		for _, player in ipairs(Players:GetPlayers()) do
			if player.Character then
				local esp = player.Character:FindFirstChild("UniversalESP")
				if esp then esp:Destroy() end
			end
		end
		return
	end

	for _, player in ipairs(Players:GetPlayers()) do
		hookPlayerESP(player)
	end

	espPlayerAddedConn = Players.PlayerAdded:Connect(function(player)
		if espActive then
			hookPlayerESP(player)
		end
	end)
end

-- ** 2. AIMLOCK UNIVERSAL (LÓGICA) **
local function isValidTarget(part)
	if not part or not part:IsA("BasePart") or not part.Parent then return false end
	local char = part.Parent
	if char == localPlayer.Character then return false end
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

local function getClosestPlayerToCenter()
	local camera = getCamera()
	if not camera then return nil end

	local closestPart, shortestDistance = nil, math.huge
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
						closestPart = root
					end
				end
			end
		end
	end
	return closestPart
end

local function aimlockUpdate()
	if not aimlockActive then return end
	local camera = getCamera()
	local myChar = localPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")

	if not isValidTarget(lockedTarget) then
		lockedTarget = getClosestPlayerToCenter()
	end

	if camera and myRoot and lockedTarget then
		local targetFocus = lockedTarget.Position + Vector3.new(0, 1.5, 0)
		local delta = targetFocus - myRoot.Position
		if delta.Magnitude > 0.001 then
			local lookVector = delta.Unit
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = CFrame.lookAt(
				myRoot.Position - (lookVector * CAMERA_OFFSET_BACK) + Vector3.new(0, CAMERA_OFFSET_UP, 0),
				targetFocus
			)
			local flatLook = Vector3.new(lookVector.X, 0, lookVector.Z)
			if flatLook.Magnitude > 0.001 then
				myRoot.CFrame = CFrame.lookAt(myRoot.Position, myRoot.Position + flatLook.Unit)
			end
		end
	elseif camera then
		camera.CameraType = Enum.CameraType.Custom
	end
end

local function bindAimlock()
	if not aimlockBound then
		RunService:BindToRenderStep(bindingName, Enum.RenderPriority.Camera.Value + 1, aimlockUpdate)
		aimlockBound = true
	end
end

local function unbindAimlock()
	if aimlockBound then
		RunService:UnbindFromRenderStep(bindingName)
		aimlockBound = false
	end
	local camera = getCamera()
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
	lockedTarget = nil
end

local function makeDraggable(button, getSize)
	local dragging = false
	local moved = false
	local dragInput = nil
	local dragStart = Vector3.zero
	local startPos = button.Position

	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			dragStart = input.Position
			startPos = button.Position

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	button.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)

	UIS.InputChanged:Connect(function(input)
		if dragging and input == dragInput then
			local camera = getCamera()
			local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
			local size = getSize()
			local delta = input.Position - dragStart
			if delta.Magnitude > 5 then
				moved = true
			end
			local newX = math.clamp(startPos.X.Offset + delta.X, 0, math.max(0, viewport.X - size.X))
			local newY = math.clamp(startPos.Y.Offset + delta.Y, 0, math.max(0, viewport.Y - size.Y))
			button.Position = UDim2.fromOffset(newX, newY)
		end
	end)

	return function()
		return moved
	end
end

-- ** 3. CRIAR BOTÃO FLUTUANTE DE AIM **
local function criarBotaoFlutuante()
	if CoreGui:FindFirstChild("AimlockButtonGui") then return end

	local btnGui = Instance.new("ScreenGui")
	btnGui.Name = "AimlockButtonGui"
	btnGui.IgnoreGuiInset = true
	btnGui.ResetOnSpawn = false
	btnGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
	btnGui.DisplayOrder = 999999
	btnGui.Parent = CoreGui

	local btn = Instance.new("TextButton")
	btn.Name = "AimlockBtn"
	btn.Size = UDim2.fromOffset(55, 55)
	btn.Position = UDim2.new(1, -85, 0.7, 0)
	btn.Text = "AIM(T)"
	btn.TextScaled = true
	btn.Font = Enum.Font.GothamBold
	btn.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.ZIndex = 999999
	btn.AutoButtonColor = false
	btn.Parent = btnGui

	Instance.new("UICorner", btn).CornerRadius = UDim.new(1, 0)
	local stroke = Instance.new("UIStroke", btn)
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Thickness = 1.5
	stroke.Transparency = 0.3

	local wasDragged = makeDraggable(btn, function()
		return Vector2.new(55, 55)
	end)

	local function setAimlockState(active)
		aimlockActive = active
		if aimlockActive then
			btn.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
			btn.Text = "ON"
			bindAimlock()
		else
			btn.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
			btn.Text = "AIM(T)"
			unbindAimlock()
		end
	end

	btn.MouseButton1Click:Connect(function()
		if wasDragged() then return end
		setAimlockState(not aimlockActive)
	end)

	UIS.InputBegan:Connect(function(input, gameProcessed)
		if not gameProcessed and aimlockToggleState and input.KeyCode == TECLA_ATIVACAO then
			setAimlockState(not aimlockActive)
		end
	end)
end

local function destruirBotaoFlutuante()
	aimlockActive = false
	unbindAimlock()
	local gui = CoreGui:FindFirstChild("AimlockButtonGui")
	if gui then gui:Destroy() end
end

-- ** 4. INTERFACE NATIVA COMPLETA COM BOTÃO DE MINIMIZAR ARRASTÁVEL **
local function criarMenuNativo()
	local antigo = CoreGui:FindFirstChild("UniversalMenuGui")
	if antigo then antigo:Destroy() end

	local menuGui = Instance.new("ScreenGui")
	menuGui.Name = "UniversalMenuGui"
	menuGui.ResetOnSpawn = false
	menuGui.Parent = CoreGui

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(220, 150)
	frame.Position = UDim2.new(0.5, -110, 0.4, -75)
	frame.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	frame.BorderSizePixel = 0
	frame.Parent = menuGui
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

	local stroke = Instance.new("UIStroke", frame)
	stroke.Color = Color3.fromRGB(80, 80, 80)
	stroke.Thickness = 1.5

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 30)
	title.BackgroundTransparency = 1
	title.Text = "UNIVERSAL MENU"
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.Parent = frame

	local btnESP = Instance.new("TextButton")
	btnESP.Size = UDim2.new(0.9, 0, 0, 35)
	btnESP.Position = UDim2.new(0.05, 0, 0.25, 0)
	btnESP.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
	btnESP.Text = "ESP: OFF"
	btnESP.TextColor3 = Color3.fromRGB(200, 200, 200)
	btnESP.Font = Enum.Font.GothamMedium
	btnESP.TextSize = 12
	btnESP.Parent = frame
	Instance.new("UICorner", btnESP).CornerRadius = UDim.new(0, 5)

	local espLigado = false
	btnESP.MouseButton1Click:Connect(function()
		espLigado = not espLigado
		toggleUniversalESP(espLigado)
		btnESP.Text = espLigado and "ESP: ON" or "ESP: OFF"
		btnESP.BackgroundColor3 = espLigado and Color3.fromRGB(50, 150, 50) or Color3.fromRGB(45, 45, 45)
	end)

	local btnAimToggle = Instance.new("TextButton")
	btnAimToggle.Size = UDim2.new(0.9, 0, 0, 35)
	btnAimToggle.Position = UDim2.new(0.05, 0, 0.55, 0)
	btnAimToggle.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
	btnAimToggle.Text = "AIMLOCK: OFF"
	btnAimToggle.TextColor3 = Color3.fromRGB(200, 200, 200)
	btnAimToggle.Font = Enum.Font.GothamMedium
	btnAimToggle.TextSize = 12
	btnAimToggle.Parent = frame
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

	local btnMin = Instance.new("TextButton")
	btnMin.Size = UDim2.fromOffset(38, 38)
	btnMin.Position = UDim2.new(1, -58, 0.5, -19)
	btnMin.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	btnMin.Text = "≡"
	btnMin.TextColor3 = Color3.new(1, 1, 1)
	btnMin.Font = Enum.Font.GothamBold
	btnMin.TextSize = 18
	btnMin.Parent = menuGui
	Instance.new("UICorner", btnMin).CornerRadius = UDim.new(1, 0)

	local minStroke = Instance.new("UIStroke", btnMin)
	minStroke.Color = Color3.fromRGB(150, 150, 150)
	minStroke.Thickness = 1.2

	local wasMinDragged = makeDraggable(btnMin, function()
		return Vector2.new(38, 38)
	end)

	local visivel = true
	btnMin.MouseButton1Click:Connect(function()
		if wasMinDragged() then return end
		visivel = not visivel
		frame.Visible = visivel
		btnMin.Text = visivel and "≡" or "▶"
	end)
end

criarMenuNativo()
