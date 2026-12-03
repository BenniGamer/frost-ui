-- Example LocalScript: a tiny Frost Glass HUD using the starter zone map.
-- Sync this repo with Rojo, then play. The six menu tiles and the action button
-- print to the output when clicked; a toast confirms the click.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local FrostUI = require(ReplicatedStorage:WaitForChild("FrostUI"))
local Layout = FrostUI.Layout

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local ui = Instance.new("ScreenGui")
ui.Name = "FrostUIExample"
ui.ResetOnSpawn = false
ui.IgnoreGuiInset = false
ui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
ui.Parent = playerGui

local TILES = {
	{ "Shop", "Bag", "★", FrostUI.CYAN },
	{ "Bag", "Box", "▣", FrostUI.MINT },
	{ "Index", "Book", "☰", FrostUI.VIOLET },
	{ "Quests", "Flag", "⚑", FrostUI.GOLD },
	{ "Upgrade", "Spin", "↻", FrostUI.CORAL },
	{ "More", "Dots", "•••", FrostUI.RIM },
}

local function toast(text, accent)
	local stack = ui:FindFirstChild("Toasts")
	if stack then
		FrostUI.toast(stack, text, accent or FrostUI.CYAN, 2.5)
	end
end

local widgets = {}

local function mount()
	local dev = Layout.device()
	Layout.moveChat(dev)
	local zones = Layout.zones(dev)

	local function zoneFrame(name, transparency)
		local z = zones[name]
		if not z then
			return nil
		end
		local f = widgets[name]
		if not f then
			f = FrostUI.frame(ui, name, z.size, z.pos, FrostUI.GLASS, transparency or 0.2)
			FrostUI.corner(f, 14)
			FrostUI.border(f)
			FrostUI.shadow(f)
			widgets[name] = f
		end
		Layout.apply(f, name, dev)
		return f
	end

	local currency = zoneFrame("Currency", 0.16)
	if currency and not currency:FindFirstChild("Label") then
		FrostUI.text(currency, "Label", "12,480", UDim2.fromScale(0.86, 0.45), UDim2.fromScale(0.07, 0.28), 28)
		FrostUI.text(currency, "Sub", "coins", UDim2.fromScale(0.86, 0.28), UDim2.fromScale(0.07, 0.62), 16, FrostUI.RIM)
	end

	zoneFrame("Chip", 0.2)
	zoneFrame("Event", 0.18)
	zoneFrame("Banner", 0.18)
	local ev = widgets.Event
	if ev and not ev:FindFirstChild("Label") then
		FrostUI.text(ev, "Label", "EVENT", UDim2.fromScale(0.9, 0.7), UDim2.fromScale(0.05, 0.15), 18)
	end
	local banner = widgets.Banner
	if banner and not banner:FindFirstChild("Label") then
		FrostUI.text(banner, "Label", "LIVE", UDim2.fromScale(0.9, 0.7), UDim2.fromScale(0.05, 0.15), 18, FrostUI.CYAN)
	end

	local menu = zoneFrame("Menu", 1)
	if menu then
		for _, c in menu:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local cell, pad, _cols = Layout.menuGrid(dev)
		local list = Instance.new("UIListLayout")
		list.FillDirection = if dev.compact then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		list.Padding = if dev.compact then pad.X else pad.Y
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = menu
		for i, spec in TILES do
			local tile = FrostUI.tile(menu, spec[1], spec[2], spec[3], spec[1], spec[4], function()
				toast(spec[1] .. " opened", spec[4])
			end)
			tile.Size = cell
			tile.LayoutOrder = i
		end
	end

	local toasts = zoneFrame("Toasts", 1)
	if toasts then
		toasts.BackgroundTransparency = 1
		local stroke = toasts:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Enabled = false
		end
		if not toasts:FindFirstChildOfClass("UIListLayout") then
			local list = Instance.new("UIListLayout")
			list.FillDirection = Enum.FillDirection.Vertical
			list.VerticalAlignment = Enum.VerticalAlignment.Bottom
			list.Padding = UDim.new(0, 8)
			list.Parent = toasts
		end
	end

	local action = zoneFrame("Action", 0.05)
	if action then
		FrostUI.aspect(action, 1)
		FrostUI.round(action)
		FrostUI.neonStroke(action, 2, FrostUI.CYAN)
		if not action:FindFirstChild("Label") then
			FrostUI.text(action, "Label", "GO", UDim2.fromScale(0.8, 0.4), UDim2.fromScale(0.1, 0.3), 28)
			FrostUI.button(action, "Hit", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), FrostUI.SkyPair, function()
				toast("Action!", FrostUI.CYAN)
			end).BackgroundTransparency = 1
		end
	end
	local secondary = zoneFrame("Secondary", 0.15)
	if secondary then
		FrostUI.aspect(secondary, 1)
		FrostUI.round(secondary)
	end
	zoneFrame("Tracker", 0.2)
	zoneFrame("Goal", 0.2)
end

mount()
Layout.watch(mount)
toast("FrostUI is ready", FrostUI.CYAN)
