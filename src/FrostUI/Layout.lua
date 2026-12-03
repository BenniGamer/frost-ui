-- FrostUI.Layout: a reserved-zone HUD map that stays clear of Roblox core UI.
--
-- Why this works on every screen: put your ScreenGui on ScreenInsets.CoreUISafeInsets so a
-- Scale coordinate means the same spot of the safe canvas in every gui. Each widget owns a
-- reserved Scale box (its Size). UIAspectRatioConstraint only shrinks a widget INSIDE that
-- box, so boxes that never intersect give widgets that never overlap — on any resolution.
--
-- Roblox core UI that a game cannot move (thumbstick + jump on touch, chat + player list on
-- desktop) is avoided per device class:
--   compact (phones, short side <= 500 px): the menu is a horizontal strip under the currency card
--   tablet (touch, bigger): a vertical rail that ends above the thumbstick
--   desktop (no touch): chat is moved to the bottom-left; the right column starts below the player list
--
-- tests/layout.luau re-computes the real pixel rectangles for phones / tablet / PC and fails
-- on any overlap.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local Layout = {}

export type Device = { kind: string, compact: boolean, desktop: boolean, touch: boolean, vp: Vector2 }
export type Zone = { pos: UDim2, size: UDim2, anchor: Vector2 }

-- Roblox core UI estimates (px). Kept in one place so tests and the client agree.
Layout.TOPBAR_PX = 58
Layout.PLAYERLIST = { HeaderPx = 44, RowPx = 36, MarginPx = 12, WidthPx = 460 }
Layout.CHAT = { WidthPx = 380, HeightPx = 278 }

function Layout.device(): Device
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	if vp.X <= 0 or vp.Y <= 0 then
		vp = Vector2.new(1280, 720)
	end
	local touch = UserInputService.TouchEnabled
	local compact = touch and math.min(vp.X, vp.Y) <= 500
	local kind = if not touch then "desktop" elseif compact then "compact" else "tablet"
	return { kind = kind, compact = compact, desktop = not touch, touch = touch, vp = vp }
end

local function canvasH(dev: Device): number
	return math.max(1, dev.vp.Y - Layout.TOPBAR_PX)
end

-- Desktop: where the right column may start (Scale of the canvas height) so it stays below the player list.
function Layout.rightTop(dev: Device, playerCount: number?): number
	if not dev.desktop then
		return 0.03
	end
	local n = math.max(1, playerCount or #Players:GetPlayers())
	local pl = Layout.PLAYERLIST
	local px = pl.HeaderPx + pl.RowPx * n + pl.MarginPx
	return math.clamp(px / canvasH(dev) + 0.035, 0.03, 0.6)
end

-- Desktop only: move Roblox's chat window to the bottom-left, away from the currency card + menu.
function Layout.moveChat(dev: Device)
	if not dev.desktop then
		return
	end
	pcall(function()
		local tcs = game:GetService("TextChatService")
		local win = tcs:FindFirstChildOfClass("ChatWindowConfiguration")
		if win then
			win.VerticalAlignment = Enum.VerticalAlignment.Bottom
			win.HorizontalAlignment = Enum.HorizontalAlignment.Left
		end
	end)
end

local CHAT_TOP_MARGIN = 0.012

local function chatTop(dev: Device): number
	return (dev.vp.Y - 8 - Layout.CHAT.HeightPx - Layout.TOPBAR_PX) / canvasH(dev)
end

-- Bottom (Scale of canvas height) the vertical rail may reach: above chat (PC) / thumbstick (tablet).
local function railBottom(dev: Device): number
	if dev.desktop then
		return chatTop(dev) - CHAT_TOP_MARGIN
	end
	return (dev.vp.Y - 260 - Layout.TOPBAR_PX) / canvasH(dev) - CHAT_TOP_MARGIN
end

-- Frost Glass starter zone map (Scale of the safe canvas): { pos, size, anchor }.
-- Replace or extend this in your game; keep the boxes from intersecting and the overlap
-- tests will stay green. Names are generic on purpose.
--   Currency  top-left card
--   Chip      a small pill next to (or under) the card
--   Event + Banner  a two-halves strip meeting at the centre line
--   Menu      rail of tiles (vertical on PC/tablet, one row on phones)
--   Drawer    overflow panel next to the rail
--   Tracker + Goal + Secondary + Action   right column (Action is the big round button)
--   Toasts, Status, Boost, Hint, Tray, Overlay
function Layout.zones(dev: Device, playerCount: number?): { [string]: Zone }
	local z = {}
	local function put(name: string, x: number, y: number, w: number, h: number, ax: number?, ay: number?)
		z[name] = { pos = UDim2.fromScale(x, y), size = UDim2.fromScale(w, h), anchor = Vector2.new(ax or 0, ay or 0) }
	end
	put("Status", 0.5, 0.125, 0.3, 0.055, 0.5)
	put("Boost", 0.5, 0.19, 0.17, 0.05, 0.5)
	put("Hint", 0.5, 0.26, 0.42, 0.075, 0.5)
	put("Toasts", 0.5, 0.85, 0.44, 0.3, 0.5, 1)
	put("Tray", 0.5, 0.985, 0.4, 0.105, 0.5, 1)
	if dev.compact then
		put("Currency", 0.012, 0.01, 0.27, 0.2)
		put("Chip", 0.012, 0.425, 0.13, 0.1)
		put("ChipPopup", 0.15, 0.425, 0.09, 0.07)
		put("Event", 0.497, 0.012, 0.15, 0.1, 1)
		put("Banner", 0.503, 0.012, 0.15, 0.1)
		put("Boost", 0.5, 0.182, 0.17, 0.05, 0.5)
		put("Menu", 0.012, 0.235, 0.44, 0.15)
		put("Drawer", 0.28, 0.4, 0.46, 0.46)
		put("Hint", 0.47, 0.285, 0.31, 0.09)
		put("Overlay", 0.5, 0.4, 0.38, 0.2, 0.5)
		put("EventCard", 0.5, 0.4, 0.24, 0.11, 0.5)
	else
		put("Currency", 0.012, 0.01, 0.235, 0.13)
		put("Chip", 0.255, 0.022, 0.07, 0.065)
		put("ChipPopup", 0.255, 0.092, 0.11, 0.045)
		put("Event", 0.497, 0.012, 0.17, 0.07, 1)
		put("Banner", 0.503, 0.012, 0.17, 0.07)
		put("Overlay", 0.5, 0.36, 0.38, 0.2, 0.5)
		put("EventCard", 0.5, 0.36, 0.24, 0.11, 0.5)
		local top = 0.165
		local bottom = math.clamp(railBottom(dev), top + 0.3, top + 0.52)
		put("Menu", 0.012, top, 0.07, bottom - top)
		put("Drawer", 0.075, top, 0.26, math.max(0.3, bottom - top))
		if dev.desktop then
			local rt = Layout.rightTop(dev, playerCount)
			local f = math.clamp((0.95 - rt) / 0.43, 0.5, 1)
			put("Tracker", 0.988, rt, 0.15 * f, 0.085 * f, 1)
			put("Goal", 0.988, rt + 0.095 * f, 0.15 * f, 0.09 * f, 1)
			put("Secondary", 0.95, 0.96 - 0.16 * f, 0.07 * f, 0.075 * f, 0.5, 1)
			put("Action", 0.95, 0.96, 0.08 * f, 0.15 * f, 0.5, 1)
			put("Toasts", 0.5, 0.85, 0.34, 0.3, 0.5, 1)
			local listLeft = (dev.vp.X - Layout.PLAYERLIST.WidthPx) / math.max(1, dev.vp.X) - 0.012
			local listBottom = rt - 0.035
			local minLeft = 0.335
			for _, name in { "Status", "Boost", "Hint", "Overlay", "EventCard" } do
				local zone = z[name]
				local w = zone.size.X.Scale
				if zone.pos.Y.Scale < listBottom and 0.5 + w / 2 > listLeft then
					w = math.min(w, listLeft - minLeft)
					local cx = math.clamp(0.5, minLeft + w / 2, listLeft - w / 2)
					zone.pos = UDim2.fromScale(cx, zone.pos.Y.Scale)
					zone.size = UDim2.fromScale(w, zone.size.Y.Scale)
				end
			end
			local half = z.Event.size.X.Scale
			if 0.5 + half > listLeft then
				half = math.max(0.1, math.min(half, (listLeft - minLeft) / 2))
				local cx = math.clamp(0.5, minLeft + half, listLeft - half)
				z.Event.pos = UDim2.fromScale(cx - 0.003, 0.012)
				z.Event.size = UDim2.fromScale(half, 0.07)
				z.Banner.pos = UDim2.fromScale(cx + 0.003, 0.012)
				z.Banner.size = UDim2.fromScale(half, 0.07)
			end
		end
	end
	if dev.touch then
		put("Tracker", 0.988, 0.01, 0.2, 0.14, 1)
		put("Goal", 0.988, 0.17, 0.2, 0.1, 1)
		put("Secondary", 0.9, 0.42, 0.1, 0.14, 1, 1)
		put("Action", 0.93, 0.7, 0.15, 0.27, 1, 1)
		if not dev.compact then
			put("Secondary", 0.9, 0.44, 0.1, 0.14, 1, 1)
			put("Action", 0.93, 0.7, 0.15, 0.27, 1, 1)
		end
	end
	return z
end

-- Desktop: hide the player list while a modal panel is open so it cannot cover the close button.
function Layout.showPlayerList(dev: Device, on: boolean)
	if not dev.desktop then
		return
	end
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, on)
	end)
end

function Layout.canvas(gui: GuiBase2d?, dev: Device): Vector2
	local ok, abs = pcall(function()
		return if gui then gui.AbsoluteSize else Vector2.zero
	end)
	if ok and typeof(abs) == "Vector2" and abs.X > 0 and abs.Y > 0 then
		return abs
	end
	return Vector2.new(dev.vp.X, math.max(1, dev.vp.Y - Layout.TOPBAR_PX))
end

local function realW(zone: Zone, aspect: number, c: Vector2): number
	local w = zone.size.X.Scale * c.X
	local h = zone.size.Y.Scale * c.Y
	if h > 0 and w / h > aspect then
		w = h * aspect
	end
	return w / math.max(1, c.X)
end

-- Where a centred menu panel may go. Returns centre X and maximum width (Scale of the canvas).
function Layout.panelBox(dev: Device, c: Vector2): (number, number)
	local z = Layout.zones(dev)
	local _, _, _, menuAspect = Layout.menuGrid(dev)
	local left
	if dev.compact then
		left = z.Currency.pos.X.Scale + realW(z.Currency, 3.5, c)
	else
		left = z.Menu.pos.X.Scale + realW(z.Menu, menuAspect, c)
	end
	local right = 0.988
	if dev.touch then
		right = math.min(0.8, z.Action.pos.X.Scale - 0.09)
	end
	left += 0.012
	right -= 0.02
	return (left + right) / 2, math.max(0.3, right - left)
end

function Layout.fitPanel(panel: GuiObject, wantW: number, gui: GuiBase2d?)
	local dev = Layout.device()
	local cx, maxW = Layout.panelBox(dev, Layout.canvas(gui, dev))
	panel.Position = UDim2.new(cx, 0, panel.Position.Y.Scale, panel.Position.Y.Offset)
	panel.Size = UDim2.new(math.min(wantW, maxW), 0, panel.Size.Y.Scale, panel.Size.Y.Offset)
end

-- Rail grid per device. Returns cell size, padding, cells per line, aspect (w/h of the rail frame).
function Layout.menuGrid(dev: Device): (UDim2, UDim2, number, number)
	if dev.compact then
		return UDim2.fromScale(0.139, 1), UDim2.fromScale(0.031, 0), 6, 7.19
	end
	return UDim2.fromScale(1, 0.148), UDim2.fromScale(0, 0.022), 1, 0.148
end

function Layout.apply(obj: GuiObject?, zoneName: string, dev: Device?): boolean
	if not obj then
		return false
	end
	local z = Layout.zones(dev or Layout.device())[zoneName]
	if not z then
		return false
	end
	obj.AnchorPoint = z.anchor
	obj.Position = z.pos
	obj.Size = z.size
	return true
end

-- Re-run `fn` whenever the screen shape or the player count (desktop player list height) changes.
-- Event driven (no polling loop); a burst of events runs `fn` once, deferred, never re-entrantly.
function Layout.watch(fn: () -> ())
	local pending = false
	local function schedule()
		if pending then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			fn()
		end)
	end
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(schedule)
	end
	Players.PlayerAdded:Connect(schedule)
	Players.PlayerRemoving:Connect(schedule)
	pcall(function()
		UserInputService.LastInputTypeChanged:Connect(schedule)
	end)
end

return Layout
