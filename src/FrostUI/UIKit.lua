-- FrostUI.UIKit: Frost Glass helpers for Roblox (Luau).
-- Translucent glass panels, soft rims and shadows, gradient buttons, open/close tweens,
-- and toasts. Layout is Scale-based so it works on phones; every TextScaled label gets
-- a UITextSizeConstraint. Optional image art can be registered through UIKit.configure.
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local UIKit = {}
-- Optional art / sound tables. Empty by default: the kit is fully procedural.
-- Call UIKit.configure({ Assets = {...}, Sounds = {...} }) from your game if you want images.
UIKit.Assets = {} :: { [string]: string }
UIKit.Slices = {} :: { [string]: number }
-- 9-slice centres for optional art keys: { left, top, right, bottom }
UIKit.Slice9 = {} :: { [string]: { number } }
UIKit.Sounds = {} :: { [string]: string }
UIKit.Effects = {
	MaxAnimated = 72,
	MobileAnimated = 40,
	MaxParticles = 32,
	MobileParticles = 16,
	LowFPS = 42,
}
local Button = require(script.Parent:WaitForChild("Button"))
UIKit.ButtonKit = Button

function UIKit.configure(opts: any)
	if not opts then
		return
	end
	if opts.Assets then
		UIKit.Assets = opts.Assets
	end
	if opts.Slices then
		UIKit.Slices = opts.Slices
	end
	if opts.Slice9 then
		UIKit.Slice9 = opts.Slice9
	end
	if opts.Sounds then
		UIKit.Sounds = opts.Sounds
	end
	if opts.Effects then
		for k, v in opts.Effects do
			UIKit.Effects[k] = v
		end
	end
	if Button.configure then
		Button.configure(opts)
	end
end

UIKit.FONT = Enum.Font.FredokaOne
UIKit.FROST = true -- Frost Glass: thin rims, soft shadows, one palette
UIKit.INK = Color3.fromRGB(8, 10, 32)
UIKit.RIM = Color3.fromRGB(190, 200, 255)
UIKit.WHITE = Color3.new(1, 1, 1)
UIKit.BLACK = Color3.new(0, 0, 0)

-- palette (top, bottom) pairs for vertical gradients
UIKit.Blue = { Color3.fromRGB(66, 188, 245), Color3.fromRGB(15, 98, 209) }
UIKit.Yellow = { Color3.fromRGB(255, 230, 0), Color3.fromRGB(255, 140, 0) }
UIKit.Red = { Color3.fromRGB(255, 77, 77), Color3.fromRGB(204, 0, 0) }
UIKit.Green = { Color3.fromRGB(120, 235, 90), Color3.fromRGB(30, 160, 50) }
UIKit.Purple = { Color3.fromRGB(200, 120, 255), Color3.fromRGB(110, 40, 200) }
UIKit.Orange = { Color3.fromRGB(255, 175, 60), Color3.fromRGB(235, 95, 20) }
UIKit.Grey = { Color3.fromRGB(175, 175, 180), Color3.fromRGB(110, 110, 118) }
-- v3.0 dark glass theme (reference look): deep navy glass panels, neon rims, rarity glows
UIKit.Dark = { Color3.fromRGB(34, 38, 74), Color3.fromRGB(11, 11, 26) }
UIKit.Obsidian = { Color3.fromRGB(30, 34, 70), Color3.fromRGB(9, 9, 22) }
UIKit.NEON = { Color3.fromRGB(111, 243, 255), Color3.fromRGB(122, 92, 255), Color3.fromRGB(255, 92, 214) }
UIKit.GLASS = Color3.fromRGB(18, 20, 44)
UIKit.Cyan = { Color3.fromRGB(225, 248, 255), Color3.fromRGB(170, 225, 250) }

export type Pair = { Color3 }
for _, name in Button.COLORS do
	local pair = (UIKit :: any)[name]
	if pair then Button.register(name, pair) end
end
UIKit.Pink = { Color3.fromRGB(255, 140, 200), Color3.fromRGB(225, 40, 130) }
Button.register("Pink", UIKit.Pink)

function UIKit.corner(parent: Instance, px: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px or 10)
	c.Parent = parent
	return c
end

function UIKit.round(parent: Instance): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = parent
	return c
end

-- thick black border around a frame / button
function UIKit.border(parent: Instance, thickness: number?, color: Color3?): UIStroke
	local s = Instance.new("UIStroke")
	-- Callers may still pass a 2-5 px "ink" thickness; it is rendered as a thin translucent rim
	s.Thickness = math.clamp((thickness or 3) * 0.4, 1, 2)
	s.Color = color or UIKit.RIM
	s.Transparency = if color then 0.2 else 0.62
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function UIKit.gradient(parent: Instance, pair: Pair): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(pair[1], pair[2])
	g.Rotation = 90
	g.Parent = parent
	return g
end

function UIKit.setGradient(parent: Instance, pair: Pair)
	if parent:GetAttribute("FrostButton") == true and parent:IsA("GuiButton") then
		Button.setColor(parent, pair)
		return
	end
	local g = parent:FindFirstChildOfClass("UIGradient")
	if g then
		g.Color = ColorSequence.new(pair[1], pair[2])
	end
end

function UIKit.aspect(parent: Instance, ratio: number): UIAspectRatioConstraint
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = ratio
	a.Parent = parent
	return a
end

function UIKit.frame(parent: Instance, name: string, size: UDim2, pos: UDim2, color: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = color or UIKit.WHITE
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

-- white bold text with a thick black outline
function UIKit.text(parent: Instance, name: string, text: string, size: UDim2, pos: UDim2, maxSize: number?, color: Color3?, strokeThickness: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Size = size
	l.Position = pos
	l.BackgroundTransparency = 1
	l.Font = UIKit.FONT
	l.Text = text
	l.TextColor3 = color or UIKit.WHITE
	l.TextScaled = true
	l.TextWrapped = true
	l.Parent = parent
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxSize or 32
	c.MinTextSize = 8
	c.Parent = l
	local s = Instance.new("UIStroke")
	-- 1 px soft ink instead of a heavy black outline
	s.Thickness = math.clamp((strokeThickness or 2.5) * 0.4, 0.8, 1.6)
	s.Color = UIKit.INK
	s.Transparency = 0.38
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = l
	return l
end

-- Background art always sits below every sibling (see skin()).
UIKit.ART_Z = 0

-- Swappable art. UIKit.Assets[key] = "" (or missing) -> procedural look, else an image.
function UIKit.asset(key: string?): string?
	if not key then
		return nil
	end
	local id = UIKit.Assets[key]
	if type(id) ~= "string" or id == "" then
		return nil
	end
	if string.match(id, "^%d+$") then
		return "rbxassetid://" .. id
	end
	return id
end

local function applySlice(img: any, key: string)
	local r = UIKit.Slice9[key]
	if r then
		img.ScaleType = Enum.ScaleType.Slice
		img.SliceCenter = Rect.new(r[1], r[2], r[3], r[4])
		local host = if img:IsA("GuiButton") then img else img.Parent
		if host and host:IsA("GuiObject") then
			Button.fitSlice(img, host)
		else
			img.SliceScale = 0.4
		end
		return
	end
	local px = UIKit.Slices[key]
	if type(px) == "number" and px > 0 then
		img.ScaleType = Enum.ScaleType.Slice
		img.SliceCenter = Rect.new(px, px, px * 2, px * 2)
	else
		img.ScaleType = Enum.ScaleType.Stretch
	end
end

-- Put art behind/over an existing frame or button: the procedural stroke + gradient are switched
-- off and an ImageLabel "Art" fills the object. Returns the ImageLabel (nil = no art set).
function UIKit.skin(gui: GuiObject, key: string?): ImageLabel?
	local id = UIKit.asset(key)
	local old = gui:FindFirstChild("Art")
	if old then
		old:Destroy()
	end
	if not id then
		return nil
	end
	gui.BackgroundTransparency = 1
	for _, c in gui:GetChildren() do
		if c:IsA("UIStroke") then
			c.Enabled = false
		elseif c:IsA("UIGradient") then
			c.Enabled = false
		end
	end
	local img = Instance.new("ImageLabel")
	img.Name = "Art"
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.Image = id
	-- v1.9.1: the art is a BACKGROUND. With ZIndexBehavior.Sibling, a sibling with the same ZIndex
	-- that is added later renders on top, and skin() runs after the content exists (panels re-skin
	-- on every open), so the opaque shop/inventory art used to cover every card, tab and button.
	-- ZIndex 0 keeps it below all content (content uses ZIndex >= 1) and it never takes input.
	img.ZIndex = UIKit.ART_Z
	img.Active = false
	img.Parent = gui
	applySlice(img, key :: string)
	return img
end

-- v2.2: skin() with an explicit 9-slice centre (art drawn at 2x, SliceScale shrinks the rim)
function UIKit.skinSlice(gui: GuiObject, key: string?, center: Rect, scale: number?): ImageLabel?
	local img = UIKit.skin(gui, key)
	if img then
		img.ScaleType = Enum.ScaleType.Slice
		img.SliceCenter = center
		img.SliceScale = scale or 1
	end
	return img
end

-- An icon: ImageLabel when art is set, otherwise the emoji/text fallback label.
function UIKit.icon(parent: Instance, name: string, key: string?, fallback: string, size: UDim2, pos: UDim2, maxSize: number?): GuiObject
	local id = UIKit.asset(key)
	if id then
		local img = Instance.new("ImageLabel")
		img.Name = name
		img.BackgroundTransparency = 1
		img.Size = size
		img.Position = pos
		img.Image = id
		img.ScaleType = Enum.ScaleType.Fit
		img.Parent = parent
		return img
	end
	return UIKit.text(parent, name, fallback, size, pos, maxSize)
end

local function wireButton(b: GuiButton, onClick: (() -> ())?, onPressSound: (() -> ())?)
	Button.wire(b, onClick, onPressSound)
end
UIKit.wire = wireButton

-- Gradient button with black border, press squash + hover grow. Text goes into a child label.
function UIKit.button(parent: Instance, name: string, size: UDim2, pos: UDim2, pair: Pair, onClick: (() -> ())?, onPressSound: (() -> ())?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = size
	b.Position = pos
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundColor3 = UIKit.WHITE
	b.BorderSizePixel = 0
	b.Parent = parent
	UIKit.corner(b, 14)
	UIKit.border(b, 3)
	UIKit.gradient(b, pair)
	UIKit.gloss(b)
	Button.style(b, pair) -- v2.3 premium art / bevel
	wireButton(b, onClick, onPressSound)
	return b
end

-- Same as button(), but an ImageButton showing UIKit.Assets[key] when that art is set
-- (procedural gradient button otherwise). Labels added as children work for both.
function UIKit.artButton(parent: Instance, name: string, key: string?, size: UDim2, pos: UDim2, pair: Pair, onClick: (() -> ())?, onPressSound: (() -> ())?): GuiButton
	local id = UIKit.asset(key)
	if not id then
		return UIKit.button(parent, name, size, pos, pair, onClick, onPressSound)
	end
	local b = Instance.new("ImageButton")
	b.Name = name
	b.Size = size
	b.Position = pos
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Image = id
	b.Parent = parent
	applySlice(b, key :: string)
	wireButton(b, onClick, onPressSound)
	return b
end

-- grey + inactive look for COMING SOON / OWNED / MAX buttons
function UIKit.setDisabled(b: GuiButton, disabled: boolean)
	b:SetAttribute("Disabled", disabled)
	b.Active = not disabled
	b.AutoButtonColor = false
	if b:GetAttribute("FrostButton") == true and b:IsA("TextButton") then
		-- Disabled = grey art / palette; re-enabling restores the colour it had
		if disabled then
			local current = b:GetAttribute("BtnColor")
			if current ~= "Grey" then b:SetAttribute("EnabledColor", current) end
			Button.setColor(b, UIKit.Grey)
		else
			local back = b:GetAttribute("EnabledColor")
			local pair = if typeof(back) == "string" then (UIKit :: any)[back] else nil
			if pair then Button.setColor(b, pair) end
		end
	end
end

-- small round notification badge on a button corner (top-right by default)
function UIKit.badge(parent: Instance, color: Color3, left: boolean?): (Frame, TextLabel)
	local d = UIKit.frame(parent, "Badge", UDim2.fromScale(0.34, 0.34), UDim2.fromScale(if left then -0.08 else 0.82, -0.12), color)
	d.AnchorPoint = Vector2.new(if left then 0 else 0.5, 0)
	d.ZIndex = (parent :: any).ZIndex + 2
	UIKit.aspect(d, 1)
	UIKit.round(d)
	UIKit.border(d, 2)
	local t = UIKit.text(d, "Count", "!", UDim2.fromScale(0.9, 0.9), UDim2.fromScale(0.05, 0.05), 20, nil, 1.5)
	t.ZIndex = d.ZIndex + 1
	d.Visible = false
	UIKit.idle(d, "badge")
	return d, t
end

-- menu pop: scale from 0.5 to 1 with a Back overshoot (~0.25 s)
function UIKit.popIn(scale: UIScale)
	scale.Scale = 0.92 -- 0.92 -> 1 Back/Out in 0.22 s
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

function UIKit.popOut(scale: UIScale, gui: GuiObject)
	TweenService:Create(scale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 }):Play()
	task.delay(0.15, function()
		if scale.Scale < 0.05 then
			gui.Visible = false
		end
	end)
end

-- Procedural glass chrome. Every decorative object is input-transparent.
-- One bounded scheduler, no per-card RunService connections or infinite Tween loops.
local limits = UIKit.Effects
local animated: { [GuiObject]: any } = {}
local particleCount = 0
local frameAverage = 1 / 60
local elapsed = 0
local clock = 0
local lowFX = false
local touch = UserInputService.TouchEnabled
local maxAnimated = if touch then (limits.MobileAnimated or 40) else (limits.MaxAnimated or 72)

local function visible(gui: GuiObject): boolean
	local node: Instance? = gui
	local inScreen = false
	while node do
		if node:IsA("GuiObject") and not node.Visible then return false end
		if node:IsA("ScreenGui") then
			if not node.Enabled then return false end
			inScreen = true
		end
		node = node.Parent
	end
	return inScreen
end

function UIKit.lowEffects(): boolean
	return lowFX
end

function UIKit.gloss(gui: GuiObject): Frame
	local old = gui:FindFirstChild("Gloss")
	if old then return old :: Frame end
	local f = UIKit.frame(gui, "Gloss", UDim2.fromScale(0.94, 0.42), UDim2.fromScale(0.03, 0.035), UIKit.WHITE, 0.86)
	f.ZIndex = gui.ZIndex
	f.Active = false
	UIKit.corner(f, 8)
	local g = UIKit.gradient(f, { UIKit.WHITE, UIKit.WHITE })
	g.Transparency = NumberSequence.new(0.1, 1)
	return f
end

function UIKit.idle(gui: GuiObject, kind: string)
	if animated[gui] then animated[gui].kind = kind; return end
	local count = 0
	for node in animated do
		if node.Parent == nil then animated[node] = nil else count += 1 end
	end
	if count >= maxAnimated then
		-- Claim and notification feedback has priority over decorative embers/hidden HUD.
		local freed = false
		if kind == "claim" or kind == "badge" then
			for node, fx in animated do
				if fx.kind == "ember" or not visible(node) then
					fx.scale.Scale = 1; node.Rotation = fx.rotation
					animated[node] = nil; freed = true; break
				end
			end
		end
		if not freed then return end
	end
	local scale: UIScale? = gui:FindFirstChildOfClass("UIScale")
	if not scale then
		local fresh = Instance.new("UIScale")
		fresh.Name = "FXScale"; fresh.Parent = gui; scale = fresh
	end
	animated[gui] = { kind = kind, scale = scale, phase = count * 0.71, rotation = gui.Rotation }
	gui:SetAttribute("FXKind", kind)
end

function UIKit.punch(gui: GuiObject)
	local scale: UIScale? = gui:FindFirstChildOfClass("UIScale")
	if not scale then
		local fresh = Instance.new("UIScale")
		fresh.Name = "FXScale"; fresh.Parent = gui; scale = fresh
	end
	gui:SetAttribute("FXBusyUntil", os.clock() + 0.4)
	local resolved = scale :: UIScale
	resolved.Scale = 1.15
	TweenService:Create(scale, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

function UIKit.ready(gui: GuiObject)
	gui:SetAttribute("FXReady", true)
	UIKit.idle(gui, "claim")
	local gloss = UIKit.gloss(gui)
	gloss.BackgroundTransparency = 0.56
	gloss.Size = UDim2.fromScale(0.94, 0.88)
	local sweep = gloss:FindFirstChildOfClass("UIGradient")
	if sweep then
		sweep.Rotation = 25
		sweep.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1) })
	end
	local stroke = gui:FindFirstChildOfClass("UIStroke")
	if stroke then stroke.Color = Color3.fromRGB(255, 221, 95); stroke.Thickness = 3 end
end

-- v3.0 neon rim: a UIStroke with a cyan -> violet -> pink gradient (or a single colour)
function UIKit.neonStroke(gui: Instance, thickness: number?, color: Color3?): UIStroke
	-- one UIStroke per object renders: reuse the existing border (black ink) and turn it neon
	local s = gui:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	local oldGrad = s:FindFirstChildOfClass("UIGradient")
	if oldGrad then oldGrad:Destroy() end
	s.Thickness = math.clamp((thickness or 2.5) * 0.55, 1, 2)
	s.Color = UIKit.WHITE
	s.Transparency = 0.3
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = gui
	local g = Instance.new("UIGradient")
	g.Color = if color then ColorSequence.new(color:Lerp(UIKit.WHITE, 0.35), color)
		else ColorSequence.new({ ColorSequenceKeypoint.new(0, UIKit.NEON[1]), ColorSequenceKeypoint.new(0.55, UIKit.NEON[2]), ColorSequenceKeypoint.new(1, UIKit.NEON[3]) })
	g.Rotation = 35
	g.Parent = s
	return s
end

-- v3.0 9-slice glass art behind a frame (Glass_Panel / Glass_Card), input-transparent, below every sibling
function UIKit.glassArt(gui: GuiObject, key: string, slice: number): ImageLabel?
	local id = UIKit.asset(key)
	local old = gui:FindFirstChild("GlassArt")
	if not id then
		if old then old:Destroy() end
		return nil
	end
	local img = (old or Instance.new("ImageLabel")) :: ImageLabel
	img.Name = "GlassArt"
	img.BackgroundTransparency = 1
	img.Image = id
	img.ScaleType = Enum.ScaleType.Slice
	local size = if key == "Glass_Panel" then 256 else 128
	img.SliceCenter = Rect.new(slice, slice, size - slice, size - slice)
	img.SliceScale = 0.5
	img.Size = UDim2.new(1, 8, 1, 8)
	img.Position = UDim2.fromOffset(-4, -4)
	img.ZIndex = math.max(gui.ZIndex - 1, 0)
	img.Active = false
	img.Parent = gui
	return img
end

-- v3.0 hexagon tag (rarity / NEW / price labels): tinted hex art with bold text, procedural fallback
function UIKit.hexTag(parent: Instance, name: string, text: string, color: Color3, size: UDim2, pos: UDim2, maxText: number?): Frame
	local holder = UIKit.frame(parent, name, size, pos, UIKit.WHITE, 1)
	holder.Active = false
	local z = if parent:IsA("GuiObject") then parent.ZIndex + 1 else 2
	holder.ZIndex = z
	local id = UIKit.asset("Hex_Tag")
	if id then
		local img = Instance.new("ImageLabel")
		img.Name = "Hex"
		img.BackgroundTransparency = 1
		img.Image = id
		img.ImageColor3 = color
		img.ScaleType = Enum.ScaleType.Slice
		img.SliceCenter = Rect.new(70, 60, 186, 162)
		img.SliceScale = 0.35
		img.Size = UDim2.fromScale(1, 1)
		img.ZIndex = z
		img.Active = false
		img.Parent = holder
	else
		holder.BackgroundTransparency = 0.15
		holder.BackgroundColor3 = color:Lerp(UIKit.BLACK, 0.55)
		UIKit.corner(holder, 6)
		UIKit.neonStroke(holder, 2, color)
	end
	local l = UIKit.text(holder, "Text", text, UDim2.fromScale(0.8, 0.72), UDim2.fromScale(0.1, 0.14), maxText or 18, UIKit.WHITE, 1.5)
	l.ZIndex = z + 1
	return holder
end

-- v3.0 rarity glow: coloured neon rim + soft outer glow (Glow_Rim art), used on cards, cells and reveal
function UIKit.rarityGlow(gui: GuiObject, color: Color3, strong: boolean?)
	local old = gui:FindFirstChild("RarityGlow")
	if old then old:Destroy() end
	local id = UIKit.asset("Glow_Rim")
	if id then
		local img = Instance.new("ImageLabel")
		img.Name = "RarityGlow"
		img.BackgroundTransparency = 1
		img.Image = id
		img.ImageColor3 = color
		img.ImageTransparency = if strong then 0.05 else 0.35
		img.ScaleType = Enum.ScaleType.Slice
		img.SliceCenter = Rect.new(40, 40, 88, 88)
		img.SliceScale = 0.5
		img.Size = UDim2.new(1, 20, 1, 20)
		img.Position = UDim2.fromOffset(-10, -10)
		img.ZIndex = gui.ZIndex
		img.Active = false
		img.Parent = gui
	end
	UIKit.neonStroke(gui, if strong then 3 else 2, color)
end

function UIKit.chrome(gui: GuiObject, compact: boolean?): Frame
	local old = gui:FindFirstChild("Chrome")
	if old then return old :: Frame end
	local trim = UIKit.frame(gui, "Chrome", UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4), UIKit.WHITE, 1)
	trim.Active = false
	trim.ZIndex = gui.ZIndex
	UIKit.corner(trim, if compact then 10 else 18)
	-- v3.0: thin inner neon line instead of the amber trim
	local line = UIKit.neonStroke(trim, if compact then 1.2 else 2)
	line.Transparency = if compact then 0.55 else 0.2
	if not compact and not UIKit.FROST then
		-- four small neon hexagons on the corners (never over body text or the close button)
		local corners = { { 0.012, 0.02 }, { 0.012, 0.93 }, { 0.958, 0.93 }, { 0.5 - 0.015, 0.965 } }
		for i, c in corners do
			local gem = UIKit.frame(trim, "CornerGem" .. i, UDim2.fromScale(0.03, 0.05), UDim2.fromScale(c[1], c[2]), UIKit.WHITE, 1)
			gem.ZIndex = gui.ZIndex; gem.Active = false
			local id = UIKit.asset("Hex_Tag")
			if id then
				local img = Instance.new("ImageLabel")
				img.Name = "Hex"; img.BackgroundTransparency = 1; img.Image = id; img.Size = UDim2.fromScale(1, 1)
				img.ImageColor3 = UIKit.NEON[((i - 1) % 3) + 1]; img.ZIndex = gui.ZIndex; img.Active = false; img.Parent = gem
				local ar = Instance.new("UIAspectRatioConstraint"); ar.AspectRatio = 256 / 222; ar.Parent = gem
			else
				gem.BackgroundTransparency = 0; gem.Rotation = 45
				UIKit.corner(gem, 3); UIKit.gradient(gem, { UIKit.NEON[1], UIKit.NEON[2] })
			end
		end
		-- static sparkles remain at low performance; animated ones use the shared budget
		for i = 1, 4 do
			local ember = UIKit.text(trim, "Ember" .. i, "✦", UDim2.fromScale(0.02, 0.035), UDim2.fromScale(if i % 2 == 0 then 0.968 else 0.012, 0.25 + i * 0.12), 16, UIKit.NEON[((i - 1) % 3) + 1], 1)
			ember.Active = false; ember.ZIndex = gui.ZIndex
			UIKit.idle(ember, "ember")
		end
	end
	return trim
end

function UIKit.cardChrome(gui: GuiObject, pair: Pair)
	-- v3.0 glass card: deep navy body tinted by the card colour, neon rarity rail + coloured rim
	UIKit.setGradient(gui, { pair[2]:Lerp(UIKit.GLASS, 0.72), Color3.fromRGB(12, 12, 28) })
	local ink = gui:FindFirstChildOfClass("UIStroke")
	if ink and not ink:FindFirstChildOfClass("UIGradient") then ink.Color = pair[2]:Lerp(UIKit.WHITE, 0.15); ink.Thickness = 2; ink.Transparency = 0.25 end
	UIKit.chrome(gui, true)
	local gl = UIKit.gloss(gui)
	gl.BackgroundTransparency = 0.88
	local accent = UIKit.frame(gui, "RarityRail", UDim2.new(0, 5, 0.72, 0), UDim2.fromScale(0.012, 0.14), UIKit.WHITE)
	accent.ZIndex = gui.ZIndex; accent.Active = false
	UIKit.round(accent); UIKit.gradient(accent, { pair[1]:Lerp(UIKit.WHITE, 0.3), pair[2] })
end

local slides: { [GuiObject]: any } = {}
function UIKit.slide(gui: GuiObject, destination: UDim2?)
	local old = slides[gui]
	local target = destination or (if old then old.target else gui.Position)
	if old then old.tween:Cancel() end
	gui.Position = target + UDim2.fromOffset(18, 0)
	local tween = TweenService:Create(gui, TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = target })
	local entry = { target = target, tween = tween }
	slides[gui] = entry
	tween:Play()
	task.delay(0.24, function() if slides[gui] == entry then slides[gui] = nil end end)
end

function UIKit.fadeIn(gui: GuiObject)
	-- A bounded one-shot fade, not a perpetual scan. No card/server refresh animation flicker.
	local count = 0
	for _, d in gui:GetDescendants() do
		if count >= 48 then break end
		if d:IsA("TextLabel") and d.TextTransparency < 1 then
			local original = d.TextTransparency
			d.TextTransparency = 1
			TweenService:Create(d, TweenInfo.new(0.22), { TextTransparency = original }):Play()
			count += 1
		end
	end
end

function UIKit.buyFlash(gui: GuiObject)
	if not gui.Parent then return end
	local f = UIKit.frame(gui, "BuyFlash", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Color3.fromRGB(255, 225, 135), 0.6)
	f.Active = false; f.ZIndex = gui.ZIndex + 3
	UIKit.corner(f, 10)
	TweenService:Create(f, TweenInfo.new(0.38), { BackgroundTransparency = 1 }):Play()
	task.delay(0.4, function() f:Destroy() end)
end

function UIKit.burst(parent: Instance, position: UDim2?)
	if lowFX then return end
	local cap = if touch then (limits.MobileParticles or 16) else (limits.MaxParticles or 32)
	local n = math.min(if touch then 10 else 18, cap - particleCount)
	local center = position or UDim2.fromScale(0.5, 0.48)
	for i = 1, n do
		particleCount += 1
		local c = UIKit.frame(parent, "Spark", UDim2.fromOffset(5 + i % 4, 9 + i % 5), center, if i % 2 == 0 then Color3.fromRGB(255, 192, 47) else Color3.fromRGB(208, 97, 255))
		c.ZIndex = 30; c.Active = false; c.Rotation = i * 31
		UIKit.corner(c, 2)
		local angle = i * math.pi * 2 / math.max(n, 1)
		TweenService:Create(c, TweenInfo.new(0.7 + (i % 3) * 0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = center + UDim2.fromScale(math.cos(angle) * 0.22, math.sin(angle) * 0.22 + 0.12),
			BackgroundTransparency = 1, Rotation = c.Rotation + 140,
		}):Play()
		task.delay(1.05, function() c:Destroy(); particleCount -= 1 end)
	end
end

-- UIKit.sfx("PanelOpen") plays UIKit.Sounds.PanelOpen when an id is set
-- (one cached Sound per key, local only). Empty ids are silent.
local sfxCache: { [string]: Sound } = {}
function UIKit.sfx(key: string, volume: number?)
	local id = UIKit.Sounds[key]
	if type(id) ~= "string" or id == "" then
		return
	end
	local snd = sfxCache[key]
	if not snd then
		local fresh = Instance.new("Sound")
		fresh.Name = "SFX_" .. key
		fresh.SoundId = id
		fresh.Volume = volume or 0.5
		fresh.Parent = game:GetService("SoundService")
		sfxCache[key] = fresh
		snd = fresh
	end
	pcall(function()
		game:GetService("SoundService"):PlayLocalSound(snd :: Sound)
	end)
end

-- QA diagnostics are local only.
function UIKit.fxStats(): (number, number, boolean)
	local count = 0
	for node in animated do if node.Parent then count += 1 end end
	return count, particleCount, lowFX
end

RunService.Heartbeat:Connect(function(dt: number)
	frameAverage += (math.min(dt, 0.2) - frameAverage) * math.min(1, dt * 1.5)
	-- Hysteresis avoids toggling between quality levels every frame.
	if frameAverage > 1 / (limits.LowFPS or 42) then lowFX = true
	elseif frameAverage < 1 / 52 then lowFX = false end
	clock += dt; elapsed += dt
	if elapsed < (if lowFX then 0.1 else 1 / 30) then return end
	elapsed = 0
	for node, fx in animated do
		if not node.Parent then animated[node] = nil; continue end
		if not visible(node) then continue end
		local busy = node:GetAttribute("FXBusyUntil")
		if typeof(busy) == "number" and os.clock() < busy then continue end
		if lowFX or node:GetAttribute("Disabled") == true then
			fx.scale.Scale = 1; node.Rotation = fx.rotation
			continue
		end
		local wave = math.sin(clock * (if fx.kind == "badge" then 4.8 else 2.5) + fx.phase)
		fx.scale.Scale = 1 + wave * (if fx.kind == "claim" then 0.035 elseif fx.kind == "badge" then 0.10 else 0.018)
		node.Rotation = fx.rotation + wave * (if fx.kind == "ember" then 16 elseif fx.kind == "hud" then 1.1 else 0)
		if fx.kind == "ember" and node:IsA("TextLabel") then node.TextTransparency = 0.18 + (wave + 1) * 0.22 end
		if fx.kind == "claim" then
			local gloss = node:FindFirstChild("Gloss")
			local g = gloss and gloss:FindFirstChildOfClass("UIGradient")
			if g then g.Offset = Vector2.new(((clock + fx.phase) % 2) - 1, 0) end
		end
	end
end)

-- ---------------------------------------------------------------------------
-- Frost Glass helpers
-- ---------------------------------------------------------------------------
UIKit.VIOLET = Color3.fromRGB(139, 92, 246)
UIKit.CYAN = Color3.fromRGB(56, 189, 248)
UIKit.MINT = Color3.fromRGB(52, 211, 153)
UIKit.GOLD = Color3.fromRGB(255, 200, 61)
UIKit.CORAL = Color3.fromRGB(255, 92, 124)
UIKit.CoralPair = { Color3.fromRGB(255, 120, 146), Color3.fromRGB(214, 52, 86) }
UIKit.MintPair = { Color3.fromRGB(80, 230, 172), Color3.fromRGB(16, 150, 108) }
UIKit.VioletPair = { Color3.fromRGB(160, 120, 255), Color3.fromRGB(98, 58, 214) }
UIKit.GoldPair = { Color3.fromRGB(255, 214, 90), Color3.fromRGB(240, 150, 20) }
UIKit.SkyPair = { Color3.fromRGB(96, 205, 255), Color3.fromRGB(30, 120, 220) }

-- Line icon (optional Ic_<name> asset) tinted `color`; falls back to a text glyph when the asset is missing
function UIKit.lineIcon(parent: Instance, name: string, icon: string, fallback: string, size: UDim2, pos: UDim2, color: Color3?): GuiObject
	local key = if string.sub(icon, 1, 3) == "Ic_" then icon else "Ic_" .. icon
	local obj = UIKit.icon(parent, name, key, fallback, size, pos, 30)
	if obj:IsA("ImageLabel") then
		obj.ImageColor3 = color or UIKit.WHITE
		obj.Active = false
		obj:SetAttribute("Icon", icon)
	end
	return obj
end

-- Glass HUD tile: dark glass square, rim + icon in `accent`, caption underneath. Returns the button.
function UIKit.tile(parent: Instance, name: string, icon: string, fallback: string, caption: string, accent: Color3, onClick: (() -> ())?, sound: (() -> ())?): TextButton
	local b = UIKit.button(parent, name, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), UIKit.Dark, onClick, sound)
	UIKit.aspect(b, 1)
	UIKit.neonStroke(b, 2, accent)
	b:SetAttribute("Accent", accent)
	b:SetAttribute("Icon", icon)
	local glyph = UIKit.lineIcon(b, "IconArt", icon, fallback, UDim2.fromScale(0.5, 0.46), UDim2.fromScale(0.25, 0.1), accent:Lerp(UIKit.WHITE, 0.45))
	glyph.ZIndex = b.ZIndex + 1
	local label = UIKit.text(b, "Label", caption, UDim2.fromScale(0.94, 0.22), UDim2.fromScale(0.03, 0.7), 14, UIKit.WHITE, 1.5)
	label.ZIndex = b.ZIndex + 1
	return b
end

-- small rounded info chip (income, multiplier, status). Returns the frame and its text label.
function UIKit.chip(parent: Instance, name: string, text: string, color: Color3, size: UDim2, pos: UDim2, maxText: number?): (Frame, TextLabel)
	local f = UIKit.frame(parent, name, size, pos, color:Lerp(UIKit.GLASS, 0.72), 0.12)
	UIKit.round(f)
	UIKit.border(f, 1.5, color)
	local t = UIKit.text(f, "Text", text, UDim2.fromScale(0.9, 0.78), UDim2.fromScale(0.05, 0.11), maxText or 20, color:Lerp(UIKit.WHITE, 0.4), 1.5)
	return f, t
end

-- soft drop shadow under a card / panel (decorative, never takes input)
function UIKit.shadow(parent: GuiObject): Frame
	local old = parent:FindFirstChild("Shadow")
	if old then return old :: Frame end
	local f = UIKit.frame(parent, "Shadow", UDim2.new(1, 14, 1, 14), UDim2.new(0, -7, 0, 2), UIKit.BLACK, 0.8)
	f.ZIndex = math.max(0, parent.ZIndex - 1)
	f.Active = false
	f:SetAttribute("LayoutIgnore", true)
	local c = parent:FindFirstChildOfClass("UICorner")
	UIKit.corner(f, if c then c.CornerRadius.Offset + 6 else 16)
	-- Fake a soft blur with two fainter, larger rings (no image asset needed)
	f.BackgroundTransparency = 0.88
	for i, ring in { { 10, 0.94 }, { 22, 0.97 } } do
		local g = UIKit.frame(f, "Ring" .. i, UDim2.new(1, ring[1], 1, ring[1]), UDim2.new(0, -ring[1] / 2, 0, -ring[1] / 2), UIKit.BLACK, ring[2])
		g.Active = false
		g.ZIndex = f.ZIndex
		g:SetAttribute("LayoutIgnore", true)
		UIKit.corner(g, (if c then c.CornerRadius.Offset + 6 else 16) + ring[1] / 2)
	end
	return f
end

-- open / close tween for a panel (scale pop + fade is done by the caller through a UIScale)
function UIKit.openTween(scale: UIScale)
	scale.Scale = 0.92
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

function UIKit.closeTween(scale: UIScale, done: (() -> ())?)
	TweenService:Create(scale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.94 }):Play()
	if done then task.delay(0.15, done) end
end

-- Frost Glass panel: dark glass body, rim, soft shadow and optional chrome. A UIScale child
-- named "Open" is added so callers can run openTween / closeTween.
function UIKit.panel(parent: Instance, name: string, size: UDim2, pos: UDim2, compact: boolean?): Frame
	local f = UIKit.frame(parent, name, size, pos, UIKit.GLASS, 0.18)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	UIKit.corner(f, if compact then 12 else 18)
	UIKit.border(f, 2)
	UIKit.shadow(f)
	UIKit.chrome(f, compact)
	local scale = Instance.new("UIScale")
	scale.Name = "Open"
	scale.Parent = f
	return f
end

-- Glass toast: a short-lived notification card. Parent it to a toast stack (a UIListLayout
-- frame). It fades itself out after `lifetime` seconds (default 3).
function UIKit.toast(parent: Instance, text: string, accent: Color3?, lifetime: number?): Frame
	local f = UIKit.frame(parent, "Toast", UDim2.new(1, 0, 0, 56), UDim2.fromScale(0, 0), UIKit.GLASS, 0.16)
	f.AutomaticSize = Enum.AutomaticSize.Y
	UIKit.corner(f, 14)
	UIKit.border(f, 2, accent or UIKit.RIM)
	UIKit.shadow(f)
	UIKit.neonStroke(f, 1.4, accent or UIKit.CYAN)
	local label = UIKit.text(f, "Label", text, UDim2.new(1, -24, 0, 44), UDim2.fromOffset(12, 6), 22)
	label.TextXAlignment = Enum.TextXAlignment.Left
	local life = lifetime or 3
	task.delay(life, function()
		if not f.Parent then
			return
		end
		TweenService:Create(f, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
		task.delay(0.22, function()
			if f.Parent then
				f:Destroy()
			end
		end)
	end)
	return f
end

return UIKit
