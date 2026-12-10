--[[
	Emote & Dance Menu  (LocalScript fuer Executor, z. B. Delta auf dem iPad)

	- Modernes Menue mit drei Reitern: Emotes, Taenze, Spezial
	- Gemuetliches Tempo (einstellbar: 0.5x, 1x, 1.5x)
	- Spezial: "Umfallen" - du faellst nach hinten um und bleibst liegen
	  (Laufen oder Springen laesst dich wieder aufstehen)
	- Unterstuetzt R6 und R15 automatisch
	- Touch-freundlich: grosse Buttons, mit dem Finger verschiebbar, einklappbar
	- Keine Animation-IDs: alle Bewegungen werden ueber die Gelenke berechnet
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
-- Bewegungen
-- Jede pose-Funktion bekommt die Zeit t (Sekunden) und liefert Drehungen
-- im Koerper-Raum:
--   R / L  = rechter / linker Arm (Drehpunkt: Schulter)
--   Neck   = Kopf (Drehpunkt: Hals)
--   Root   = ganzer Koerper (Drehpunkt: Koerpermitte)
-- Richtungen:
--   CFrame.Angles(x, 0, 0), x positiv -> Arm nach vorne/oben
--   CFrame.Angles(0, 0, z), z positiv -> rechter Arm zur Seite
--   CFrame.Angles(0, 0, z), z negativ -> linker Arm zur Seite
---------------------------------------------------------------------
local rad = math.rad
local sin = math.sin
local abs = math.abs
local TAU = math.pi * 2

local function A(x, y, z)
	return CFrame.Angles(x or 0, y or 0, z or 0)
end

local function wave01(t, hz, offset)
	return (sin(t * hz * TAU + (offset or 0)) + 1) / 2
end

local function lerp(a, b, k)
	return a + (b - a) * k
end

local EMOTES = {
	-------------------------------------------------------------- Emotes
	{
		category = 1, name = "Winken", icon = "👋",
		pose = function(t)
			return { R = A(0, 0, rad(155) + sin(t * 2 * TAU) * rad(25)) }
		end,
	},
	{
		category = 1, name = "Boxen", icon = "🥊",
		pose = function(t)
			return {
				R = A(rad(70) + sin(t * 1.5 * TAU) * rad(25)),
				L = A(rad(70) + sin(t * 1.5 * TAU + math.pi) * rad(25)),
			}
		end,
	},
	{
		category = 1, name = "Klatschen", icon = "👏",
		pose = function(t)
			local inward = rad(18) + sin(t * 2 * TAU) * rad(18)
			return {
				R = A(0, inward, 0) * A(rad(80)),
				L = A(0, -inward, 0) * A(rad(80)),
			}
		end,
	},
	{
		category = 1, name = "Trommeln", icon = "🥁",
		pose = function(t)
			return {
				R = A(rad(50) + sin(t * 2.5 * TAU) * rad(25)),
				L = A(rad(50) + sin(t * 2.5 * TAU + math.pi) * rad(25)),
			}
		end,
	},
	{
		category = 1, name = "Jubeln", icon = "🙌",
		pose = function(t)
			local pump = sin(t * 1.5 * TAU) * rad(20)
			return {
				R = A(0, 0, rad(150) + pump),
				L = A(0, 0, -(rad(150) + pump)),
			}
		end,
	},
	{
		category = 1, name = "Windmuehle", icon = "🌀",
		pose = function(t)
			return { R = A(t * 1 * TAU) }
		end,
	},

	-------------------------------------------------------------- Taenze
	{
		category = 2, name = "Hueft-Swing", icon = "💃",
		pose = function(t)
			local s = sin(t * 1 * TAU)
			return {
				Root = CFrame.new(s * 0.25, 0, 0) * A(0, 0, s * rad(8)),
				R = A(0, 0, rad(55) + s * rad(20)),
				L = A(0, 0, -(rad(55) - s * rad(20))),
				Neck = A(0, 0, -s * rad(8)),
			}
		end,
	},
	{
		category = 2, name = "Disco", icon = "🕺",
		pose = function(t)
			local k = wave01(t, 0.8)
			return {
				Root = CFrame.new(0, abs(sin(t * 1.6 * TAU)) * 0.15, 0) * A(0, (k - 0.5) * rad(20), 0),
				R = A(lerp(rad(35), 0, k), 0, lerp(rad(-20), rad(150), k)),
				L = A(0, 0, rad(-25)),
				Neck = A(0, (k - 0.5) * rad(30), 0),
			}
		end,
	},
	{
		category = 2, name = "Roboter", icon = "🤖",
		pose = function(t)
			local step = math.floor(t * 1.5) % 4
			local poses = {
				[0] = { R = A(rad(90)), L = A(0), twist = rad(15) },
				[1] = { R = A(0), L = A(rad(90)), twist = rad(-15) },
				[2] = { R = A(0, 0, rad(90)), L = A(0, 0, rad(-90)), twist = 0 },
				[3] = { R = A(rad(170)), L = A(rad(170)), twist = 0 },
			}
			local p = poses[step]
			return {
				Root = A(0, p.twist, 0),
				R = p.R,
				L = p.L,
				Neck = A(0, -p.twist, 0),
			}
		end,
	},
	{
		category = 2, name = "Hampelmann", icon = "⭐",
		pose = function(t)
			local k = wave01(t, 1)
			return {
				Root = CFrame.new(0, k * 0.35, 0),
				R = A(0, 0, rad(10) + k * rad(150)),
				L = A(0, 0, -(rad(10) + k * rad(150))),
			}
		end,
	},
	{
		category = 2, name = "Schwimmer", icon = "🏊",
		pose = function(t)
			return {
				Root = A(rad(-12)),
				R = A(t * 0.8 * TAU),
				L = A(t * 0.8 * TAU + math.pi),
				Neck = A(0, sin(t * 0.8 * TAU) * rad(25), 0),
			}
		end,
	},
	{
		category = 2, name = "Luftgitarre", icon = "🎸",
		pose = function(t)
			return {
				Neck = A(-(rad(5) + abs(sin(t * 1 * TAU)) * rad(25))),
				L = A(0, rad(-30), 0) * A(rad(70)),
				R = A(0, rad(30), 0) * A(rad(40) + sin(t * 2 * TAU) * rad(15)),
				Root = A(rad(-5)),
			}
		end,
	},

	-------------------------------------------------------------- Spezial
	{
		category = 3, name = "Umfallen", icon = "💀",
		standUpOnMove = true,
		pose = function(t, ctx)
			-- In 0.45 Sekunden nach hinten umkippen, dann liegen bleiben
			local p = math.min(t / 0.45, 1)
			local fall = p * p
			local drop = ctx.rootHeight - 0.55
			return {
				Root = CFrame.new(0, -drop * fall, 0) * A(rad(90) * fall),
				R = A(rad(20) * fall, 0, rad(95) * fall),
				L = A(rad(20) * fall, 0, -rad(95) * fall),
				Neck = A(0, rad(30) * fall, 0),
			}
		end,
	},
}

local CATEGORIES = { "Emotes", "Tänze", "Spezial" }
local SPEEDS = { 0.5, 1, 1.5 }
local SPEED_LABELS = { "0.5x", "1x", "1.5x" }
local JOINT_KEYS = { "R", "L", "Neck", "Root" }

---------------------------------------------------------------------
-- Gelenke finden (R6 oder R15)
---------------------------------------------------------------------
local function findMotor(character, partName, motorName)
	local part = character:FindFirstChild(partName)
	local motor = part and part:FindFirstChild(motorName)
	if motor and motor:IsA("Motor6D") then
		return motor
	end
	return nil
end

local function getJoints(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not rootPart then
		return nil
	end

	local joints = { humanoid = humanoid, armExtra = { R = {}, L = {} } }

	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		joints.R = findMotor(character, "RightUpperArm", "RightShoulder")
		joints.L = findMotor(character, "LeftUpperArm", "LeftShoulder")
		joints.Neck = findMotor(character, "Head", "Neck")
		joints.Root = findMotor(character, "LowerTorso", "Root")
		-- Ellbogen und Handgelenke gerade halten, damit die Laufanimation
		-- die Arme nicht verbiegt
		local extras = {
			{ "R", "RightLowerArm", "RightElbow" },
			{ "R", "RightHand", "RightWrist" },
			{ "L", "LeftLowerArm", "LeftElbow" },
			{ "L", "LeftHand", "LeftWrist" },
		}
		for _, info in ipairs(extras) do
			local motor = findMotor(character, info[2], info[3])
			if motor then
				table.insert(joints.armExtra[info[1]], motor)
			end
		end
		joints.rootHeight = humanoid.HipHeight + rootPart.Size.Y / 2
	else
		joints.R = findMotor(character, "Torso", "Right Shoulder")
		joints.L = findMotor(character, "Torso", "Left Shoulder")
		joints.Neck = findMotor(character, "Torso", "Neck")
		joints.Root = findMotor(character, "HumanoidRootPart", "RootJoint")
		local leg = character:FindFirstChild("Right Leg")
		local legHeight = (leg and leg:IsA("BasePart")) and leg.Size.Y or 2
		joints.rootHeight = rootPart.Size.Y / 2 + legHeight
	end

	if not joints.R and not joints.L then
		return nil
	end
	return joints
end

-- Drehung im Koerper-Raum um den Gelenkpunkt anwenden (Arme, Kopf).
-- So funktioniert dieselbe Formel fuer R6 und R15.
local function rotateAtJoint(originalC0, rotation)
	local position = CFrame.new(originalC0.Position)
	return position * rotation * (position:Inverse() * originalC0)
end

---------------------------------------------------------------------
-- Emote-Steuerung
---------------------------------------------------------------------
local state = {
	emoteIndex = nil,
	speedIndex = 2,
	elapsed = 0,
	realTime = 0,
	connection = nil,
	saved = {},   -- [Motor6D] = originales C0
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
		warn("[Emote Menu] Gelenke nicht gefunden.")
		return
	end

	for _, key in ipairs(JOINT_KEYS) do
		if joints[key] then
			state.saved[joints[key]] = joints[key].C0
		end
	end

	state.emoteIndex = index
	state.elapsed = 0
	state.realTime = 0

	local emote = EMOTES[index]
	local ctx = { rootHeight = joints.rootHeight }

	-- Stepped laeuft NACH dem Animator: Hier ueberschreiben wir die
	-- Standard-Animation der benutzten Gelenke und drehen deren C0.
	state.connection = RunService.Stepped:Connect(function(_, deltaTime)
		if player.Character ~= character or joints.humanoid.Health <= 0 then
			stopEmote()
			return
		end

		state.realTime = state.realTime + deltaTime
		state.elapsed = state.elapsed + deltaTime * SPEEDS[state.speedIndex]

		-- Beim Umfallen: Laufen oder Springen = wieder aufstehen
		if emote.standUpOnMove and state.realTime > 0.6 then
			if joints.humanoid.MoveDirection.Magnitude > 0.1 or joints.humanoid.Jump then
				stopEmote()
				return
			end
		end

		local pose = emote.pose(state.elapsed, ctx)

		for _, key in ipairs(JOINT_KEYS) do
			local motor = joints[key]
			if motor and motor.Parent then
				local rotation = pose[key]
				if rotation then
					motor.Transform = CFrame.new()
					if key == "Root" then
						motor.C0 = rotation * state.saved[motor]
					else
						motor.C0 = rotateAtJoint(state.saved[motor], rotation)
					end
					local extras = joints.armExtra[key]
					if extras then
						for _, extra in ipairs(extras) do
							if extra.Parent then
								extra.Transform = CFrame.new()
							end
						end
					end
				else
					motor.C0 = state.saved[motor]
				end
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
	Size = UDim2.new(0, 310, 0, 414),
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
	Text = "✨ Emotes & Tänze",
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
	Name = "Close",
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

-- Reiter (Emotes / Taenze / Spezial)
local tabRow = create("Frame", {
	BackgroundColor3 = COLORS.panel,
	Position = UDim2.new(0, 14, 0, 64),
	Size = UDim2.new(1, -28, 0, 36),
}, {
	corner(10),
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
tabRow.Parent = main

-- Emote-Raster
local grid = create("Frame", {
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 14, 0, 112),
	Size = UDim2.new(1, -28, 0, 204),
}, {
	create("UIGridLayout", {
		CellSize = UDim2.new(0.5, -6, 0, 60),
		CellPadding = UDim2.new(0, 12, 0, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
grid.Parent = main

local selectedCategory = 1
local tabButtons = {}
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
		Visible = emote.category == selectedCategory,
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

for index, label in ipairs(CATEGORIES) do
	local button = create("TextButton", {
		Name = "Tab" .. index,
		LayoutOrder = index,
		Text = label,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = COLORS.text,
		BackgroundColor3 = COLORS.accent,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Size = UDim2.new(1 / #CATEGORIES, 0, 1, 0),
	}, { corner(10) })
	button.Parent = tabRow
	tabButtons[index] = button

	track(button.Activated:Connect(function()
		selectedCategory = index
		for emoteIndex, entry in ipairs(emoteButtons) do
			entry.button.Visible = EMOTES[emoteIndex].category == selectedCategory
		end
		onStateChanged()
	end))
end

-- Tempo
local speedLabel = create("TextLabel", {
	Text = "Tempo",
	Font = Enum.Font.GothamSemibold,
	TextSize = 14,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 18, 0, 326),
	Size = UDim2.new(0, 60, 0, 32),
})
speedLabel.Parent = main

local speedRow = create("Frame", {
	BackgroundColor3 = COLORS.panel,
	Position = UDim2.new(0, 80, 0, 326),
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
		Name = "Speed" .. index,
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
	Name = "Stop",
	Text = "⏹  Stopp",
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = COLORS.text,
	BackgroundColor3 = COLORS.stop,
	AutoButtonColor = false,
	Position = UDim2.new(0, 14, 0, 368),
	Size = UDim2.new(1, -28, 0, 36),
}, { corner(12) })
stopButton.Parent = main
track(stopButton.Activated:Connect(stopEmote))

-- Runder Button zum Wieder-Oeffnen (wenn das Menue eingeklappt ist)
local openButton = create("TextButton", {
	Name = "Open",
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

-- Anzeige aktualisieren (aktiver Emote, Reiter, Tempo)
onStateChanged = function()
	for index, entry in ipairs(emoteButtons) do
		local active = state.emoteIndex == index
		tween(entry.button, { BackgroundColor3 = active and COLORS.accent or COLORS.button })
		entry.stroke.Transparency = active and 0 or 1
	end
	for index, button in ipairs(tabButtons) do
		tween(button, { BackgroundTransparency = (selectedCategory == index) and 0 or 1 })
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
