-- Utilitaires d'animation : tweens courts, valeurs animées, pop, secousse, boucles au repos.
-- Toutes les boucles « au repos » passent par Tween.every : une seule connexion RenderStepped pour tout le jeu,
-- et chaque entrée disparaît avec son instance (pas de fuite).

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Tween = {}

local Quad, Back, Sine, Linear = Enum.EasingStyle.Quad, Enum.EasingStyle.Back, Enum.EasingStyle.Sine, Enum.EasingStyle.Linear
local Out, In, InOut = Enum.EasingDirection.Out, Enum.EasingDirection.In, Enum.EasingDirection.InOut

function Tween.play(inst: Instance, time: number, props, style: Enum.EasingStyle?, dir: Enum.EasingDirection?, delay: number?)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Quad, dir or Out, 0, false, delay or 0), props)
	t:Play()
	return t
end

function Tween.back(inst: Instance, time: number, props, delay: number?)
	return Tween.play(inst, time, props, Back, Out, delay)
end

function Tween.backIn(inst: Instance, time: number, props)
	return Tween.play(inst, time, props, Back, In)
end

-- Aller-retour infini (sinus).
function Tween.loop(inst: Instance, time: number, props, style: Enum.EasingStyle?)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Sine, InOut, -1, true), props)
	t:Play()
	return t
end

-- Valeur animée de from à to : fn(valeur) à chaque image. Renvoie une fonction d'annulation.
function Tween.value(from: number, to: number, time: number, fn: (number) -> (), style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local start = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local a = math.min((os.clock() - start) / time, 1)
		fn(from + (to - from) * TweenService:GetValue(a, style or Quad, dir or Out))
		if a >= 1 then
			conn:Disconnect()
		end
	end)
	return function()
		conn:Disconnect()
	end
end

-- UIScale d'un élément (créé au besoin).
function Tween.scaleOf(gui: GuiObject): UIScale
	local s = gui:FindFirstChild("PopScale")
	if not s then
		s = Instance.new("UIScale")
		s.Name = "PopScale"
		s.Parent = gui
	end
	return s
end

-- Pop d'entrée : 0 -> 1.1 -> 1.
function Tween.pop(gui: GuiObject, delay: number?, peak: number?)
	local s = Tween.scaleOf(gui)
	s.Scale = 0
	task.delay(delay or 0, function()
		if s.Parent then
			Tween.play(s, 0.18, { Scale = peak or 1.1 }, Back, Out)
			task.delay(0.18, function()
				if s.Parent then
					Tween.play(s, 0.1, { Scale = 1 })
				end
			end)
		end
	end)
end

-- Petit coup d'échelle (« punch ») : 1 -> amount -> 1.
function Tween.punch(gui: GuiObject, amount: number?, time: number?)
	local s = Tween.scaleOf(gui)
	s.Scale = amount or 1.15
	Tween.play(s, time or 0.25, { Scale = 1 }, Back, Out)
end

-- Secousse horizontale (refus, erreur).
function Tween.shake(gui: GuiObject, amount: number?, time: number?)
	local base = gui:GetAttribute("ShakeBase") or gui.Position
	gui:SetAttribute("ShakeBase", base)
	local a = amount or 8
	local start = os.clock()
	local duration = time or 0.35
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - start) / duration
		if k >= 1 or not gui.Parent then
			gui.Position = base
			gui:SetAttribute("ShakeBase", nil)
			conn:Disconnect()
			return
		end
		gui.Position = base + UDim2.fromOffset(math.sin(k * 40) * a * (1 - k), 0)
	end)
end

---------------------------------------------------------------- Boucles au repos

local loops = {} -- [Instance] = { fn }
local clock = 0

-- fn(t, dt) appelée à chaque image tant que inst existe et est visible à l'écran (ancêtres compris).
function Tween.every(inst: Instance, fn: (number, number) -> ())
	local list = loops[inst]
	if not list then
		list = {}
		loops[inst] = list
		inst.Destroying:Once(function()
			loops[inst] = nil
		end)
	end
	table.insert(list, fn)
end

local function visible(inst: Instance): boolean
	local node = inst
	while node do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		if node:IsA("LayerCollector") then
			return node.Enabled
		end
		node = node.Parent
	end
	return true
end

RunService.RenderStepped:Connect(function(dt)
	clock += dt
	for inst, list in loops do
		if not inst.Parent then
			continue
		end
		if inst:IsA("GuiBase") and not visible(inst) then
			continue
		end
		for _, fn in list do
			fn(clock, dt)
		end
	end
end)

Tween.Quad, Tween.Back, Tween.Sine, Tween.Linear = Quad, Back, Sine, Linear
Tween.Out, Tween.In, Tween.InOut = Out, In, InOut

return Tween
