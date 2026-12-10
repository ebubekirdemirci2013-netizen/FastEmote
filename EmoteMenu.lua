--[[
	Emote Menu  (LocalScript fuer Executor, z. B. Delta auf dem iPad)

	- Modernes Menue mit 6 schnellen Emotes
	- Unterstuetzt R6 und R15 automatisch
	- Touch-freundlich: grosse Buttons, Menue mit dem Finger verschiebbar,
	  einklappbar ueber den runden Button
	- 3 Geschwindigkeitsstufen
	- Keine Animation-IDs: die Bewegung wird ueber die Schultergelenke berechnet
	- Nur auf deinem eigenen Bildschirm sichtbar
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

---------------------------------------------------------------------
-- Alte Version aufraeumen, falls das Script mehrfach ausgefuehrt wird
---------------------------------------------------------------------
local env = (type(getgenv) == "function" and getgenv()) or _G
if type(env.EmoteMenuCleanup) == "function" then
	pcall(env.EmoteMenuCleanup)
end

local connections = {}
local function track(connection)
	table.insert(connections, connection)
	return connection
end

---------------------------------------------------------------------
-- Emotes
-- Jede Funktion bekommt die Zeit t (Sekunden) und liefert Drehungen
-- im Koerper-Raum fuer den rechten (R) und linken (L) Arm.
--   CFrame.Angles(x, 0, 0) mit positivem x  -> Arm nach vorne/oben
--   CFrame.Angles(0, 0, z) mit positivem z  -> rechter Arm zur Seite
--   CFrame.Angles(0, 0, z) mit negativem z  -> linker Arm zur Seite
---------------------------------------------------------------------
local rad = math.rad
local sin = math.sin
local TAU = math.pi * 2

local EMOTES = {
	{
		name = "Turbo-Winken",
		icon = "👋",
		pose = function(t)
			local wave = sin(t * 4 * TAU)
			return { R = CFrame.Angles(0, 0, rad(155) + wave * rad(25)) }
		end,
	},
	{
		name = "Boxen",
		icon = "🥊",
		pose = function(t)
			local r = sin(t * 3 * TAU)
			local l = sin(t * 3 * TAU + math.pi)
			return {
				R = CFrame.Angles(rad(70) + r * rad(25), 0, 0),
				L = CFrame.Angles(rad(70) + l * rad(25), 0, 0),
			}
		end,
	},
	{
		name = "Klatschen",
		icon = "👏",
		pose = function(t)
			local inward = rad(18) + sin(t * 4 * TAU) * rad(18)
			return {
				R = CFrame.Angles(0, inward, 0) * CFrame.Angles(rad(80), 0, 0),
				L = CFrame.Angles(0, -inward, 0) * CFrame.Angles(rad(80), 0, 0),
			}
		end,
	},
	{
		name = "Trommeln",
		icon = "🥁",
		pose = function(t)
			local r = sin(t * 5 * TAU)
			local l = sin(t * 5 * TAU + math.pi)
			return {
				R = CFrame.Angles(rad(50) + r * rad(25), 0, 0),
				L = CFrame.Angles(rad(50) + l * rad(25), 0, 0),
			}
		end,
	},
	{
		name = "Jubeln",
		icon = "🙌",
		pose = function(t)
			local pump = sin(t * 3 * TAU) * rad(20)
			return {
				R = CFrame.Angles(0, 0, rad(150) + pump),
				L = CFrame.Angles(0, 0, -(rad(150) + pump)),
			}
		end,
	},
	{
		name = "Windmuehle",
		icon = "🌀",
		pose = function(t)
			return { R = CFrame.Angles(t * 2 * TAU, 0, 0) }
		end,
	},
}

local SPEEDS = { 1, 1.5, 2 }
local SPEED_LABELS = { "1x", "1.5x", "2x" }

---------------------------------------------------------------------
-- Gelenke finden (R6 oder R15)
---------------------------------------------------------------------
local function getJoints(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end

	local joints = { extra = {} }

	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		local function motor(partName, motorName)
			local part = character:FindFirstChild(partName)
			local m = part and part:FindFirstChild(motorName)
			if m and m:IsA("Motor6D") then
				return m
			end
			return nil
		end
		joints.R = motor("RightUpperArm", "RightShoulder")
		joints.L = motor("LeftUpperArm", "LeftShoulder")
		-- Ellbogen und Handgelenke gerade halten, damit die Laufanimation
		-- die Arme nicht verbiegt
		local extraList = {
			motor("RightLowerArm", "RightElbow"),
			motor("RightHand", "RightWrist"),
			motor("LeftLowerArm", "LeftElbow"),
			motor("LeftHand", "LeftWrist"),
		}
		for i = 1, 4 do
			if extraList[i] then
				table.insert(joints.extra, extraList[i])
			end
		end
	else
		local torso = character:FindFirstChild("Torso")
		if torso then
			local r = torso:FindFirstChild("Right Shoulder")
			local l = torso:FindFirstChild("Left Shoulder")
			if r and r:IsA("Motor6D") then
				joints.R = r
			end
			if l and l:IsA("Motor6D") then
				joints.L = l
			end
		end
	end

	if not joints.R and not joints.L then
		return nil
	end
	return joints
end

-- Drehung im Koerper-Raum auf ein Schultergelenk anwenden.
-- So funktioniert dieselbe Emote-Formel fuer R6 und R15.
local function applyBodyRotation(originalC0, rotation)
	local position = CFrame.new(originalC0.Position)
	local orientation = position:Inverse() * originalC0
	return position * rotation * orientation
end

---------------------------------------------------------------------
-- Emote-Steuerung
---------------------------------------------------------------------
local state = {
	emoteIndex = nil,
	speedIndex = 2,
	elapsed = 0,
	connection = nil,
	saved = {},   -- [Motor6D] = originales C0
	joints = nil,
	character = nil,
}

local onStateChanged = function() end

local function stopEmote()
	if state.connection then
		state.connection:Disconnect()
		state.connection = nil
	end
	for motor, c0 in pairs(state.saved) do
		if motor.Parent then
			motor.C0 = c0
			motor.Transform = CFrame.new()
		end
	end
	state.saved = {}
	state.joints = nil
	state.character = nil
	state.emoteIndex = nil
	onStateChanged()
end

local function startEmote(index)
	stopEmote()

	local character = player.Character
	if not character then
		return
	end
	local joints = getJoints(character)
	if not joints then
		warn("[Emote Menu] Schultern nicht gefunden.")
		return
	end

	state.joints = joints
	state.character = character
	state.emoteIndex = index
	state.elapsed = 0
	if joints.R then
		state.saved[joints.R] = joints.R.C0
	end
	if joints.L then
		state.saved[joints.L] = joints.L.C0
	end

	local emote = EMOTES[index]

	-- Stepped laeuft NACH dem Animator: Hier ueberschreiben wir die
	-- Standard-Animation der Arme und drehen den Gelenk-Offset C0.
	state.connection = RunService.Stepped:Connect(function(_, deltaTime)
		if player.Character ~= character then
			stopEmote()
			return
		end
		state.elapsed = state.elapsed + deltaTime * SPEEDS[state.speedIndex]
		local pose = emote.pose(state.elapsed)

		for _, side in ipairs({ "R", "L" }) do
			local motor = joints[side]
			if motor and motor.Parent then
				motor.Transform = CFrame.new()
				if pose[side] then
					motor.C0 = applyBodyRotation(state.saved[motor], pose[side])
				else
					motor.C0 = state.saved[motor]
				end
			end
		end
		for _, motor in ipairs(joints.extra) do
			if motor.Parent then
				motor.Transform = CFrame.new()
			end
		end
	end)

	onStateChanged()
end

track(player.CharacterAdded:Connect(function()
	stopEmote()
end))

---------------------------------------------------------------------
-- Design
---------------------------------------------------------------------
local COLORS = {
	background = Color3.fromRGB(22, 24, 33),
	panel = Color3.fromRGB(32, 35, 48),
	button = Color3.fromRGB(44, 48, 66),
	accent = Color3.fromRGB(124, 92, 255),
	accent2 = Color3.fromRGB(0, 200, 255),
	text = Color3.fromRGB(240, 242, 255),
	muted = Color3.fromRGB(150, 155, 180),
	stop = Color3.fromRGB(235, 70, 90),
}

local function create(className, props, children)
	local obj = Instance.new(className)
	for key, value in pairs(props or {}) do
		obj[key] = value
	end
	for _, child in ipairs(children or {}) do
		child.Parent = obj
	end
	return obj
end

local function corner(radius)
	return create("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function stroke(color, thickness, transparency)
	return create("UIStroke", {
		Color = color,
		Thickness = thickness,
		Transparency = transparency or 0,
	})
end

local function gradient()
	return create("UIGradient", {
		Color = ColorSequence.new(COLORS.accent, COLORS.accent2),
		Rotation = 30,
	})
end

local function tween(obj, props, duration)
	TweenService:Create(obj, TweenInfo.new(duration or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

-- GUI-Container: gethui() (Executor) oder sonst PlayerGui
local guiParent
if type(gethui) == "function" then
	local ok, result = pcall(gethui)
	if ok and result then
		guiParent = result
	end
end
if not guiParent then
	guiParent = player:WaitForChild("PlayerGui")
end

local screenGui = create("ScreenGui", {
	Name = "EmoteMenu",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})

-- Hauptfenster
local main = create("Frame", {
	Name = "Main",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 24, 0.5, 0),
	Size = UDim2.new(0, 300, 0, 368),
	BackgroundColor3 = COLORS.background,
	BorderSizePixel = 0,
}, {
	corner(18),
	stroke(COLORS.accent, 1.5, 0.4),
})
main.Parent = screenGui

-- Titelleiste (zum Verschieben)
local titleBar = create("Frame", {
	Name = "TitleBar",
	Size = UDim2.new(1, 0, 0, 52),
	BackgroundTransparency = 1,
})
titleBar.Parent = main

local title = create("TextLabel", {
	Text = "✨ Emote Menu",
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	TextColor3 = COLORS.text,
	TextXAlignment = Enum.TextXAlignment.Left,
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 18, 0, 0),
	Size = UDim2.new(1, -70, 1, 0),
})
title.Parent = titleBar

local closeButton = create("TextButton", {
	Text = "–",
	Font = Enum.Font.GothamBold,
	TextSize = 22,
	TextColor3 = COLORS.text,
	BackgroundColor3 = COLORS.button,
	AutoButtonColor = false,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.new(0, 36, 0, 36),
}, { corner(10) })
closeButton.Parent = titleBar

local divider = create("Frame", {
	BackgroundColor3 = COLORS.accent,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 18, 0, 52),
	Size = UDim2.new(1, -36, 0, 2),
}, { gradient() })
divider.Parent = main

-- Emote-Raster
local grid = create("Frame", {
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 14, 0, 66),
	Size = UDim2.new(1, -28, 0, 204),
}, {
	create("UIGridLayout", {
		CellSize = UDim2.new(0.5, -6, 0, 60),
		CellPadding = UDim2.new(0, 12, 0, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
grid.Parent = main

local emoteButtons = {}
for index, emote in ipairs(EMOTES) do
	local button = create("TextButton", {
		Name = emote.name,
		LayoutOrder = index,
		Text = emote.icon .. "  " .. emote.name,
		Font = Enum.Font.GothamSemibold,
		TextSize = 15,
		TextColor3 = COLORS.text,
		BackgroundColor3 = COLORS.button,
		AutoButtonColor = false,
	}, { corner(12) })
	local buttonStroke = stroke(COLORS.accent, 2, 1)
	buttonStroke.Parent = button
	button.Parent = grid
	emoteButtons[index] = { button = button, stroke = buttonStroke }

	track(button.Activated:Connect(function()
		if state.emoteIndex == index then
			stopEmote()
		else
			startEmote(index)
		end
	end))
end

-- Geschwindigkeit
local speedLabel = create("TextLabel", {
	Text = "Tempo",
	Font = Enum.Font.GothamSemibold,
	TextSize = 14,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 18, 0, 280),
	Size = UDim2.new(0, 60, 0, 32),
})
speedLabel.Parent = main

local speedRow = create("Frame", {
	BackgroundColor3 = COLORS.panel,
	Position = UDim2.new(0, 80, 0, 280),
	Size = UDim2.new(1, -94, 0, 32),
}, {
	corner(10),
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
speedRow.Parent = main

local speedButtons = {}
for index, label in ipairs(SPEED_LABELS) do
	local button = create("TextButton", {
		LayoutOrder = index,
		Text = label,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = COLORS.text,
		BackgroundColor3 = COLORS.accent,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Size = UDim2.new(1 / #SPEED_LABELS, 0, 1, 0),
	}, { corner(10) })
	button.Parent = speedRow
	speedButtons[index] = button

	track(button.Activated:Connect(function()
		state.speedIndex = index
		onStateChanged()
	end))
end

-- Stopp-Button
local stopButton = create("TextButton", {
	Text = "⏹  Stopp",
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = COLORS.text,
	BackgroundColor3 = COLORS.stop,
	AutoButtonColor = false,
	Position = UDim2.new(0, 14, 0, 322),
	Size = UDim2.new(1, -28, 0, 36),
}, { corner(12) })
stopButton.Parent = main
track(stopButton.Activated:Connect(stopEmote))

-- Runder Button zum Wieder-Oeffnen (wenn das Menue eingeklappt ist)
local openButton = create("TextButton", {
	Text = "✨",
	Font = Enum.Font.GothamBold,
	TextSize = 26,
	TextColor3 = COLORS.text,
	BackgroundColor3 = COLORS.accent,
	AutoButtonColor = false,
	Visible = false,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 24, 0.5, 0),
	Size = UDim2.new(0, 58, 0, 58),
}, {
	create("UICorner", { CornerRadius = UDim.new(1, 0) }),
	gradient(),
	stroke(COLORS.text, 2, 0.6),
})
openButton.Parent = screenGui

track(closeButton.Activated:Connect(function()
	main.Visible = false
	openButton.Visible = true
end))
track(openButton.Activated:Connect(function()
	openButton.Visible = false
	main.Visible = true
end))

-- Anzeige aktualisieren (aktiver Emote, Tempo)
onStateChanged = function()
	for index, entry in ipairs(emoteButtons) do
		local active = state.emoteIndex == index
		tween(entry.button, { BackgroundColor3 = active and COLORS.accent or COLORS.button })
		entry.stroke.Transparency = active and 0 or 1
	end
	for index, button in ipairs(speedButtons) do
		tween(button, { BackgroundTransparency = (state.speedIndex == index) and 0 or 1 })
	end
end
onStateChanged()

---------------------------------------------------------------------
-- Menue mit Finger oder Maus verschieben
---------------------------------------------------------------------
local dragging = false
local dragStart = nil
local startPosition = nil
local dragInput = nil

track(titleBar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = true
		dragStart = input.Position
		startPosition = main.Position
		dragInput = input
	end
end))

track(UserInputService.InputChanged:Connect(function(input)
	if not dragging then
		return
	end
	local isTouch = input.UserInputType == Enum.UserInputType.Touch and input == dragInput
	local isMouse = input.UserInputType == Enum.UserInputType.MouseMovement
	if isTouch or isMouse then
		local delta = input.Position - dragStart
		main.Position = UDim2.new(
			startPosition.X.Scale, startPosition.X.Offset + delta.X,
			startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
		)
	end
end))

track(UserInputService.InputEnded:Connect(function(input)
	if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = false
		dragInput = nil
	end
end))

screenGui.Parent = guiParent

---------------------------------------------------------------------
-- Aufraeumen beim erneuten Ausfuehren
---------------------------------------------------------------------
env.EmoteMenuCleanup = function()
	stopEmote()
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	connections = {}
	screenGui:Destroy()
end
