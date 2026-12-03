-- FrostUI.Button: one look and feel for every button (HUD tiles, shop cards, close buttons).
--   * look: optional 9-slice art per colour (Assets.Btn_<Color>); procedural fallback is a
--     gradient + thin rim + lip + gloss (Frost Glass default, ArtSkins = false)
--   * feel: hover grow 1.05, press squash 0.95 with a Back bounce, optional click sound
--   * touch: invisible hit strips grow any button smaller than MinTouch (48 px) without
--     covering the button itself, so its own input still works
-- Everything decorative is input-transparent; one UIScale ("Press") per button.
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local Assets: { [string]: string } = {}
local Style: any = { ArtSkins = false, MinTouch = 48, PressScale = 0.95, HoverScale = 1.05, ClickVolume = 0.45 }

local Button = {}
Button.MIN_TOUCH = Style.MinTouch or 48
Button.PRESS = Style.PressScale or 0.95
Button.HOVER = Style.HoverScale or 1.05
Button.SLICE = Rect.new(48, 48, 208, 66) -- Btn_* art is 256x128
Button.COLORS = { "Green", "Blue", "Red", "Yellow", "Orange", "Purple", "Grey", "Cyan", "Pink" }

export type Pair = { Color3 }

-- palette pairs registered by UIKit (identity match first, then nearest colour)
local registry: { [Pair]: string } = {}
local named: { [string]: Pair } = {}
function Button.register(name: string, pair: Pair)
	registry[pair] = name
	named[name] = pair
end

local function dist(a: Color3, b: Color3): number
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B)
end

-- "Green" / "Blue" / ... or nil when the pair is a custom colour with no close palette match
function Button.colorName(pair: Pair?): string?
	if not pair then
		return nil
	end
	local hit = registry[pair]
	if hit then
		return hit
	end
	local best, bestD = nil, 0.42
	for name, p in named do
		local d = dist(p[1], pair[1]) + dist(p[2], pair[2])
		if d < bestD then
			best, bestD = name, d
		end
	end
	return best
end

function Button.art(colorName: string?): string?
	if not colorName then
		return nil
	end
	-- Frost Glass: procedural gradient buttons (thin rim, soft lip). Set ButtonStyle.ArtSkins = true to use Btn_* art.
	if Style.ArtSkins ~= true then
		return nil
	end
	local id = Assets["Btn_" .. colorName]
	if type(id) ~= "string" or id == "" then
		return nil
	end
	return if string.match(id, "^%d+$") then "rbxassetid://" .. id else id
end

-- 9-slice rim scaled to the button height so small phone buttons never squash their corners
function Button.fitSlice(img: any, host: GuiObject)
	local function fit()
		local h = host.AbsoluteSize.Y
		img.SliceScale = if h > 0 then math.clamp(h / 128 * 0.95, 0.16, 0.75) else 0.4
	end
	fit()
	host:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
end

-- the shared click: soft built-in tick, slightly randomised pitch so rapid taps don't drone
local clickSound = Instance.new("Sound")
clickSound.Name = "Frost_ButtonClick"
clickSound.SoundId = ""
clickSound.Volume = Style.ClickVolume or 0.45
clickSound.Parent = SoundService
Button.clicks = 0
function Button.playClick()
	Button.clicks += 1
	if clickSound.SoundId ~= "" then
		clickSound.PlaybackSpeed = 1.15 + math.random() * 0.15
		SoundService:PlayLocalSound(clickSound)
	end
end

local function decor(gui: GuiObject, name: string, size: UDim2, pos: UDim2, color: Color3, transparency: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.Active = false
	f.ZIndex = math.max(1, gui.ZIndex)
	f.Parent = gui
	return f
end

-- Apply the premium look. pair = UIKit palette pair (or any {top, bottom}).
function Button.style(b: GuiButton, pair: Pair)
	b:SetAttribute("FrostButton", true)
	Button.setColor(b, pair)
end

function Button.setColor(b: GuiButton, pair: Pair)
	local cname = Button.colorName(pair)
	b:SetAttribute("BtnColor", cname or "Custom")
	local grad = b:FindFirstChildOfClass("UIGradient")
	if grad then
		-- three-stop body: bright top, saturated middle, deeper base
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, pair[1]:Lerp(Color3.new(1, 1, 1), 0.12)),
			ColorSequenceKeypoint.new(0.55, pair[1]:Lerp(pair[2], 0.6)),
			ColorSequenceKeypoint.new(1, pair[2]),
		})
	end
	local stroke = b:FindFirstChildOfClass("UIStroke")
	if stroke then
		-- Light translucent rim in the button's own colour instead of a black outline
		stroke.Color = pair[1]:Lerp(Color3.new(1, 1, 1), 0.55)
		stroke.Transparency = 0.45
		stroke.Thickness = 1.2
	end
	local lip = b:FindFirstChild("Lip")
	local art = Button.art(cname)
	local skin = b:FindFirstChild("Art")
	if art and b:IsA("TextButton") then
		if not (skin and skin:IsA("ImageLabel")) then
			local img = Instance.new("ImageLabel")
			img.Name = "Art"
			img.BackgroundTransparency = 1
			img.Size = UDim2.fromScale(1, 1)
			img.ZIndex = 0 -- below every sibling (labels, icons, gloss)
			img.Active = false
			img.ScaleType = Enum.ScaleType.Slice
			img.SliceCenter = Button.SLICE
			img.Parent = b
			Button.fitSlice(img, b)
			skin = img
		end
		local img = skin :: ImageLabel
		img.Image = art
		img:SetAttribute("BtnArt", true)
		b.BackgroundTransparency = 1
		if stroke then stroke.Enabled = false end
		if grad then grad.Enabled = false end
		if lip then (lip :: Frame).Visible = false end
		local gloss = b:FindFirstChild("Gloss")
		if gloss and gloss:IsA("Frame") and b:GetAttribute("FXReady") ~= true then
			gloss.BackgroundTransparency = 1 -- art has its own gloss
		end
	else
		if skin and skin:IsA("ImageLabel") and skin:GetAttribute("BtnArt") == true then
			skin:Destroy()
			b.BackgroundTransparency = 0
			if stroke then stroke.Enabled = true end
			if grad then grad.Enabled = true end
		end
		if b:IsA("TextButton") and b.BackgroundTransparency < 1 and b:GetAttribute("NoLip") ~= true then
			-- procedural bevel lip (3D bottom edge)
			local l = lip or decor(b, "Lip", UDim2.new(1, -6, 0.16, 0), UDim2.new(0, 3, 0.8, 0), Color3.new(0, 0, 0), 0.72)
			if not lip then
				local c = Instance.new("UICorner")
				c.CornerRadius = UDim.new(0, 8)
				c.Parent = l
			end
			(l :: Frame).Visible = true;
			(l :: Frame).BackgroundColor3 = pair[2]:Lerp(Color3.new(0, 0, 0), 0.5)
		end
	end
end

-- Invisible hit strips around buttons that are smaller than MIN_TOUCH on the real screen.
local function scaleOf(gui: Instance): number
	local s = 1
	local node: Instance? = gui.Parent
	while node do
		local sc = node:FindFirstChildOfClass("UIScale")
		if sc then s *= sc.Scale end
		if node:IsA("LayerCollector") then break end
		node = node.Parent
	end
	return math.max(s, 0.05)
end

function Button.ensureTouch(b: GuiButton, activate: () -> (), press: (() -> ())?, release: (() -> ())?)
	local function strip(name: string): TextButton
		local s = b:FindFirstChild(name)
		if s and s:IsA("TextButton") then
			return s
		end
		local t = Instance.new("TextButton")
		t.Name = name
		t.Text = ""
		t.BackgroundTransparency = 1
		t.AutoButtonColor = false
		t.BorderSizePixel = 0
		t.ZIndex = math.max(1, b.ZIndex)
		t.Selectable = false
		t.Parent = b
		t.Activated:Connect(activate)
		if press then t.MouseButton1Down:Connect(press) end
		if release then t.MouseButton1Up:Connect(release) end
		return t
	end
	-- Never grow into a neighbouring button: each side stops halfway to the closest visible
	-- sibling button (two padded buttons can never steal each other's taps).
	local function absPos(o: GuiObject): Vector2
		local ok, v = pcall(function()
			return o.AbsolutePosition
		end)
		return if ok and typeof(v) == "Vector2" then v else Vector2.zero
	end
	local function room(): (number, number, number, number)
		local inf = math.huge
		local l, r, t, bt = inf, inf, inf, inf
		local parent = b.Parent
		if not parent then
			return l, r, t, bt
		end
		local p0, s0 = absPos(b), b.AbsoluteSize
		-- neighbours: siblings, plus the children of the parent's siblings (e.g. a row above / below)
		local near: { Instance } = parent:GetChildren()
		local grand = parent.Parent
		if parent:IsA("GuiObject") and grand and grand:IsA("GuiObject") then
			for _, uncle in grand:GetChildren() do
				if uncle ~= parent and uncle:IsA("GuiObject") and uncle.Visible then
					for _, c in uncle:GetChildren() do
						table.insert(near, c)
					end
				end
			end
		end
		for _, o in near do
			if o ~= b and (o:IsA("GuiButton") or o:IsA("TextBox")) and (o :: GuiObject).Visible then
				local p1, s1 = absPos(o :: GuiObject), (o :: GuiObject).AbsoluteSize
				if s1.X > 0 and s1.Y > 0 then
					local overlapY = p1.Y < p0.Y + s0.Y and p0.Y < p1.Y + s1.Y
					local overlapX = p1.X < p0.X + s0.X and p0.X < p1.X + s1.X
					if overlapY then
						if p1.X >= p0.X + s0.X then r = math.min(r, (p1.X - (p0.X + s0.X)) / 2) end
						if p1.X + s1.X <= p0.X then l = math.min(l, (p0.X - (p1.X + s1.X)) / 2) end
					end
					if overlapX then
						if p1.Y >= p0.Y + s0.Y then bt = math.min(bt, (p1.Y - (p0.Y + s0.Y)) / 2) end
						if p1.Y + s1.Y <= p0.Y then t = math.min(t, (p0.Y - (p1.Y + s1.Y)) / 2) end
					end
				end
			end
		end
		return l, r, t, bt
	end
	local function update()
		local abs = b.AbsoluteSize
		if abs.X <= 0 or abs.Y <= 0 or not b.Visible then
			return
		end
		local k = scaleOf(b)
		local wantX = math.max(0, Button.MIN_TOUCH - abs.X) / 2
		local wantY = math.max(0, Button.MIN_TOUCH - abs.Y) / 2
		local rl, rr, rt, rb = room()
		local el, er = math.min(wantX, rl) / k, math.min(wantX, rr) / k
		local et, eb = math.min(wantY, rt) / k, math.min(wantY, rb) / k
		if et > 0.5 or eb > 0.5 then
			local top, bottom = strip("HitTop"), strip("HitBottom")
			top.Size = UDim2.new(1, el + er, 0, et); top.Position = UDim2.new(0, -el, 0, -et)
			bottom.Size = UDim2.new(1, el + er, 0, eb); bottom.Position = UDim2.new(0, -el, 1, 0)
		end
		if el > 0.5 or er > 0.5 then
			local left, right = strip("HitLeft"), strip("HitRight")
			left.Size = UDim2.new(0, el, 1, 0); left.Position = UDim2.new(0, -el, 0, 0)
			right.Size = UDim2.new(0, er, 1, 0); right.Position = UDim2.new(1, 0, 0, 0)
		end
		b:SetAttribute("TouchPadded", el > 0.5 or er > 0.5 or et > 0.5 or eb > 0.5)
	end
	b:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	if not b:FindFirstAncestorWhichIsA("ScrollingFrame") then
		-- Re-layout moves neighbours (not inside lists: scrolling would re-run this every frame)
		b:GetPropertyChangedSignal("AbsolutePosition"):Connect(update)
	end
	update()
end

-- Hover/press/tap feel + click sound. Reuses an existing UIScale so idle/punch FX share one scale.
function Button.wire(b: GuiButton, onClick: (() -> ())?, onPressSound: (() -> ())?)
	local scale = b:FindFirstChildOfClass("UIScale")
	if not scale then
		local s = Instance.new("UIScale")
		s.Name = "Press"
		s.Parent = b
		scale = s
	end
	local sc = scale :: UIScale
	b:SetAttribute("FrostButton", true)
	local hovering = false
	local function busy() b:SetAttribute("FXBusyUntil", os.clock() + 0.45) end
	local function tweenTo(v: number, t: number, style: Enum.EasingStyle)
		TweenService:Create(sc, TweenInfo.new(t, style, Enum.EasingDirection.Out), { Scale = v }):Play()
	end
	local function rest(): number
		return if hovering then Button.HOVER else 1
	end
	local function press()
		busy()
		tweenTo(Button.PRESS, 0.06, Enum.EasingStyle.Quad)
	end
	local function release()
		busy()
		tweenTo(rest(), 0.28, Enum.EasingStyle.Back)
	end
	local function activate()
		if b:GetAttribute("Disabled") == true then
			return
		end
		busy()
		-- touch taps fire Activated without hover: quick squash-and-bounce
		sc.Scale = Button.PRESS - 0.02
		tweenTo(rest(), 0.3, Enum.EasingStyle.Back)
		if onPressSound then
			onPressSound()
		else
			Button.playClick()
		end
		if onClick then
			onClick()
		end
	end
	b.MouseEnter:Connect(function()
		busy()
		hovering = true
		tweenTo(Button.HOVER, 0.12, Enum.EasingStyle.Quad)
	end)
	b.MouseLeave:Connect(function()
		busy()
		hovering = false
		tweenTo(1, 0.12, Enum.EasingStyle.Quad)
	end)
	b.MouseButton1Down:Connect(press)
	b.MouseButton1Up:Connect(release)
	b.Activated:Connect(activate)
	Button.ensureTouch(b, activate, press, release)
	return sc
end

-- Icon + label layout: a white glyph (Assets[iconKey]) on the left, label shifted right.
function Button.addIcon(b: GuiButton, iconKey: string, sizeScale: number?): ImageLabel?
	local id = Assets[iconKey]
	if type(id) ~= "string" or id == "" then
		return nil
	end
	local old = b:FindFirstChild("BtnIcon")
	if old then old:Destroy() end
	local s = sizeScale or 0.78
	local img = Instance.new("ImageLabel")
	img.Name = "BtnIcon"
	img.BackgroundTransparency = 1
	img.Image = id
	img.ScaleType = Enum.ScaleType.Fit
	img.AnchorPoint = Vector2.new(0, 0.5)
	img.Size = UDim2.fromScale(s, s)
	img.Position = UDim2.fromScale(0.05, 0.45)
	img.ZIndex = b.ZIndex + 1
	img.Active = false
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.DominantAxis = Enum.DominantAxis.Height
	ar.Parent = img
	img.Parent = b
	local label = b:FindFirstChild("Label") or b:FindFirstChild("Name")
	if label and label:IsA("TextLabel") then
		local h = b.AbsoluteSize
		local iconW = if h.X > 0 then math.min(0.45, (h.Y * s) / h.X + 0.06) else 0.3
		label.Position = UDim2.new(iconW + 0.02, 0, label.Position.Y.Scale, label.Position.Y.Offset)
		label.Size = UDim2.new(math.max(0.3, 0.95 - iconW - 0.02), 0, label.Size.Y.Scale, label.Size.Y.Offset)
	end
	return img
end

function Button.configure(opts: any)
	if not opts then
		return
	end
	if opts.Assets then
		Assets = opts.Assets
	end
	if opts.Sounds then
		local id = opts.Sounds.ButtonClick or opts.Sounds.Click
		if type(id) == "string" then
			clickSound.SoundId = id
		end
	end
	if opts.ButtonStyle then
		for k, v in opts.ButtonStyle do
			Style[k] = v
		end
		Button.MIN_TOUCH = Style.MinTouch or Button.MIN_TOUCH
		Button.PRESS = Style.PressScale or Button.PRESS
		Button.HOVER = Style.HoverScale or Button.HOVER
		if Style.ClickVolume then
			clickSound.Volume = Style.ClickVolume
		end
	end
end

return Button
