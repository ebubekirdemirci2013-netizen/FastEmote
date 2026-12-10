--[[
	Emote & Dance Menu  (LocalScript fuer Executor, z. B. Delta auf dem iPad)

	- Buntes Menue mit drei Reitern: Emotes, Taenze, Spezial
	- Gemuetliches Tempo (einstellbar: 0.5x, 1x, 1.5x)
	- Spezial: "Umfallen" - du faellst nach hinten um und bleibst liegen,
	  bis du laeufst, springst oder auf Stopp drueckst
	- Unterstuetzt R6 und R15 automatisch
	- Touch-freundlich: grosse Karten, Menue und eingeklappter Button
	  lassen sich mit dem Finger verschieben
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
-- Jede pose-Funktion bekommt die Zeit t (Sekunden) und ctx und liefert
-- Drehungen im Koerper-Raum:
--   R / L    = rechter / linker Arm (Drehpunkt: Mitte der Schulter)
--   RE / LE  = rechter / linker Ellbogen (nur R15)
--   Neck     = Kopf (Drehpunkt: Hals)
--   Root     = ganzer Koerper (Drehpunkt: Koerpermitte)
-- Richtungen:
--   A(x, 0, 0), x positiv          -> Arm nach vorne/oben, Ellbogen beugen
--   A(0, 0, z), z positiv          -> rechter Arm zur Seite
--   A(0, 0, z), z negativ          -> linker Arm zur Seite
--   A(0, y, 0), y positiv          -> rechter Arm zur Koerpermitte
---------------------------------------------------------------------
local rad = math.rad
local sin = math.sin
local abs = math.abs
local max = math.max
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

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local EMOTES = {
	-------------------------------------------------------------- Emotes
	{
		category = 1, name = "Winken", icon = "👋",
		colors = { rgb(255, 170, 0), rgb(255, 80, 130) },
		pose = function(t)
			return {
				R = A(rad(10), 0, rad(150) + sin(t * 1.8 * TAU) * rad(22)),
				Neck = A(0, 0, rad(-6)),
			}
		end,
	},
	{
		category = 1, name = "Boxen", icon = "🥊",
		colors = { rgb(255, 60, 60), rgb(255, 150, 40) },
		pose = function(t, ctx)
			-- Abwechselnd rechts und links zuschlagen, sonst Deckung
			local f = 0.75
			local kR = max(0, sin(t * f * TAU)) ^ 3
			local kL = max(0, sin(t * f * TAU + math.pi)) ^ 3
			local bounce = abs(sin(t * f * 2 * TAU)) * 0.08
			local pose = {
				Root = CFrame.new(0, bounce, 0) * A(0, (kR - kL) * rad(18), 0),
				Neck = A(rad(-8), (kL - kR) * rad(10), 0),
			}
			if ctx.hasElbows then
				pose.R = A(0, lerp(rad(28), rad(8), kR), 0) * A(lerp(rad(40), rad(88), kR))
				pose.L = A(0, -lerp(rad(28), rad(8), kL), 0) * A(lerp(rad(40), rad(88), kL))
				pose.RE = A(lerp(rad(115), rad(5), kR))
				pose.LE = A(lerp(rad(115), rad(5), kL))
			else
				pose.R = A(0, lerp(rad(35), rad(10), kR), 0) * A(lerp(rad(70), rad(92), kR))
				pose.L = A(0, -lerp(rad(35), rad(10), kL), 0) * A(lerp(rad(70), rad(92), kL))
			end
			return pose
		end,
	},
	{
		category = 1, name = "Klatschen", icon = "👏",
		colors = { rgb(255, 210, 50), rgb(255, 120, 30) },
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
		colors = { rgb(0, 200, 150), rgb(0, 130, 255) },
		pose = function(t)
			return {
				R = A(rad(50) + sin(t * 2.5 * TAU) * rad(25)),
				L = A(rad(50) + sin(t * 2.5 * TAU + math.pi) * rad(25)),
			}
		end,
	},
	{
		category = 1, name = "Jubeln", icon = "🙌",
		colors = { rgb(255, 80, 200), rgb(140, 70, 255) },
		pose = function(t)
			local pump = sin(t * 1.5 * TAU) * rad(18)
			return {
				Root = CFrame.new(0, wave01(t, 1.5) * 0.15, 0),
				R = A(0, 0, rad(150) + pump),
				L = A(0, 0, -(rad(150) + pump)),
			}
		end,
	},
	{
		category = 1, name = "Windmühle", icon = "🌀",
		colors = { rgb(0, 210, 255), rgb(80, 90, 255) },
		pose = function(t)
			return { R = A(t * 1 * TAU) }
		end,
	},

	-------------------------------------------------------------- Taenze
	{
		category = 2, name = "Hüft-Swing", icon = "💃",
		colors = { rgb(255, 70, 170), rgb(255, 160, 70) },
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
		colors = { rgb(170, 70, 255), rgb(0, 200, 255) },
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
		colors = { rgb(110, 130, 160), rgb(40, 200, 220) },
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
		colors = { rgb(255, 200, 0), rgb(255, 90, 0) },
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
		colors = { rgb(0, 160, 255), rgb(0, 230, 190) },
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
		colors = { rgb(255, 60, 60), rgb(120, 40, 220) },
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
		colors = { rgb(80, 80, 110), rgb(210, 40, 60) },
		standUpOnMove = true,
		pose = function(t, ctx)
			-- In 0.45 Sekunden nach hinten umkippen, dann liegen bleiben
			local p = math.min(t / 0.45, 1)
			local fall = p * p
			-- Koerpermitte landet knapp ueber dem Boden (nicht einsinken)
			local drop = ctx.rootHeight - 0.75
			return {
				Root = CFrame.new(0, -drop * fall, 0) * A(rad(90) * fall),
				R = A(rad(15) * fall, 0, rad(95) * fall),
				L = A(rad(15) * fall, 0, -rad(95) * fall),
				Neck = A(0, rad(30) * fall, 0),
			}
		end,
	},
}

local CATEGORIES = { "🎭 Emotes", "💃 Tänze", "⭐ Spezial" }
local SPEEDS = { 0.5, 1, 1.5 }
local SPEED_LABELS = { "🐢 0.5x", "1x", "🐇 1.5x" }
local JOINT_KEYS = { "R", "L", "RE", "LE", "Neck", "Root" }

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

	local joints = { humanoid = humanoid, wrists = { R = {}, L = {} } }

	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		joints.R = findMotor(character, "RightUpperArm", "RightShoulder")
		joints.L = findMotor(character, "LeftUpperArm", "LeftShoulder")
		joints.RE = findMotor(character, "RightLowerArm", "RightElbow")
		joints.LE = findMotor(character, "LeftLowerArm", "LeftElbow")
		joints.Neck = findMotor(character, "Head", "Neck")
		joints.Root = findMotor(character, "LowerTorso", "Root")
		local rightWrist = findMotor(character, "RightHand", "RightWrist")
		local leftWrist = findMotor(character, "LeftHand", "LeftWrist")
		if rightWrist then
			table.insert(joints.wrists.R, rightWrist)
		end
		if leftWrist then
			table.insert(joints.wrists.L, leftWrist)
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
	joints.hasElbows = joints.RE ~= nil and joints.LE ~= nil
	return joints
end

-- Drehung im Koerper-Raum um einen Punkt (pivot) anwenden.
local function rotateAround(pivot, originalC0, rotation)
	local p = CFrame.new(pivot)
	return p * rotation * p:Inverse() * originalC0
end

-- Arme drehen sich um die Mitte ihres oberen Endes (nicht um die
-- Innenkante), damit sie beim Hochheben nicht in Kopf oder Koerper
-- hineinschwenken.
local function armPivot(motor, originalC0)
	local c1 = motor.C1
	local local1 = CFrame.new(0, c1.Position.Y, 0)
	return (originalC0 * c1:Inverse() * local1).Position
end

---------------------------------------------------------------------
-- Emote-Steuerung
---------------------------------------------------------------------
local state = {
	emoteIndex = nil,
	speedIndex = 2,
	elapsed = 0,
	realTime = 0,
	moveTime = 0,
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

	local pivots = {}
	for _, key in ipairs(JOINT_KEYS) do
		local motor = joints[key]
		if motor then
			state.saved[motor] = motor.C0
			if key == "R" or key == "L" then
				pivots[key] = armPivot(motor, motor.C0)
			else
				pivots[key] = motor.C0.Position
			end
		end
	end

	state.emoteIndex = index
	state.elapsed = 0
	state.realTime = 0
	state.moveTime = 0

	local emote = EMOTES[index]
	local ctx = { rootHeight = joints.rootHeight, hasElbows = joints.hasElbows }

	-- Stepped laeuft NACH dem Animator: Hier ueberschreiben wir die
	-- Standard-Animation der benutzten Gelenke und drehen deren C0.
	state.connection = RunService.Stepped:Connect(function(_, deltaTime)
		if player.Character ~= character or joints.humanoid.Health <= 0 then
			stopEmote()
			return
		end

		state.realTime = state.realTime + deltaTime
		state.elapsed = state.elapsed + deltaTime * SPEEDS[state.speedIndex]

		-- Liegen bleiben, bis man wirklich laeuft (0.15 s lang) oder springt
		if emote.standUpOnMove and state.realTime > 0.8 then
			local humanoid = joints.humanoid
			if humanoid.MoveDirection.Magnitude > 0.5 then
				state.moveTime = state.moveTime + deltaTime
			else
				state.moveTime = 0
			end
			if state.moveTime > 0.15 or humanoid.Jump then
				stopEmote()
				return
			end
		end

		local pose = emote.pose(state.elapsed, ctx)

		for _, key in ipairs(JOINT_KEYS) do
			local motor = joints[key]
			if motor and motor.Parent then
				local rotation = pose[key]
				local isUnusedElbow = (key == "RE" and pose.R ~= nil) or (key == "LE" and pose.L ~= nil)
				if rotation then
					motor.Transform = CFrame.new()
					if key == "Root" then
						motor.C0 = rotation * state.saved[motor]
					else
						motor.C0 = rotateAround(pivots[key], state.saved[motor], rotation)
					end
				elseif isUnusedElbow then
					-- Arm wird bewegt: Ellbogen gerade halten
					motor.Transform = CFrame.new()
					motor.C0 = state.saved[motor]
				else
					motor.C0 = state.saved[motor]
				end
			end
		end

		-- Handgelenke der bewegten Arme gerade halten
		for side, wrists in pairs(joints.wrists) do
			if pose[side] then
				for _, wrist in ipairs(wrists) do
					if wrist.Parent then
						wrist.Transform = CFrame.new()
					end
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
	bgTop = rgb(38, 22, 72),
	bgBottom = rgb(14, 16, 34),
	panel = rgb(255, 255, 255),
	text = rgb(255, 255, 255),
	muted = rgb(190, 185, 230),
	pink = rgb(255, 70, 190),
	purple = rgb(140, 80, 255),
	cyan = rgb(0, 210, 255),
	yellow = rgb(255, 210, 60),
	stopA = rgb(255, 60, 90),
	stopB = rgb(255, 120, 60),
}

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, COLORS.pink),
	ColorSequenceKeypoint.new(0.35, COLORS.purple),
	ColorSequenceKeypoint.new(0.7, COLORS.cyan),
	ColorSequenceKeypoint.new(1, COLORS.yellow),
})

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
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function gradient(sequence, rotation)
	return create("UIGradient", { Color = sequence, Rotation = rotation or 0 })
end

local function twoColors(a, b)
	return ColorSequence.new(a, b)
end

local function tween(obj, props, duration)
	TweenService:Create(obj, TweenInfo.new(duration or 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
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

-- Animierte Regenbogen-Raender
local spinningGradients = {}

-- Hauptfenster
local main = create("Frame", {
	Name = "Main",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 24, 0.5, 0),
	Size = UDim2.new(0, 320, 0, 438),
	BackgroundColor3 = COLORS.panel,
	BorderSizePixel = 0,
}, {
	corner(20),
	gradient(twoColors(COLORS.bgTop, COLORS.bgBottom), 90),
})
main.Parent = screenGui

local mainStroke = create("UIStroke", { Thickness = 3, Color = COLORS.panel })
local mainStrokeGradient = gradient(RAINBOW, 0)
mainStrokeGradient.Parent = mainStroke
mainStroke.Parent = main
table.insert(spinningGradients, mainStrokeGradient)

-- Titelleiste (zum Verschieben)
local titleBar = create("Frame", {
	Name = "TitleBar",
	Size = UDim2.new(1, 0, 0, 62),
	BackgroundTransparency = 1,
})
titleBar.Parent = main

local title = create("TextLabel", {
	Text = "✨ EMOTES & TÄNZE ✨",
	Font = Enum.Font.FredokaOne,
	TextSize = 22,
	TextColor3 = COLORS.text,
	TextXAlignment = Enum.TextXAlignment.Left,
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 18, 0, 8),
	Size = UDim2.new(1, -70, 0, 28),
}, { gradient(RAINBOW, 0) })
title.Parent = titleBar

local status = create("TextLabel", {
	Name = "Status",
	Text = "Tippe einen Emote an",
	Font = Enum.Font.GothamMedium,
	TextSize = 13,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 18, 0, 36),
	Size = UDim2.new(1, -70, 0, 18),
})
status.Parent = titleBar

local closeButton = create("TextButton", {
	Name = "Close",
	Text = "–",
	Font = Enum.Font.GothamBold,
	TextSize = 24,
	TextColor3 = COLORS.text,
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.85,
	AutoButtonColor = false,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.5, 0),
	Size = UDim2.new(0, 38, 0, 38),
}, { create("UICorner", { CornerRadius = UDim.new(1, 0) }) })
closeButton.Parent = titleBar

-- Reiter
local tabRow = create("Frame", {
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.92,
	Position = UDim2.new(0, 14, 0, 70),
	Size = UDim2.new(1, -28, 0, 38),
}, {
	corner(19),
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
tabRow.Parent = main

-- Emote-Karten
local grid = create("Frame", {
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 14, 0, 120),
	Size = UDim2.new(1, -28, 0, 212),
}, {
	create("UIGridLayout", {
		CellSize = UDim2.new(0.5, -5, 0, 64),
		CellPadding = UDim2.new(0, 10, 0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
grid.Parent = main

local selectedCategory = 1
local tabButtons = {}
local emoteCards = {}

for index, emote in ipairs(EMOTES) do
	local card = create("TextButton", {
		Name = emote.name,
		LayoutOrder = index,
		Text = "",
		BackgroundColor3 = COLORS.panel,
		AutoButtonColor = false,
		Visible = emote.category == selectedCategory,
	}, {
		corner(16),
		gradient(twoColors(emote.colors[1], emote.colors[2]), 25),
	})
	local cardStroke = stroke(COLORS.text, 3, 1)
	cardStroke.Parent = card
	local scale = create("UIScale", { Scale = 1 })
	scale.Parent = card

	local iconBubble = create("Frame", {
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.75,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.new(0, 46, 0, 46),
	}, { create("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	iconBubble.Parent = card

	local icon = create("TextLabel", {
		Text = emote.icon,
		TextSize = 28,
		Font = Enum.Font.GothamBold,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
	})
	icon.Parent = iconBubble

	local label = create("TextLabel", {
		Text = emote.name,
		Font = Enum.Font.GothamBlack,
		TextSize = 14,
		TextColor3 = COLORS.text,
		TextStrokeTransparency = 0.6,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 60, 0, 0),
		Size = UDim2.new(1, -64, 1, 0),
	})
	label.Parent = card

	card.Parent = grid
	emoteCards[index] = { card = card, stroke = cardStroke, scale = scale }

	track(card.Activated:Connect(function()
		if state.emoteIndex == index then
			stopEmote()
		else
			startEmote(index)
		end
	end))
end

local function pill(name, order, text, count, parent)
	local button = create("TextButton", {
		Name = name,
		LayoutOrder = order,
		Text = text,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = COLORS.text,
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Size = UDim2.new(1 / count, 0, 1, 0),
	}, {
		create("UICorner", { CornerRadius = UDim.new(1, 0) }),
		gradient(twoColors(COLORS.pink, COLORS.purple), 0),
	})
	button.Parent = parent
	return button
end

for index, label in ipairs(CATEGORIES) do
	local button = pill("Tab" .. index, index, label, #CATEGORIES, tabRow)
	tabButtons[index] = button
	track(button.Activated:Connect(function()
		selectedCategory = index
		for emoteIndex, entry in ipairs(emoteCards) do
			entry.card.Visible = EMOTES[emoteIndex].category == selectedCategory
		end
		onStateChanged()
	end))
end

-- Tempo
local speedLabel = create("TextLabel", {
	Text = "⚡ Tempo",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 18, 0, 342),
	Size = UDim2.new(0, 76, 0, 34),
})
speedLabel.Parent = main

local speedRow = create("Frame", {
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.92,
	Position = UDim2.new(0, 96, 0, 342),
	Size = UDim2.new(1, -110, 0, 34),
}, {
	corner(17),
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
speedRow.Parent = main

local speedButtons = {}
for index, label in ipairs(SPEED_LABELS) do
	local button = pill("Speed" .. index, index, label, #SPEED_LABELS, speedRow)
	button.TextSize = 13
	speedButtons[index] = button
	track(button.Activated:Connect(function()
		state.speedIndex = index
		onStateChanged()
	end))
end

-- Stopp-Button
local stopButton = create("TextButton", {
	Name = "Stop",
	Text = "⏹  STOPP",
	Font = Enum.Font.GothamBlack,
	TextSize = 17,
	TextColor3 = COLORS.text,
	BackgroundColor3 = COLORS.panel,
	AutoButtonColor = false,
	Position = UDim2.new(0, 14, 0, 388),
	Size = UDim2.new(1, -28, 0, 40),
}, {
	corner(14),
	gradient(twoColors(COLORS.stopA, COLORS.stopB), 0),
})
stopButton.Parent = main
track(stopButton.Activated:Connect(stopEmote))

-- Runder Button (eingeklapptes Menue) - antippen = oeffnen, ziehen = verschieben
local openButton = create("TextButton", {
	Name = "Open",
	Text = "💃",
	Font = Enum.Font.GothamBold,
	TextSize = 30,
	TextColor3 = COLORS.text,
	BackgroundColor3 = COLORS.panel,
	AutoButtonColor = false,
	Visible = false,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 24, 0.5, 0),
	Size = UDim2.new(0, 64, 0, 64),
}, {
	create("UICorner", { CornerRadius = UDim.new(1, 0) }),
})
local openGradient = gradient(RAINBOW, 45)
openGradient.Parent = openButton
table.insert(spinningGradients, openGradient)
local openStroke = stroke(COLORS.text, 3, 0.3)
openStroke.Parent = openButton
openButton.Parent = screenGui

local function openMenu()
	main.Position = openButton.Position
	openButton.Visible = false
	main.Visible = true
end

track(closeButton.Activated:Connect(function()
	openButton.Position = main.Position
	main.Visible = false
	openButton.Visible = true
end))

-- Anzeige aktualisieren (aktiver Emote, Reiter, Tempo, Status)
onStateChanged = function()
	for index, entry in ipairs(emoteCards) do
		local active = state.emoteIndex == index
		entry.stroke.Transparency = active and 0 or 1
		tween(entry.scale, { Scale = active and 1.05 or 1 })
	end
	for index, button in ipairs(tabButtons) do
		tween(button, { BackgroundTransparency = (selectedCategory == index) and 0 or 1 })
	end
	for index, button in ipairs(speedButtons) do
		tween(button, { BackgroundTransparency = (state.speedIndex == index) and 0 or 1 })
	end
	if state.emoteIndex then
		local emote = EMOTES[state.emoteIndex]
		status.Text = "▶ Läuft: " .. emote.icon .. " " .. emote.name
		status.TextColor3 = COLORS.yellow
		openButton.Text = emote.icon
	else
		status.Text = "Tippe einen Emote an"
		status.TextColor3 = COLORS.muted
		openButton.Text = "💃"
	end
end
onStateChanged()

-- Regenbogen-Raender langsam drehen
track(RunService.RenderStepped:Connect(function(deltaTime)
	for _, g in ipairs(spinningGradients) do
		g.Rotation = (g.Rotation + deltaTime * 60) % 360
	end
end))

---------------------------------------------------------------------
-- Verschieben mit Finger oder Maus
-- (Menue ueber die Titelleiste, eingeklappter Button direkt)
---------------------------------------------------------------------
local function makeDraggable(handle, target, onTap)
	local dragging = false
	local moved = false
	local dragStart = nil
	local startPosition = nil
	local dragInput = nil

	track(handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			moved = false
			dragStart = input.Position
			startPosition = target.Position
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
			if abs(delta.X) + abs(delta.Y) > 6 then
				moved = true
			end
			if moved then
				target.Position = UDim2.new(
					startPosition.X.Scale, startPosition.X.Offset + delta.X,
					startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
				)
			end
		end
	end))

	track(UserInputService.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
			dragInput = nil
			if not moved and onTap then
				onTap()
			end
		end
	end))
end

makeDraggable(titleBar, main, nil)
makeDraggable(openButton, openButton, openMenu)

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
