--[[
	Emote & Dance Menu  (LocalScript fuer Executor, z. B. Delta auf dem iPad)

	- Menue im Hacker-Stil (Matrix-Hintergrund) mit drei Reitern:
	  Emotes, Taenze, Spezial
	- Gemuetliches Tempo (einstellbar: 0.5x, 1x, 1.5x)
	- Reiter "FUER ALLE": echte Roblox-Animationen (Tanz 1-3, Winken,
	  Zeigen, Jubeln, Lachen) und die Emotes aus deinem Avatar.
	  Die sehen ALLE Spieler. Alles andere sieht nur man selbst,
	  weil Roblox Gelenk-Bewegungen nicht an andere Spieler sendet.
	- Spezial: "Umfallen" (fuer alle sichtbar) - du faellst nach hinten um und bleibst liegen,
	  bis du laeufst, springst oder auf Stopp drueckst
	- Unterstuetzt R6 und R15 automatisch
	- Fuer PC, Handy und iPad: Groesse passt sich automatisch an,
	  Maus und Touch, Menue und eingeklappter Button verschiebbar,
	  am PC blendet die rechte Shift-Taste das Menue ein/aus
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

-- Koerper zur Seite kippen, Drehpunkt ist die Aussenkante des Fusses,
-- der am Boden bleibt (so steckt nichts im Boden)
local function tiltOnFoot(angle, ctx)
	local side = angle >= 0 and -1 or 1
	local pivot = CFrame.new(side, -ctx.rootHeight, 0)
	return pivot * CFrame.Angles(0, 0, angle) * pivot:Inverse()
end

local EMOTES = {
	-------------------------------------------------------------- Emotes
	{
		category = 1, name = "Winken",
		pose = function(t)
			return {
				R = A(rad(10), 0, rad(150) + sin(t * 1.8 * TAU) * rad(22)),
				Neck = A(0, 0, rad(-6)),
			}
		end,
	},
	{
		category = 1, name = "Boxen",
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
		category = 1, name = "Klatschen",
		pose = function(t)
			local inward = rad(18) + sin(t * 2 * TAU) * rad(18)
			return {
				R = A(0, inward, 0) * A(rad(80)),
				L = A(0, -inward, 0) * A(rad(80)),
			}
		end,
	},
	{
		category = 1, name = "Trommeln",
		pose = function(t)
			return {
				R = A(rad(50) + sin(t * 2.5 * TAU) * rad(25)),
				L = A(rad(50) + sin(t * 2.5 * TAU + math.pi) * rad(25)),
			}
		end,
	},
	{
		category = 1, name = "Jubeln",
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
		category = 1, name = "Windmühle",
		pose = function(t)
			return { R = A(t * 1 * TAU) }
		end,
	},

	-------------------------------------------------------------- Taenze
	{
		category = 2, name = "Hüft-Swing",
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
		category = 2, name = "Disco",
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
		category = 2, name = "Roboter",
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
		category = 2, name = "Hampelmann",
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
		category = 2, name = "Schwimmer",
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
		category = 2, name = "Luftgitarre",
		pose = function(t)
			-- Nur die rechte Hand schlaegt schnell die Saiten an (wie bei einem Song)
			return {
				R = A(0, rad(30), 0) * A(rad(40) + sin(t * 4.5 * TAU) * rad(18)),
			}
		end,
	},

	-------------------------------------------------------------- Neue Taenze
	{
		category = 2, name = "Floss",
		pose = function(t)
			local s = sin(t * 1.1 * TAU)
			local c = math.cos(t * 1.1 * TAU)
			return {
				R = A(c * rad(25), 0, s * rad(35)),
				L = A(-c * rad(25), 0, s * rad(35)),
				Root = CFrame.new(-s * 0.2, 0, 0) * A(0, 0, -s * rad(5)),
			}
		end,
	},
	{
		category = 2, name = "Dab",
		pose = function(t)
			if math.floor(t / 1.4) % 2 == 0 then
				return {
					R = A(rad(15), 0, rad(135)),
					L = A(0, -rad(65), 0) * A(rad(105)),
					LE = A(rad(75)),
					Neck = A(-rad(35), rad(20), 0),
					Root = A(0, 0, rad(-5)),
				}
			end
			return {
				L = A(rad(15), 0, -rad(135)),
				R = A(0, rad(65), 0) * A(rad(105)),
				RE = A(rad(75)),
				Neck = A(-rad(35), -rad(20), 0),
				Root = A(0, 0, rad(5)),
			}
		end,
	},
	{
		category = 2, name = "Macarena",
		pose = function(t)
			local forward = A(rad(90))
			local crossR = A(0, rad(60), 0) * A(rad(90))
			local crossL = A(0, -rad(60), 0) * A(rad(90))
			local headR = A(rad(155), 0, rad(25))
			local headL = A(rad(155), 0, -rad(25))
			local hipR = A(0, 0, rad(30))
			local hipL = A(0, 0, -rad(30))
			local steps = {
				{ R = forward, L = A(0) },
				{ R = forward, L = forward },
				{ R = crossR, L = forward, RE = A(rad(70)) },
				{ R = crossR, L = crossL, RE = A(rad(70)), LE = A(rad(70)) },
				{ R = headR, L = crossL, RE = A(rad(110)), LE = A(rad(70)) },
				{ R = headR, L = headL, RE = A(rad(110)), LE = A(rad(110)) },
				{ R = hipR, L = headL, RE = A(rad(60)), LE = A(rad(110)) },
				{ R = hipR, L = hipL, RE = A(rad(60)), LE = A(rad(60)) },
			}
			local index = math.floor(t * 1.8) % #steps + 1
			local pose = {}
			for key, value in pairs(steps[index]) do
				pose[key] = value
			end
			if index == #steps then
				pose.Root = A(0, 0, sin(t * 3 * TAU) * rad(6))
			end
			return pose
		end,
	},
	{
		category = 2, name = "Hühnertanz",
		pose = function(t)
			local flap = wave01(t, 1.6)
			local peck = wave01(t, 1.6, math.pi / 2)
			return {
				R = A(0, 0, rad(20) + flap * rad(35)),
				L = A(0, 0, -(rad(20) + flap * rad(35))),
				RE = A(rad(110)),
				LE = A(rad(110)),
				Neck = A(-(rad(5) + peck * rad(20))),
				Root = A(-rad(8) * peck),
			}
		end,
	},
	{
		category = 2, name = "Rave",
		pose = function(t)
			local beat = abs(sin(t * 2 * TAU))
			return {
				R = A(rad(20), 0, rad(110) + wave01(t, 1) * rad(50)),
				L = A(rad(20), 0, -(rad(110) + wave01(t, 1, math.pi) * rad(50))),
				Neck = A(-beat * rad(15)),
				Root = CFrame.new(0, beat * 0.12, 0),
			}
		end,
	},
	{
		category = 2, name = "Pinguin",
		pose = function(t)
			local s = sin(t * 0.9 * TAU)
			return {
				R = A(0, 0, rad(15) + abs(s) * rad(10)),
				L = A(0, 0, -(rad(15) + abs(s) * rad(10))),
				RH = A(max(0, -s) * rad(10)),
				LH = A(max(0, s) * rad(10)),
				Root = A(0, 0, s * rad(10)),
				Neck = A(0, 0, -s * rad(5)),
			}
		end,
	},
	{
		category = 2, name = "Hula",
		pose = function(t)
			local s = sin(t * 0.8 * TAU)
			local c = math.cos(t * 0.8 * TAU)
			return {
				Root = CFrame.new(c * 0.18, 0, s * 0.18) * A(s * rad(4), 0, c * rad(5)),
				R = A(rad(10), 0, rad(75) + sin(t * 0.8 * TAU) * rad(15)),
				L = A(rad(10), 0, -(rad(75) + sin(t * 0.8 * TAU + math.pi) * rad(15))),
			}
		end,
	},
	{
		category = 2, name = "Rudern",
		pose = function(t)
			local k = wave01(t, 0.8)
			return {
				R = A(lerp(rad(80), rad(40), k)),
				L = A(lerp(rad(80), rad(40), k)),
				RE = A(lerp(rad(5), rad(100), k)),
				LE = A(lerp(rad(5), rad(100), k)),
				Root = A(lerp(rad(-15), rad(10), k)),
			}
		end,
	},
	{
		category = 2, name = "Zombie",
		pose = function(t)
			local s = sin(t * 0.7 * TAU)
			return {
				R = A(rad(88) + sin(t * 1.4 * TAU) * rad(5)),
				L = A(rad(88) + sin(t * 1.4 * TAU + 1) * rad(5)),
				RH = A(max(0, s) * rad(15)),
				LH = A(max(0, -s) * rad(15)),
				Neck = A(-rad(10), 0, rad(20)),
				Root = CFrame.new(s * 0.15, 0, 0) * A(0, s * rad(8), s * rad(5)),
			}
		end,
	},
	{
		category = 2, name = "Twist",
		pose = function(t)
			local s = sin(t * 1.2 * TAU)
			return {
				Root = A(0, s * rad(25), 0),
				R = A(0, -s * rad(30), 0) * A(rad(50)),
				L = A(0, -s * rad(30), 0) * A(rad(50)),
				RE = A(rad(70)),
				LE = A(rad(70)),
				RH = A(0, -s * rad(25), 0),
				LH = A(0, -s * rad(25), 0),
			}
		end,
	},
	{
		category = 2, name = "Shuffle",
		pose = function(t)
			local s = sin(t * 1.2 * TAU)
			return {
				R = A(s * rad(35)),
				L = A(-s * rad(35)),
				RE = A(rad(60)),
				LE = A(rad(60)),
				RH = A(max(0, -s) * rad(35)),
				LH = A(max(0, s) * rad(35)),
				RK = A(-max(0, -s) * rad(50)),
				LK = A(-max(0, s) * rad(50)),
				Root = CFrame.new(0, abs(s) * 0.15, 0),
			}
		end,
	},
	{
		category = 2, name = "Cheerleader",
		pose = function(t)
			local poses = {
				{ R = A(0, 0, rad(145)), L = A(0, 0, -rad(145)) },
				{ R = A(0, 0, rad(90)), L = A(0, 0, -rad(90)) },
				{ R = A(0, 0, rad(35)), L = A(0, 0, -rad(35)) },
				{ R = A(rad(170)), L = A(rad(170)) },
			}
			local beat = t * 2
			local p = poses[math.floor(beat) % #poses + 1]
			local jump = max(0, 1 - (beat % 1) * 3) * 0.25
			return { R = p.R, L = p.L, Root = CFrame.new(0, jump, 0) }
		end,
	},
	{
		category = 2, name = "Welle",
		pose = function(t)
			local w = t * 0.7 * TAU
			return {
				R = A(0, 0, rad(90) + sin(w) * rad(18)),
				L = A(0, 0, -(rad(90) - sin(w - 0.8) * rad(18))),
				RE = A(rad(15) + sin(w - 0.6) * rad(15)),
				LE = A(rad(15) + sin(w - 1.4) * rad(15)),
				Root = CFrame.new(sin(w - 0.4) * 0.1, 0, 0),
				Neck = A(0, 0, sin(w - 0.4) * rad(8)),
			}
		end,
	},
	{
		category = 2, name = "Lasso",
		pose = function(t)
			return {
				R = A(0, t * 0.9 * TAU, 0) * A(0, 0, rad(150)),
				L = A(0, 0, -rad(25)),
				Neck = A(rad(10)),
				Root = CFrame.new(0, abs(sin(t * 1.8 * TAU)) * 0.12, 0),
			}
		end,
	},
	{
		category = 2, name = "Karate",
		pose = function(t)
			local guardR = A(0, rad(30), 0) * A(rad(60))
			local guardL = A(0, -rad(30), 0) * A(rad(60))
			local poses = {
				{ R = A(rad(90)), L = guardL, LE = A(rad(90)), Root = A(0, rad(15), 0) },
				{ R = guardR, L = A(rad(90)), RE = A(rad(90)), Root = A(0, -rad(15), 0) },
				{ R = guardR, L = guardL, RE = A(rad(90)), LE = A(rad(90)), RH = A(rad(80)), Root = CFrame.new(0, 0.1, 0) * A(rad(8)) },
				{ R = guardR, L = guardL, RE = A(rad(90)), LE = A(rad(90)) },
			}
			local p = poses[math.floor(t * 1.4) % #poses + 1]
			local pose = {}
			for key, value in pairs(p) do
				pose[key] = value
			end
			return pose
		end,
	},
	{
		category = 2, name = "Gewichtheber",
		pose = function(t)
			local k = wave01(t, 0.5)
			return {
				R = A(lerp(rad(60), rad(170), k)),
				L = A(lerp(rad(60), rad(170), k)),
				RE = A(lerp(rad(110), 0, k)),
				LE = A(lerp(rad(110), 0, k)),
				RH = A(rad(10) * (1 - k)),
				LH = A(rad(10) * (1 - k)),
				RK = A(-rad(20) * (1 - k)),
				LK = A(-rad(20) * (1 - k)),
			}
		end,
	},
	{
		category = 2, name = "Beinkick",
		pose = function(t)
			local kR = max(0, sin(t * 0.8 * TAU)) ^ 2
			local kL = max(0, sin(t * 0.8 * TAU + math.pi)) ^ 2
			return {
				RH = A(rad(75) * kR),
				LH = A(rad(75) * kL),
				R = A(0, 0, rad(35)),
				L = A(0, 0, -rad(35)),
				RE = A(rad(60)),
				LE = A(rad(60)),
				Root = A(rad(6) * (kR + kL)),
			}
		end,
	},
	{
		category = 2, name = "Stepptanz",
		pose = function(t)
			local s = sin(t * 1.6 * TAU)
			return {
				RH = A(max(0, s) * rad(20)),
				RK = A(-max(0, s) * rad(35)),
				LH = A(max(0, -s) * rad(20)),
				LK = A(-max(0, -s) * rad(35)),
				R = A(-s * rad(15)),
				L = A(s * rad(15)),
				Root = CFrame.new(0, abs(s) * 0.06, 0),
			}
		end,
	},

	-------------------------------------------------------------- Spezial
	{
		category = 3, name = "Umfallen",
		standUpOnMove = true,
		-- Der ganze Koerper wird hingelegt: das sehen ALLE Spieler.
		-- Arme am Koerper, Beine gerade, nichts wackelt.
		physicsLie = true,
		pose = function()
			return {
				R = A(0, 0, 0),
				L = A(0, 0, 0),
				RH = A(0, 0, 0),
				LH = A(0, 0, 0),
				Neck = A(0, 0, 0),
			}
		end,
	},

	-------------------------------------------------------------- Fuer alle sichtbar
	-- Echte Roblox-Animationen, die jeder Charakter im "Animate"-Script
	-- mitbringt (dieselben wie /e dance usw.). Die sehen alle Spieler.
	-- Luftgitarre als Tool: du siehst deine Luftgitarre (TAENZE),
	-- die anderen sehen den Schlag-Arm von Roblox
	{ category = 4, id = "Alle-Luftgitarre", name = "Luftgitarre (Tool)", giveTool = true },
	{ category = 4, id = "Alle-Tanz1", name = "Tanz 1", builtin = "dance", loop = true },
	{ category = 4, id = "Alle-Tanz2", name = "Tanz 2", builtin = "dance2", loop = true },
	{ category = 4, id = "Alle-Tanz3", name = "Tanz 3", builtin = "dance3", loop = true },
	{ category = 4, id = "Alle-Winken", name = "Winken 2", builtin = "wave", loop = true },
	{ category = 4, id = "Alle-Zeigen", name = "Zeigen", builtin = "point", loop = true },
	{ category = 4, id = "Alle-Jubeln", name = "Jubeln 2", builtin = "cheer", loop = true },
	{ category = 4, id = "Alle-Lachen", name = "Lachen", builtin = "laugh", loop = true },

	-- Neue Emotes fuer alle: Roblox-Animationen (aus dem Animate-Script)
	-- + Bewegung des ganzen Koerpers. Beides sehen alle Spieler.
	-- body(t, ctx) liefert die Lage des Koerpers relativ zum Stehen.
	{ category = 4, id = "Alle-Zeitlupe", name = "Zeitlupen-Tanz", builtin = "dance", loop = true, speed = 0.35 },
	{ category = 4, id = "Alle-Turbo", name = "Turbo-Tanz", builtin = "dance3", loop = true, speed = 2.5 },
	{
		category = 4, id = "Alle-Drehtanz", name = "Disco-Drehung", builtin = "dance2", loop = true,
		body = function(t)
			return CFrame.Angles(0, t * 0.6 * TAU, 0)
		end,
	},
	{
		category = 4, id = "Alle-Kreisel", name = "Kreisel", builtin = "idle", loop = true,
		body = function(t)
			return CFrame.Angles(0, t * 2 * TAU, 0)
		end,
	},
	{
		category = 4, id = "Alle-Wackeltanz", name = "Wackel-Tanz", builtin = "dance2", loop = true,
		body = function(t, ctx)
			return tiltOnFoot(sin(t * 1.2 * TAU) * rad(15), ctx)
		end,
	},
	{
		category = 4, id = "Alle-Schieftanz", name = "Schief-Tanz", builtin = "dance", loop = true,
		body = function(_, ctx)
			return tiltOnFoot(rad(25), ctx)
		end,
	},
	{
		category = 4, id = "Alle-Kopfstand", name = "Kopfstand-Tanz", builtin = "dance3", loop = true,
		body = function(_, ctx)
			return CFrame.new(0, 2 - ctx.rootHeight, 0) * CFrame.Angles(math.pi, 0, 0)
		end,
	},
	{
		category = 4, id = "Alle-Salto", name = "Salto", builtin = { "jump", "fall" }, loop = true,
		body = function(t)
			return CFrame.new(0, 1.5, 0) * CFrame.Angles(-t * 1.2 * TAU, 0, 0)
		end,
	},
	{
		category = 4, id = "Alle-Hüpfen", name = "Hüpfen", builtin = { "jump", "fall" }, loop = true,
		body = function(t)
			return CFrame.new(0, abs(sin(t * 1.5 * math.pi)) * 1.5, 0)
		end,
	},
	{
		category = 4, id = "Alle-Jubelsprung", name = "Jubel-Sprünge", builtin = "cheer", loop = true,
		body = function(t)
			return CFrame.new(0, abs(sin(t * 1.2 * math.pi)) * 1.2, 0)
		end,
	},
	{
		category = 4, id = "Alle-Schweben", name = "Schweben", builtin = { "swimidle", "idle" }, loop = true,
		body = function(t)
			return CFrame.new(0, 1.5 + sin(t * 0.5 * TAU) * 0.5, 0)
		end,
	},
	{
		category = 4, id = "Alle-Schwimmen", name = "Schwimmen", builtin = { "swim", "walk" }, loop = true,
		body = function(t, ctx)
			return CFrame.new(0, 1.5 - ctx.rootHeight + sin(t * 0.5 * TAU) * 0.2, 0) * CFrame.Angles(-rad(90), 0, 0)
		end,
	},
	{
		category = 4, id = "Alle-Bodenlachen", name = "Am Boden lachen", builtin = "laugh", loop = true,
		body = function(t, ctx)
			return CFrame.new(0, 0.55 - ctx.rootHeight, 0)
				* CFrame.Angles(rad(90), 0, 0)
				* CFrame.Angles(0, sin(t * 2 * TAU) * rad(12), 0)
		end,
	},
	{
		category = 4, id = "Alle-Radar", name = "Radar", builtin = "point", loop = true,
		body = function(t)
			return CFrame.Angles(0, sin(t * 0.4 * TAU) * rad(70), 0)
		end,
	},
	{
		category = 4, id = "Alle-Winkparty", name = "Wink-Party", builtin = "wave", loop = true,
		body = function(t)
			return CFrame.Angles(0, t * 0.5 * TAU, 0)
		end,
	},
	{ category = 4, id = "Alle-Rennen", name = "Rennen (Stelle)", builtin = "run", loop = true },
	{ category = 4, id = "Alle-Turborennen", name = "Turbo-Rennen", builtin = "run", loop = true, speed = 2.5 },
	{
		category = 4, id = "Alle-Moonwalk", name = "Moonwalk", builtin = "walk", loop = true, speed = -1,
		body = function(t)
			-- gleitet langsam rueckwaerts, nach 3 Studs wieder von vorne
			return CFrame.new(0, 0, (t * 0.8) % 3)
		end,
	},
	{ category = 4, id = "Alle-Luftsitzen", name = "Luft-Sitzen", builtin = "sit", loop = true },
	{ category = 4, id = "Alle-Klettern", name = "Luft-Klettern", builtin = "climb", loop = true },
	{ category = 4, id = "Alle-Panik", name = "Panik", builtin = "fall", loop = true },
	{
		category = 4, id = "Alle-Hubschrauber", name = "Hubschrauber", builtin = "cheer", loop = true,
		body = function(t)
			return CFrame.new(0, 1 + sin(t * 0.5 * TAU) * 0.4, 0) * CFrame.Angles(0, t * 1.5 * TAU, 0)
		end,
	},
	{
		-- Wurm: liegt auf dem Bauch und wellt sich vor und zurueck
		category = 4, id = "Alle-Wurm", name = "Wurm", builtin = { "swimidle", "idle" }, loop = true,
		body = function(t, ctx)
			local wave = sin(t * 1.4 * TAU)
			return CFrame.new(0, 0.55 - ctx.rootHeight + abs(wave) * 0.7, -sin(t * 0.2 * TAU) * 2)
				* CFrame.Angles(-rad(90) + wave * rad(14), 0, 0)
		end,
	},
	{
		-- Robbe: liegt auf dem Bauch, Oberkoerper hoch, klatscht und wippt
		category = 4, id = "Alle-Robbe", name = "Robbe", builtin = "cheer", loop = true,
		body = function(t, ctx)
			local bob = abs(sin(t * 1.6 * math.pi))
			return CFrame.new(0, 2.2 - ctx.rootHeight + bob * 0.25, 0)
				* CFrame.Angles(-rad(55) + bob * rad(6), 0, 0)
		end,
	},
	-- Dazu kommen automatisch die Emotes aus deinem eigenen Avatar (R15)
}

-- Nur noch zwei Reiter: alles, was alle sehen, kommt mit unter
-- EMOTES und TAENZE (zuerst die, die alle sehen)
local VISIBLE_DANCES = {
	["Alle-Tanz1"] = true, ["Alle-Tanz2"] = true, ["Alle-Tanz3"] = true,
	["Alle-Zeitlupe"] = true, ["Alle-Turbo"] = true, ["Alle-Drehtanz"] = true,
	["Alle-Wackeltanz"] = true, ["Alle-Schieftanz"] = true, ["Alle-Kopfstand"] = true,
	["Alle-Moonwalk"] = true, ["Alle-Wurm"] = true,
}

local function isVisibleEmote(emote)
	return emote.builtin ~= nil or emote.emoteName ~= nil or emote.physicsLie == true or emote.giveTool == true
end

for _, emote in ipairs(EMOTES) do
	if emote.category == 3 then
		emote.category = 1
	elseif emote.category == 4 then
		emote.category = VISIBLE_DANCES[emote.id] and 2 or 1
	end
end
do
	local sorted = {}
	for pass = 1, 2 do
		for _, emote in ipairs(EMOTES) do
			if (pass == 1) == isVisibleEmote(emote) then
				table.insert(sorted, emote)
			end
		end
	end
	for i, emote in ipairs(sorted) do
		EMOTES[i] = emote
	end
end

local CATEGORIES = { "EMOTES", "TÄNZE" }
local VISIBLE_CATEGORY = 1
local SPEEDS = { 0.5, 1, 1.5 }
local SPEED_LABELS = { "0.5x", "1x", "1.5x" }
local JOINT_KEYS = { "R", "L", "RE", "LE", "RH", "LH", "RK", "LK", "Neck", "Root" }
-- Arme und Beine drehen um ihre eigene Mittelachse
local AXIS_PIVOT = { R = true, L = true, RH = true, LH = true }
-- Ellbogen/Knie werden gerade gehalten, wenn nur Arm/Bein bewegt wird
local PARENT_OF = { RE = "R", LE = "L", RK = "RH", LK = "LH" }

---------------------------------------------------------------------
-- Gelenke finden (R6 oder R15)
---------------------------------------------------------------------
-- Welcher Koerperteil haengt an welchem Gelenk (fuer die Suche)
local LIMB_OF = {
	["Right Shoulder"] = "Right Arm", ["Left Shoulder"] = "Left Arm",
	["Right Hip"] = "Right Leg", ["Left Hip"] = "Left Leg",
	["Neck"] = "Head", ["RootJoint"] = "Torso",
	RightShoulder = "RightUpperArm", LeftShoulder = "LeftUpperArm",
	RightElbow = "RightLowerArm", LeftElbow = "LeftLowerArm",
	RightWrist = "RightHand", LeftWrist = "LeftHand",
	RightHip = "RightUpperLeg", LeftHip = "LeftUpperLeg",
	RightKnee = "RightLowerLeg", LeftKnee = "LeftLowerLeg",
	Root = "LowerTorso",
}

-- Neue Roblox-Gelenke (AnimationConstraint) so verpacken, dass sie sich
-- wie die alten (Motor6D) bedienen lassen: C0 = Attachment0, C1 = Attachment1.
local function wrapConstraint(constraint)
	local att0, att1 = constraint.Attachment0, constraint.Attachment1
	if not att0 or not att1 then
		return nil
	end
	local baseC0 = att0.CFrame
	local posed = nil
	local proxy = {}
	return setmetatable(proxy, {
		__index = function(_, key)
			if key == "C0" then
				return posed or baseC0
			elseif key == "C1" then
				return att1.CFrame
			elseif key == "Transform" then
				return constraint.Transform
			elseif key == "Parent" then
				return constraint.Parent
			end
			return nil
		end,
		__newindex = function(_, key, value)
			if key == "C0" then
				if value == baseC0 then
					posed = nil
				else
					posed = value
					constraint.Transform = baseC0:Inverse() * value
				end
			elseif key == "Transform" then
				if not posed then
					constraint.Transform = value
				end
			end
		end,
	})
end

local function findMotor(character, partName, motorName)
	local part = character:FindFirstChild(partName)
	local motor = part and part:FindFirstChild(motorName)
	if motor and motor:IsA("Motor6D") then
		return motor
	end
	-- Manche Spiele haengen die Gelenke woanders hin: ueberall suchen
	local descendants = character:GetDescendants()
	for _, child in ipairs(descendants) do
		if child.Name == motorName and child:IsA("Motor6D") then
			return child
		end
	end
	-- Neue Roblox-Gelenke: am Namen oder am angehaengten Koerperteil erkennen
	local limb = LIMB_OF[motorName]
	for _, child in ipairs(descendants) do
		if child:IsA("AnimationConstraint") then
			local att1 = child.Attachment1
			local attachedTo = att1 and att1.Parent and att1.Parent.Name
			if child.Name == motorName or (limb and attachedTo == limb) then
				local wrapped = wrapConstraint(child)
				if wrapped then
					return wrapped
				end
			end
		end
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

	-- R15 erkennt man am Koerper, nicht nur an der Einstellung
	local isR15 = humanoid.RigType == Enum.HumanoidRigType.R15
	if character:FindFirstChild("UpperTorso") then
		isR15 = true
	elseif character:FindFirstChild("Torso") then
		isR15 = false
	end
	if isR15 then
		joints.R = findMotor(character, "RightUpperArm", "RightShoulder")
		joints.L = findMotor(character, "LeftUpperArm", "LeftShoulder")
		joints.RE = findMotor(character, "RightLowerArm", "RightElbow")
		joints.LE = findMotor(character, "LeftLowerArm", "LeftElbow")
		joints.Neck = findMotor(character, "Head", "Neck")
		joints.Root = findMotor(character, "LowerTorso", "Root")
		joints.RH = findMotor(character, "RightUpperLeg", "RightHip")
		joints.LH = findMotor(character, "LeftUpperLeg", "LeftHip")
		joints.RK = findMotor(character, "RightLowerLeg", "RightKnee")
		joints.LK = findMotor(character, "LeftLowerLeg", "LeftKnee")
		local rightWrist = findMotor(character, "RightHand", "RightWrist")
		local leftWrist = findMotor(character, "LeftHand", "LeftWrist")
		if rightWrist then
			table.insert(joints.wrists.R, rightWrist)
		end
		if leftWrist then
			table.insert(joints.wrists.L, leftWrist)
		end
		joints.rootHeight = humanoid.HipHeight + rootPart.Size.Y / 2
		if joints.rootHeight < 1.5 then
			joints.rootHeight = 3
		end
	else
		joints.R = findMotor(character, "Torso", "Right Shoulder")
		joints.L = findMotor(character, "Torso", "Left Shoulder")
		joints.Neck = findMotor(character, "Torso", "Neck")
		joints.Root = findMotor(character, "HumanoidRootPart", "RootJoint")
		joints.RH = findMotor(character, "Torso", "Right Hip")
		joints.LH = findMotor(character, "Torso", "Left Hip")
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

-- Arme und Beine drehen sich um die Mitte ihres oberen Endes (nicht um
-- die Innenkante), damit sie beim Hochheben nicht in Kopf oder Koerper
-- hineinschwenken.
local function limbPivot(motor, originalC0)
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
	track = nil,  -- laufende Roblox-Animation (fuer alle sichtbar)
	trackStopped = nil,
	usedPlayEmote = false,
	replay = nil,
	emoteTrack = nil,   -- Track, den das Animate-Script zurueckgibt
	needReplay = false,
	lastReplay = 0,
	lie = nil,          -- Daten zum Hinlegen (Umfallen)
	message = nil,      -- Fehlermeldung (rot)
	info = nil,         -- Hinweis (gruen)
	guitarTool = nil,   -- das Tool "Luftgitarre"
	guitarGiven = false,
	toolActive = false, -- Luftgitarre laeuft gerade ueber das Tool
	slashConnection = nil,
}

local onStateChanged = function() end
local refreshOwnedEmotes = function() end

-- Roblox-Emotes, die ueber das Animate-Script laufen, beenden
local function stopActionTracks()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	for _, playing in ipairs(animator:GetPlayingAnimationTracks()) do
		if playing.Priority == Enum.AnimationPriority.Action then
			playing:Stop(0.2)
		end
	end
end

local function stopEmote()
	if state.connection then
		state.connection:Disconnect()
		state.connection = nil
	end
	if state.trackStopped then
		state.trackStopped:Disconnect()
		state.trackStopped = nil
	end
	if state.track then
		local playing = state.track
		state.track = nil
		pcall(function()
			playing:Stop(0.2)
		end)
	end
	if state.emoteTrack then
		local playing = state.emoteTrack
		state.emoteTrack = nil
		pcall(function()
			playing:Stop(0.2)
		end)
	end
	if state.usedPlayEmote then
		state.usedPlayEmote = false
		pcall(stopActionTracks)
	end
	state.needReplay = false
	state.replay = nil
	if state.lie then
		-- Wieder aufstehen
		local lie = state.lie
		state.lie = nil
		pcall(function()
			lie.humanoid.PlatformStand = false
			if lie.root.Parent then
				local position = lie.root.Position
				lie.root.CFrame = CFrame.new(Vector3.new(position.X, lie.standY, position.Z)) * lie.facing
				lie.root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
				lie.root.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
			end
			lie.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end)
		if lie.animate then
			pcall(function()
				lie.animate.Disabled = false
			end)
		end
	end
	for motor, c0 in pairs(state.saved) do
		if motor.Parent then
			motor.C0 = c0
			motor.Transform = CFrame.new()
		end
	end
	state.saved = {}
	state.emoteIndex = nil
	if state.slashConnection then
		state.slashConnection:Disconnect()
		state.slashConnection = nil
	end
	-- Lief die Gitarre ueber das Tool (z.B. STOPP gedrueckt): Tool weglegen
	if state.toolActive then
		state.toolActive = false
		local tool = state.guitarTool
		local backpack = player:FindFirstChildOfClass("Backpack")
		if tool and backpack and player.Character and tool.Parent == player.Character then
			pcall(function()
				tool.Parent = backpack
			end)
		end
	end
	onStateChanged()
end

-- Eingebaute Roblox-Animation im Charakter suchen.
-- Gibt (Animation, Animate-Script, Fehlergrund) zurueck.
local function findBuiltinAnimation(character, name)
	local animate = character:FindFirstChild("Animate")
	if not animate then
		-- Manche Spiele benennen das Script um: eins mit passendem Inhalt suchen
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("LuaSourceContainer") and child:FindFirstChild(name) then
				animate = child
				break
			end
		end
	end
	if not animate then
		return nil, nil, "Animate-Script fehlt"
	end
	local folder = animate:FindFirstChild(name)
	if folder then
		local animation = folder:FindFirstChildWhichIsA("Animation", true)
		if animation then
			return animation, animate, nil
		end
	end
	return nil, animate, "'" .. name .. "' fehlt im Animate-Script"
end

-- Fuer die Fehlersuche: Inhalt des Animate-Scripts in die Konsole schreiben
local function printDiagnosis(character, reason)
	local names = {}
	local animate = character:FindFirstChild("Animate")
	if animate then
		for _, child in ipairs(animate:GetChildren()) do
			table.insert(names, child.Name .. " (" .. child.ClassName .. ")")
		end
	end
	print("[Emote Menu] Problem: " .. reason)
	print("[Emote Menu] Animate vorhanden: " .. tostring(animate ~= nil))
	print("[Emote Menu] Inhalt: " .. (#names > 0 and table.concat(names, ", ") or "-"))
end

-- Animation laden: ueber den Animator, sonst ueber den Humanoid
local function loadTrack(humanoid, animation)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	local ok, loaded = pcall(function()
		if animator then
			return animator:LoadAnimation(animation)
		end
		return humanoid:LoadAnimation(animation)
	end)
	if ok then
		return loaded
	end
	return nil
end

-- Fuer alle sichtbar: echte Roblox-Animation abspielen
local function startVisible(index)
	stopEmote()
	state.message = nil
	state.info = nil

	local emote = EMOTES[index]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	if emote.builtin then
		local names = type(emote.builtin) == "table" and emote.builtin or { emote.builtin }
		local animation, animate, reason
		for _, name in ipairs(names) do
			local found, foundAnimate, foundReason = findBuiltinAnimation(character, name)
			animate = animate or foundAnimate
			reason = reason or foundReason
			if found then
				animation, reason = found, nil
				break
			end
		end
		local builtinName = names[1]
		local started = false

		-- Weg 1: Animation aus dem Animate-Script direkt abspielen
		if animation then
			local loaded = loadTrack(humanoid, animation)
			if loaded then
				loaded.Priority = Enum.AnimationPriority.Action
				loaded.Looped = emote.loop
				loaded:Play(0.2)
				loaded:AdjustSpeed(SPEEDS[state.speedIndex] * (emote.speed or 1))
				state.track = loaded
				-- Falls das Spiel die Animation stoppt: neu starten
				state.trackStopped = loaded.Stopped:Connect(function()
					if state.track == loaded then
						state.needReplay = true
					end
				end)
				started = true
			else
				reason = "Animation konnte nicht geladen werden"
			end
		end

		-- Weg 2: das Animate-Script selbst bitten (wie bei /e dance)
		if not started and animate then
			local playEmote = animate:FindFirstChild("PlayEmote")
			if playEmote and playEmote:IsA("BindableFunction") then
				local ok, played, emoteTrack = pcall(function()
					return playEmote:Invoke(builtinName)
				end)
				if ok and played then
					state.usedPlayEmote = true
					state.replay = function()
						local okAgain, playedAgain, trackAgain = pcall(function()
							return playEmote:Invoke(builtinName)
						end)
						if okAgain and playedAgain and typeof(trackAgain) == "Instance" then
							state.emoteTrack = trackAgain
						end
					end
					if typeof(emoteTrack) == "Instance" then
						state.emoteTrack = emoteTrack
					end
					started = true
				end
			end
		end

		if not started then
			reason = reason or "unbekannter Fehler"
			state.message = "> " .. reason .. "_"
			printDiagnosis(character, reason)
			onStateChanged()
			return
		end
	else
		local ok, played = pcall(function()
			return humanoid:PlayEmote(emote.emoteName)
		end)
		if not ok or not played then
			state.message = "> Emote geht hier nicht_"
			onStateChanged()
			return
		end
		state.usedPlayEmote = true
		state.replay = function()
			pcall(function()
				humanoid:PlayEmote(emote.emoteName)
			end)
		end
	end

	state.emoteIndex = index
	state.realTime = 0
	state.moveTime = 0

	state.lastReplay = 0

	-- Ganzer Koerper bewegt sich (Drehen, Huepfen, Kopfstand ...).
	-- Die Lage der eigenen Figur schickt Roblox an alle Spieler.
	local root = character:FindFirstChild("HumanoidRootPart")
	local bodyBase, bodyCtx, bodyTime
	if emote.body and root then
		local look = root.CFrame.LookVector
		local facing = CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
		local joints = getJoints(character)
		bodyBase = root.Position
		bodyCtx = { rootHeight = (joints and joints.rootHeight) or 3 }
		bodyTime = 0
		state.lie = {
			humanoid = humanoid,
			root = root,
			facing = facing,
			standY = bodyBase.Y,
		}
		humanoid.PlatformStand = true
	end

	-- Dauerschleife: laeuft, bis man STOPP drueckt oder die Karte nochmal antippt
	state.connection = RunService.Stepped:Connect(function(_, deltaTime)
		if player.Character ~= character or humanoid.Health <= 0 then
			stopEmote()
			return
		end
		state.realTime = state.realTime + deltaTime
		if bodyBase and state.lie then
			bodyTime = bodyTime + deltaTime * SPEEDS[state.speedIndex]
			humanoid.PlatformStand = true
			root.CFrame = CFrame.new(bodyBase) * state.lie.facing * emote.body(bodyTime, bodyCtx)
			root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			root.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
		end
		if state.realTime - state.lastReplay < 0.5 then
			return
		end

		-- Eigene Animation wurde gestoppt: neu starten
		if state.track and state.needReplay then
			state.needReplay = false
			state.lastReplay = state.realTime
			pcall(function()
				state.track:Play(0.2)
				state.track:AdjustSpeed(SPEEDS[state.speedIndex] * (emote.speed or 1))
			end)
		end

		-- Emote ueber das Animate-Script ist zu Ende: nochmal abspielen
		if state.usedPlayEmote and state.replay then
			local stillPlaying
			if state.emoteTrack then
				stillPlaying = state.emoteTrack.IsPlaying
			else
				stillPlaying = false
				local animator = humanoid:FindFirstChildOfClass("Animator")
				if animator then
					for _, playing in ipairs(animator:GetPlayingAnimationTracks()) do
						if playing.Priority == Enum.AnimationPriority.Action then
							stillPlaying = true
						end
					end
				end
			end
			if not stillPlaying then
				state.lastReplay = state.realTime
				state.replay()
			end
		end
	end)

	onStateChanged()
end

local function startEmote(index)
	if EMOTES[index].builtin or EMOTES[index].emoteName then
		startVisible(index)
		return
	end
	stopEmote()
	state.message = nil
	state.info = nil

	local character = player.Character
	if not character then
		return
	end
	local joints = getJoints(character)
	if not joints then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if EMOTES[index].physicsLie and humanoid then
			-- Umfallen geht auch ohne Gelenke (ganzer Koerper)
			joints = { humanoid = humanoid, wrists = { R = {}, L = {} }, rootHeight = 3 }
		else
			local names = {}
			for _, child in ipairs(character:GetDescendants()) do
				if child:IsA("JointInstance") or child:IsA("Constraint") then
					table.insert(names, child.Parent.Name .. "." .. child.Name .. " (" .. child.ClassName .. ")")
				end
			end
			print("[Emote Menu] Gelenke nicht gefunden. Vorhanden: " .. (#names > 0 and table.concat(names, ", ") or "-"))
			state.message = "> gelenke nicht gefunden_"
			onStateChanged()
			return
		end
	end

	local pivots = {}
	for _, key in ipairs(JOINT_KEYS) do
		local motor = joints[key]
		if motor then
			state.saved[motor] = motor.C0
			if AXIS_PIVOT[key] then
				pivots[key] = limbPivot(motor, motor.C0)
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

	-- Umfallen: den ganzen Koerper hinlegen. Die Position der eigenen Figur
	-- schickt Roblox an alle Spieler, deshalb sehen es alle.
	local lieStart, lieEnd
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if emote.physicsLie and rootPart then
		local look = rootPart.CFrame.LookVector
		local facing = CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { character }
		params.FilterType = Enum.RaycastFilterType.Exclude
		local hit = workspace:Raycast(rootPart.Position, Vector3.new(0, -50, 0), params)
		local floorY = hit and hit.Position.Y or (rootPart.Position.Y - joints.rootHeight)
		lieStart = rootPart.Position
		lieEnd = Vector3.new(lieStart.X, floorY + 0.55, lieStart.Z)
		state.lie = {
			humanoid = joints.humanoid,
			root = rootPart,
			facing = facing,
			standY = floorY + joints.rootHeight,
		}
		joints.humanoid.PlatformStand = true
		-- Lauf-/Fall-Animation von Roblox anhalten, damit die Beine still
		-- liegen. Das Anhalten sehen alle Spieler.
		local animate = character:FindFirstChild("Animate")
		if animate and animate:IsA("LocalScript") and not animate.Disabled then
			pcall(function()
				animate.Disabled = true
				state.lie.animate = animate
			end)
		end
	end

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

		if state.lie then
			local p = math.min(state.realTime / 0.45, 1)
			local fall = p * p
			local lie = state.lie
			lie.humanoid.PlatformStand = true
			lie.root.CFrame = CFrame.new(lieStart:Lerp(lieEnd, fall)) * lie.facing * CFrame.Angles(rad(90) * fall, 0, 0)
			lie.root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			lie.root.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
			-- Alle laufenden Animationen anhalten (Beine wackeln nicht)
			local animator = lie.humanoid:FindFirstChildOfClass("Animator")
			if animator then
				pcall(function()
					for _, playing in ipairs(animator:GetPlayingAnimationTracks()) do
						playing:Stop(0.1)
					end
				end)
			end
		end

		local pose = emote.pose(state.elapsed, ctx)

		for _, key in ipairs(JOINT_KEYS) do
			local motor = joints[key]
			if motor and motor.Parent then
				local rotation = pose[key]
				local parentKey = PARENT_OF[key]
				local isUnusedChild = parentKey ~= nil and pose[parentKey] ~= nil
				if rotation then
					motor.Transform = CFrame.new()
					if key == "Root" then
						motor.C0 = rotation * state.saved[motor]
					else
						motor.C0 = rotateAround(pivots[key], state.saved[motor], rotation)
					end
				elseif isUnusedChild then
					-- Arm/Bein wird bewegt: Ellbogen/Knie gerade halten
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

---------------------------------------------------------------------
-- Tool "Luftgitarre"
-- Du siehst deine Luftgitarre aus TAENZE (genau dieselbe Bewegung).
-- Fuer die anderen: das Animate-Script von Roblox spielt immer wieder den
-- Schlag mit dem Tool (wie bei einem Schwert). Das sehen alle Spieler.
---------------------------------------------------------------------
local function findLocalGuitar()
	for index, emote in ipairs(EMOTES) do
		if emote.category == 2 and emote.name == "Luftgitarre" then
			return index
		end
	end
	return nil
end

local function showBackpackBar()
	pcall(function()
		game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, true)
	end)
end

-- Griff an der rechten Hand festmachen, damit er nicht herunterfaellt
local function attachHandle(tool, character)
	local handle = tool:FindFirstChild("Handle")
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not handle or not hand or handle:FindFirstChild("GuitarWeld") then
		return
	end
	pcall(function()
		local weld = Instance.new("Weld")
		weld.Name = "GuitarWeld"
		weld.Part0 = hand
		weld.Part1 = handle
		weld.C0 = CFrame.new(0, -hand.Size.Y / 2, 0)
		weld.Parent = handle
	end)
end

local function startToolGuitar(tool)
	local character = player.Character
	local localIndex = findLocalGuitar()
	if not character or not localIndex then
		return
	end
	-- Deine Luftgitarre, unveraendert
	startEmote(localIndex)
	if state.emoteIndex ~= localIndex then
		return
	end
	state.toolActive = true
	attachHandle(tool, character)

	-- Schlag fuer alle: StringValue "toolanim" = "Slash" ins Tool legen
	local lastSlash = -1
	local clock = 0
	state.slashConnection = RunService.Stepped:Connect(function(_, deltaTime)
		if tool.Parent ~= character then
			return
		end
		clock = clock + deltaTime
		local interval = math.max(0.4, 0.55 / SPEEDS[state.speedIndex])
		if lastSlash < 0 or clock - lastSlash >= interval then
			lastSlash = clock
			pcall(function()
				local old = tool:FindFirstChild("toolanim")
				if old then
					old:Destroy()
				end
				local value = Instance.new("StringValue")
				value.Name = "toolanim"
				value.Value = "Slash"
				value.Parent = tool
			end)
		end
	end)
	onStateChanged()
end

local function createGuitarTool()
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return nil
	end
	local old = state.guitarTool
	if old and old.Parent and (old.Parent == backpack or old.Parent == player.Character) then
		return old
	end

	local tool = Instance.new("Tool")
	tool.Name = "Luftgitarre"
	tool.ToolTip = "Antippen zum Spielen"
	tool.RequiresHandle = false
	tool.CanBeDropped = false

	-- Unsichtbarer Griff: Das Animate-Script spielt Tool-Animationen nur
	-- bei Tools mit "Handle"
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Massless = true
	handle.Parent = tool

	tool.Equipped:Connect(function()
		if state.guitarTool == tool and not state.toolActive then
			startToolGuitar(tool)
		end
	end)
	tool.Unequipped:Connect(function()
		if state.guitarTool == tool and state.toolActive then
			stopEmote()
		end
	end)
	tool.Parent = backpack
	state.guitarTool = tool
	return tool
end

local function giveGuitar()
	state.guitarGiven = true
	state.message = nil
	showBackpackBar()
	if createGuitarTool() then
		state.info = "> tool im inventar: LUFTGITARRE_"
	else
		state.message = "> inventar nicht gefunden_"
	end
	onStateChanged()
end

track(player.CharacterAdded:Connect(function(character)
	stopEmote()
	if state.guitarGiven then
		task.spawn(function()
			player:WaitForChild("Backpack", 10)
			createGuitarTool()
		end)
	end
	task.spawn(function()
		character:WaitForChild("Humanoid", 10)
		task.wait(1)
		refreshOwnedEmotes()
	end)
end))


---------------------------------------------------------------------
-- Design: Hacker-Stil (schwarz, Neon-Gruen, Code-Schrift, Matrix-Regen)
---------------------------------------------------------------------
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local COLORS = {
	background = rgb(4, 10, 6),
	card = rgb(8, 22, 13),
	green = rgb(0, 255, 120),
	greenDim = rgb(0, 150, 70),
	text = rgb(190, 255, 210),
	muted = rgb(90, 170, 120),
	black = rgb(0, 0, 0),
	red = rgb(255, 60, 70),
	redDark = rgb(40, 6, 10),
}

local FONT = Enum.Font.Code
local FONT_BOLD = Enum.Font.RobotoMono

local function upper(text)
	return (text:upper():gsub("ä", "Ä"):gsub("ö", "Ö"):gsub("ü", "Ü"))
end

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

-- Text immer als eigenes Label, damit Hintergrund-Effekte die Schrift
-- nicht einfaerben
local function label(props)
	local base = {
		BackgroundTransparency = 1,
		Font = FONT,
		TextSize = 14,
		TextColor3 = COLORS.text,
		Size = UDim2.new(1, 0, 1, 0),
	}
	for key, value in pairs(props) do
		base[key] = value
	end
	return create("TextLabel", base)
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

local MENU_WIDTH = 320
local MENU_HEIGHT = 438

-- Hauptfenster
local main = create("Frame", {
	Name = "Main",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 24, 0.5, 0),
	Size = UDim2.new(0, MENU_WIDTH, 0, MENU_HEIGHT),
	BackgroundColor3 = COLORS.background,
	BackgroundTransparency = 0.05,
	BorderSizePixel = 0,
	ClipsDescendants = true,
}, {
	corner(12),
	stroke(COLORS.green, 1.5, 0.2),
})
main.Parent = screenGui

---------------------------------------------------------------------
-- Matrix-Regen im Hintergrund
---------------------------------------------------------------------
local RAIN_CHARS = "01010101ABCDEFXZ#$%&*+=<>/\\|{}[]"
local RAIN_COLUMNS = 18
local RAIN_LENGTH = 34
local RAIN_LINE = 15

local function randomChar()
	local i = math.random(1, #RAIN_CHARS)
	return RAIN_CHARS:sub(i, i)
end

local rainLayer = create("Frame", {
	Name = "MatrixRain",
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 1, 0),
	ClipsDescendants = true,
})
rainLayer.Parent = main

local rainColumns = {}
for column = 1, RAIN_COLUMNS do
	local chars = {}
	for i = 1, RAIN_LENGTH do
		chars[i] = randomChar()
	end
	local height = RAIN_LENGTH * RAIN_LINE
	local columnLabel = label({
		Text = table.concat(chars, "\n"),
		TextSize = 14,
		TextColor3 = COLORS.green,
		TextTransparency = 0.78,
		TextYAlignment = Enum.TextYAlignment.Top,
		LineHeight = 1,
		Position = UDim2.new(0, (column - 1) * (MENU_WIDTH / RAIN_COLUMNS), 0, -math.random(0, height)),
		Size = UDim2.new(0, MENU_WIDTH / RAIN_COLUMNS, 0, height),
	})
	columnLabel.Parent = rainLayer
	rainColumns[column] = {
		label = columnLabel,
		chars = chars,
		y = columnLabel.Position.Y.Offset,
		speed = math.random(35, 95),
		height = height,
	}
end

local rainTimer = 0
track(RunService.RenderStepped:Connect(function(deltaTime)
	if main.Visible == false then
		return
	end
	rainTimer = rainTimer + deltaTime
	local changeChars = rainTimer > 0.12
	if changeChars then
		rainTimer = 0
	end
	for _, column in ipairs(rainColumns) do
		column.y = column.y + column.speed * deltaTime
		if column.y > MENU_HEIGHT then
			column.y = -column.height
			column.speed = math.random(35, 95)
		end
		if changeChars then
			column.chars[math.random(1, RAIN_LENGTH)] = randomChar()
			column.label.Text = table.concat(column.chars, "\n")
		end
		column.label.Position = UDim2.new(0, column.label.Position.X.Offset, 0, column.y)
	end
end))

---------------------------------------------------------------------
-- Titelleiste (zum Verschieben)
---------------------------------------------------------------------
local titleBar = create("Frame", {
	Name = "TitleBar",
	Size = UDim2.new(1, 0, 0, 62),
	BackgroundTransparency = 1,
})
titleBar.Parent = main

local title = label({
	Text = "EMOTE//MENU",
	Font = FONT_BOLD,
	TextSize = 22,
	TextColor3 = COLORS.green,
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.new(0, 18, 0, 8),
	Size = UDim2.new(1, -80, 0, 28),
})
title.Parent = titleBar

local status = label({
	Name = "Status",
	Text = "> bereit_",
	TextSize = 13,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.new(0, 18, 0, 36),
	Size = UDim2.new(1, -80, 0, 18),
})
status.Parent = titleBar

local closeButton = create("TextButton", {
	Name = "Close",
	Text = "",
	BackgroundColor3 = COLORS.card,
	AutoButtonColor = false,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.5, 0),
	Size = UDim2.new(0, 44, 0, 34),
}, {
	corner(8),
	stroke(COLORS.green, 1, 0.4),
	label({ Text = "[-]", Font = FONT_BOLD, TextSize = 16, TextColor3 = COLORS.green }),
})
closeButton.Parent = titleBar

local divider = create("Frame", {
	BackgroundColor3 = COLORS.green,
	BackgroundTransparency = 0.4,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 14, 0, 62),
	Size = UDim2.new(1, -28, 0, 1),
})
divider.Parent = main

---------------------------------------------------------------------
-- Schalter-Reihen (Reiter und Tempo)
---------------------------------------------------------------------
local function switchRow(position, size)
	local row = create("Frame", {
		BackgroundColor3 = COLORS.card,
		BackgroundTransparency = 0.1,
		Position = position,
		Size = size,
	}, {
		corner(8),
		stroke(COLORS.green, 1, 0.6),
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	row.Parent = main
	return row
end

local function switchButton(name, order, text, count, parent)
	local textLabel = label({ Text = text, Font = FONT_BOLD, TextSize = 14 })
	local button = create("TextButton", {
		Name = name,
		LayoutOrder = order,
		Text = "",
		BackgroundColor3 = COLORS.green,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Size = UDim2.new(1 / count, 0, 1, 0),
	}, { corner(8), textLabel })
	button.Parent = parent
	return button, textLabel
end

local tabRow = switchRow(UDim2.new(0, 14, 0, 72), UDim2.new(1, -28, 0, 36))
local tabButtons = {}
local selectedCategory = 1

---------------------------------------------------------------------
-- Emote-Karten
---------------------------------------------------------------------
-- Scrollbare Liste (Finger, Mausrad oder Scrollbalken)
local grid = create("ScrollingFrame", {
	Name = "List",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 14, 0, 120),
	Size = UDim2.new(1, -20, 0, 212),
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = COLORS.green,
}, {
	create("UIPadding", { PaddingRight = UDim.new(0, 8) }),
	create("UIGridLayout", {
		CellSize = UDim2.new(0.5, -5, 0, 64),
		CellPadding = UDim2.new(0, 10, 0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
grid.Parent = main

local emoteCards = {}

local function createCard(index)
	local emote = EMOTES[index]
	local number = 0
	for i = 1, index do
		if EMOTES[i].category == emote.category then
			number = number + 1
		end
	end
	local tag = label({
		Text = string.format("[%02d]", number),
		Font = FONT_BOLD,
		TextSize = 13,
		TextColor3 = COLORS.green,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.new(0, 38, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local name = label({
		Text = upper(emote.name),
		Font = FONT_BOLD,
		TextSize = 14,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Position = UDim2.new(0, 50, 0, 0),
		Size = UDim2.new(1, -56, 1, 0),
	})
	local cardStroke = stroke(COLORS.green, 1, 0.55)
	local card = create("TextButton", {
		Name = emote.id or emote.name,
		LayoutOrder = index,
		Text = "",
		BackgroundColor3 = COLORS.card,
		BackgroundTransparency = 0.15,
		AutoButtonColor = false,
		Visible = emote.category == selectedCategory,
	}, { corner(8), cardStroke, tag, name })
	card.Parent = grid
	emoteCards[index] = { card = card, stroke = cardStroke, tag = tag, name = name }

	track(card.Activated:Connect(function()
		if emote.giveTool then
			-- Tool geben (laeuft die Tool-Gitarre: stoppen)
			if state.toolActive then
				stopEmote()
			else
				giveGuitar()
			end
		elseif state.emoteIndex == index then
			stopEmote()
		else
			local ok, err = pcall(startEmote, index)
			if not ok then
				-- Fehler anzeigen statt still nichts zu tun
				pcall(stopEmote)
				print("[Emote Menu] Fehler bei " .. tostring(emote.name) .. ": " .. tostring(err))
				state.message = "> fehler: " .. string.sub(tostring(err), -38) .. "_"
				onStateChanged()
			end
		end
	end))
end

for index = 1, #EMOTES do
	createCard(index)
end

-- Emotes aus deinem eigenen Avatar (nur R15) in "FUER ALLE" anzeigen
refreshOwnedEmotes = function()
	for index = #EMOTES, 1, -1 do
		if EMOTES[index].owned then
			if state.emoteIndex == index then
				stopEmote()
			end
			emoteCards[index].card:Destroy()
			emoteCards[index] = nil
			table.remove(EMOTES, index)
		end
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	local description = humanoid:FindFirstChildOfClass("HumanoidDescription")
	if not description then
		local ok, applied = pcall(function()
			return humanoid:GetAppliedDescription()
		end)
		if ok then
			description = applied
		end
	end
	if not description then
		return
	end
	local ok, emotes = pcall(function()
		return description:GetEmotes()
	end)
	if not ok or type(emotes) ~= "table" then
		return
	end
	local names = {}
	for emoteName in pairs(emotes) do
		table.insert(names, emoteName)
	end
	table.sort(names)
	for _, emoteName in ipairs(names) do
		table.insert(EMOTES, {
			category = VISIBLE_CATEGORY,
			id = "Avatar-" .. emoteName,
			name = emoteName,
			emoteName = emoteName,
			owned = true,
		})
		createCard(#EMOTES)
	end
	onStateChanged()
end

for index, text in ipairs(CATEGORIES) do
	local button, textLabel = switchButton("Tab" .. index, index, text, #CATEGORIES, tabRow)
	textLabel.TextSize = 12
	tabButtons[index] = { button = button, label = textLabel }
	track(button.Activated:Connect(function()
		selectedCategory = index
		for emoteIndex, entry in ipairs(emoteCards) do
			entry.card.Visible = EMOTES[emoteIndex].category == selectedCategory
		end
		grid.CanvasPosition = Vector2.new(0, 0)
		onStateChanged()
	end))
end

---------------------------------------------------------------------
-- Tempo
---------------------------------------------------------------------
local speedLabel = label({
	Text = "TEMPO:",
	Font = FONT_BOLD,
	TextSize = 14,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.new(0, 18, 0, 342),
	Size = UDim2.new(0, 70, 0, 34),
})
speedLabel.Parent = main

local speedRow = switchRow(UDim2.new(0, 90, 0, 342), UDim2.new(1, -104, 0, 34))
local speedButtons = {}
for index, text in ipairs(SPEED_LABELS) do
	local button, textLabel = switchButton("Speed" .. index, index, text, #SPEED_LABELS, speedRow)
	speedButtons[index] = { button = button, label = textLabel }
	track(button.Activated:Connect(function()
		state.speedIndex = index
		if state.track then
			pcall(function()
				local running = state.emoteIndex and EMOTES[state.emoteIndex]
				state.track:AdjustSpeed(SPEEDS[index] * (running and running.speed or 1))
			end)
		end
		onStateChanged()
	end))
end

---------------------------------------------------------------------
-- Stopp-Button (Text exakt mittig)
---------------------------------------------------------------------
local stopButton = create("TextButton", {
	Name = "Stop",
	Text = "",
	BackgroundColor3 = COLORS.redDark,
	AutoButtonColor = false,
	Position = UDim2.new(0, 14, 0, 388),
	Size = UDim2.new(1, -124, 0, 40),
}, {
	corner(8),
	stroke(COLORS.red, 1.5, 0.1),
	label({
		Name = "StopText",
		Text = "[ STOPP ]",
		Font = FONT_BOLD,
		TextSize = 17,
		TextColor3 = COLORS.red,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
	}),
})
stopButton.Parent = main
track(stopButton.Activated:Connect(stopEmote))

-- Menue kleiner / groesser machen (neben STOPP)
local function sizeButton(name, text, x)
	local button = create("TextButton", {
		Name = name,
		Text = "",
		BackgroundColor3 = COLORS.card,
		AutoButtonColor = false,
		Position = UDim2.new(1, x, 0, 388),
		Size = UDim2.new(0, 42, 0, 40),
	}, {
		corner(8),
		stroke(COLORS.green, 1, 0.4),
		label({ Text = text, Font = FONT_BOLD, TextSize = 22, TextColor3 = COLORS.green }),
	})
	button.Parent = main
	return button
end
local smallerButton = sizeButton("Smaller", "-", -104)
local biggerButton = sizeButton("Bigger", "+", -56)

---------------------------------------------------------------------
-- Eingeklappter Button: antippen = oeffnen, ziehen = verschieben
---------------------------------------------------------------------
local openButton = create("TextButton", {
	Name = "Open",
	Text = "",
	BackgroundColor3 = COLORS.background,
	AutoButtonColor = false,
	Visible = false,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 24, 0.5, 0),
	Size = UDim2.new(0, 64, 0, 64),
}, {
	corner(14),
	stroke(COLORS.green, 2, 0),
	label({ Text = ">_", Font = FONT_BOLD, TextSize = 24, TextColor3 = COLORS.green }),
})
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

---------------------------------------------------------------------
-- Anzeige aktualisieren (aktiver Emote, Reiter, Tempo, Status)
---------------------------------------------------------------------
onStateChanged = function()
	for index, entry in ipairs(emoteCards) do
		local active = state.emoteIndex == index
		tween(entry.card, {
			BackgroundColor3 = active and COLORS.green or COLORS.card,
			BackgroundTransparency = active and 0 or 0.15,
		})
		entry.stroke.Transparency = active and 0 or 0.55
		entry.tag.TextColor3 = active and COLORS.black or COLORS.green
		entry.name.TextColor3 = active and COLORS.black or COLORS.text
	end
	for index, entry in ipairs(tabButtons) do
		local active = selectedCategory == index
		tween(entry.button, { BackgroundTransparency = active and 0 or 1 })
		entry.label.TextColor3 = active and COLORS.black or COLORS.green
	end
	for index, entry in ipairs(speedButtons) do
		local active = state.speedIndex == index
		tween(entry.button, { BackgroundTransparency = active and 0 or 1 })
		entry.label.TextColor3 = active and COLORS.black or COLORS.green
	end
	if state.emoteIndex then
		local running = EMOTES[state.emoteIndex]
		local who = (isVisibleEmote(running) and not state.toolActive) and "alle sehen" or "nur du"
		if state.toolActive then
			who = "läuft"
		end
		status.Text = "> " .. who .. ": " .. upper(running.name) .. "_"
		status.TextColor3 = COLORS.green
	elseif state.message then
		status.Text = state.message
		status.TextColor3 = COLORS.red
	elseif state.info then
		status.Text = state.info
		status.TextColor3 = COLORS.green
	else
		status.Text = "> bereit_"
		status.TextColor3 = COLORS.muted
	end
end
onStateChanged()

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
task.spawn(refreshOwnedEmotes)

---------------------------------------------------------------------
-- PC, Handy und iPad: Groesse automatisch an den Bildschirm anpassen
---------------------------------------------------------------------
local menuScale = create("UIScale", { Scale = 1 })
menuScale.Parent = main
local bubbleScale = create("UIScale", { Scale = 1 })
bubbleScale.Parent = openButton

-- Eigene Groesse (mit - und + neben STOPP), bleibt beim erneuten Ausfuehren
local USER_SIZES = { 0.5, 0.6, 0.7, 0.8, 0.9, 1, 1.15, 1.3 }
local userSize = 6
if type(env.EmoteMenuSize) == "number" and USER_SIZES[env.EmoteMenuSize] then
	userSize = env.EmoteMenuSize
end

local function updateScale()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local viewport = camera.ViewportSize
	local fit = math.min((viewport.Y - 40) / MENU_HEIGHT, (viewport.X * 0.6) / MENU_WIDTH, 1)
	local scale = math.max(fit, 0.5)
	menuScale.Scale = math.max(scale * USER_SIZES[userSize], 0.3)
	bubbleScale.Scale = math.max(scale, 0.75)
end

local function changeSize(step)
	userSize = math.max(1, math.min(userSize + step, #USER_SIZES))
	env.EmoteMenuSize = userSize
	updateScale()
end
track(smallerButton.Activated:Connect(function()
	changeSize(-1)
end))
track(biggerButton.Activated:Connect(function()
	changeSize(1)
end))
updateScale()
if workspace.CurrentCamera then
	track(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
end

-- PC: rechte Shift-Taste blendet das Menue ein und aus
track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.RightShift then
		if main.Visible ~= false then
			openButton.Position = main.Position
			main.Visible = false
			openButton.Visible = true
		else
			openMenu()
		end
	end
end))

screenGui.Parent = guiParent

---------------------------------------------------------------------
-- Aufraeumen beim erneuten Ausfuehren
---------------------------------------------------------------------
env.EmoteMenuCleanup = function()
	stopEmote()
	if state.guitarTool then
		pcall(function()
			state.guitarTool:Destroy()
		end)
		state.guitarTool = nil
	end
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	connections = {}
	screenGui:Destroy()
end
