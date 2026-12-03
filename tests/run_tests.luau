--!nocheck
-- Headless FrostUI tests. Run from the repo root:
--   lune run tests/run_tests.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance = roblox.Instance
local Enum = roblox.Enum
local UDim2 = roblox.UDim2
local H = require("./harness")
local LayoutAudit = require("./layout")

H.boot()
local FrostUI = H.require(H.FrostUI)
local Layout = FrostUI.Layout
local Panels = FrostUI.Panels

local results = { pass = 0, fail = 0, failures = {} }

local function check(cond, msg)
	if not cond then
		error("ASSERT: " .. msg, 2)
	end
end

local function test(name, fn)
	H.errors = {}
	local ok, err = pcall(fn)
	H.runQueue()
	if ok and #H.errors == 0 then
		results.pass += 1
		print("PASS  " .. name)
	else
		results.fail += 1
		local msg = if ok then table.concat(H.errors, "\n") else tostring(err)
		table.insert(results.failures, name .. ": " .. msg)
		print("FAIL  " .. name)
		print("      " .. msg)
	end
end

-- Widgets that belong on the always-visible HUD. Modal / temporary surfaces stay hidden
-- so the overlap audit is about the standing layout, not an open drawer or overlay.
local HUD_WIDGETS = { "Currency", "Chip", "Event", "Banner", "Menu", "Tracker", "Goal", "Secondary", "Action", "Status", "Boost", "Toasts", "Tray" }

local function buildHud(playerGui, dev)
	local ui = Instance.new("ScreenGui")
	ui.Name = "MainUI"
	ui.Enabled = true
	pcall(function()
		ui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	end)
	ui.Parent = playerGui
	local zones = Layout.zones(dev)
	for _, name in HUD_WIDGETS do
		local z = zones[name]
		if z then
			local f = FrostUI.frame(ui, name, z.size, z.pos, FrostUI.GLASS, 0.2)
			f.AnchorPoint = z.anchor
			f.Visible = true
			FrostUI.corner(f, 12)
			FrostUI.border(f)
			-- Action / Secondary are round buttons: they shrink inside their reserved box.
			if name == "Action" or name == "Secondary" then
				FrostUI.aspect(f, 1)
				FrostUI.round(f)
			end
		end
	end
	-- six menu tiles, so the rail itself is exercised
	local menu = ui:FindFirstChild("Menu")
	if menu then
		local cell, pad, cols = Layout.menuGrid(dev)
		local list = Instance.new("UIListLayout")
		list.FillDirection = if dev.compact then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		list.Padding = if dev.compact then pad.X else pad.Y
		list.Parent = menu
		for i = 1, 6 do
			local tile = FrostUI.tile(menu, "Tile" .. i, "Star", "★", "ITEM", FrostUI.CYAN)
			tile.Size = cell
			tile.LayoutOrder = i
		end
	end
	return ui
end

test("kit loads and exposes Frost Glass API", function()
	check(FrostUI.FROST == true, "FROST flag")
	check(typeof(FrostUI.GLASS) == "Color3", "GLASS colour")
	check(type(FrostUI.button) == "function", "button")
	check(type(FrostUI.panel) == "function", "panel")
	check(type(FrostUI.toast) == "function", "toast")
	check(type(FrostUI.shadow) == "function", "shadow")
	check(type(FrostUI.openTween) == "function", "openTween")
	check(type(FrostUI.closeTween) == "function", "closeTween")
	check(type(FrostUI.tile) == "function", "tile")
	check(type(FrostUI.configure) == "function", "configure")
	check(FrostUI.Layout ~= nil, "Layout")
	check(FrostUI.Panels ~= nil, "Panels")
	check(FrostUI.Button ~= nil, "Button")
	-- no baked-in art or sound ids
	local n = 0
	for _ in FrostUI.Assets do
		n += 1
	end
	check(n == 0, "Assets start empty")
	n = 0
	for _ in FrostUI.Sounds do
		n += 1
	end
	check(n == 0, "Sounds start empty")
end)

test("configure registers optional assets without inventing ids", function()
	FrostUI.configure({ Assets = { Ic_Star = "rbxassetid://1" }, Sounds = { PanelOpen = "" } })
	check(FrostUI.Assets.Ic_Star == "rbxassetid://1", "asset stored")
	check(FrostUI.asset("Ic_Star") == "rbxassetid://1", "asset() prefix stays intact")
	check(FrostUI.asset("missing") == nil, "missing asset is nil")
	FrostUI.configure({ Assets = {}, Sounds = {} })
end)

test("builds a glass panel, button, shadow and toast", function()
	local player = H.addPlayer("Tester", 1)
	local sg = Instance.new("ScreenGui")
	sg.Name = "Demo"
	sg.Parent = player.PlayerGui
	local panel = FrostUI.panel(sg, "Shop", UDim2.fromScale(0.5, 0.6), UDim2.fromScale(0.5, 0.5))
	check(panel ~= nil and panel.Name == "Shop", "panel")
	check(panel:FindFirstChild("Shadow") ~= nil, "shadow")
	check(panel:FindFirstChild("Chrome") ~= nil, "chrome")
	check(panel:FindFirstChild("Open") ~= nil and panel.Open:IsA("UIScale"), "open scale")
	local btn = FrostUI.button(panel, "Buy", UDim2.fromScale(0.4, 0.12), UDim2.fromScale(0.3, 0.8), FrostUI.Blue, function() end)
	check(btn ~= nil and btn:IsA("TextButton"), "button")
	check(btn:GetAttribute("FrostButton") == true, "FrostButton attribute")
	local toast = FrostUI.toast(sg, "Hello from FrostUI", FrostUI.CYAN, 1)
	check(toast ~= nil and toast:FindFirstChild("Label") ~= nil, "toast")
	FrostUI.openTween(panel.Open)
	H.advance(0.3)
	check(panel.Open.Scale == 1, "open tween snapped to 1")
	local closed = false
	FrostUI.closeTween(panel.Open, function()
		closed = true
	end)
	H.advance(0.3)
	check(closed, "close tween callback")
end)

test("PanelManager opens one panel at a time", function()
	local aOpen, bOpen = true, false
	Panels.register("A", function()
		aOpen = false
	end)
	Panels.register("B", function()
		bOpen = false
	end)
	aOpen = true
	Panels.opening("A")
	check(Panels.current() == "A", "current A")
	bOpen = true
	Panels.opening("B")
	check(aOpen == false, "A was closed")
	check(Panels.current() == "B", "current B")
	Panels.closed("B")
	check(Panels.current() == nil, "none open")
end)

test("Layout.device classifies phone, tablet and desktop", function()
	H.setViewport(844, 390, true)
	local d = Layout.device()
	check(d.kind == "compact" and d.touch == true, "phone landscape is compact")
	H.setViewport(1024, 768, true)
	d = Layout.device()
	check(d.kind == "tablet" and d.touch == true, "tablet")
	H.setViewport(1920, 1080, false)
	d = Layout.device()
	check(d.kind == "desktop" and d.desktop == true, "desktop")
end)

test("starter HUD has zero overlaps on every device profile", function()
	local player = H.game:GetService("Players"):FindFirstChild("Tester") or H.addPlayer("Tester", 1)
	-- clear previous ScreenGuis
	for _, c in player.PlayerGui:GetChildren() do
		c:Destroy()
	end
	local issues = {}
	for _, profile in LayoutAudit.PROFILES do
		H.setViewport(profile.w, profile.h, profile.touch)
		for _, c in player.PlayerGui:GetChildren() do
			c:Destroy()
		end
		local dev = Layout.device()
		buildHud(player.PlayerGui, dev)
		local report = LayoutAudit.audit(player.PlayerGui, profile, { players = 1 })
		for _, issue in report.issues do
			table.insert(issues, string.format("%s %s: %s x %s (%s)", profile.name, issue.kind, tostring(issue.a), tostring(issue.b), tostring(issue.detail)))
		end
	end
	check(#issues == 0, "overlaps:\n" .. table.concat(issues, "\n"))
end)

test("layout auditor reports a deliberate overlap", function()
	local player = H.game:GetService("Players"):FindFirstChild("Tester") or H.addPlayer("Tester", 1)
	for _, c in player.PlayerGui:GetChildren() do
		c:Destroy()
	end
	local profile = LayoutAudit.PROFILES[5] -- pc_1366x768
	H.setViewport(profile.w, profile.h, profile.touch)
	local ui = Instance.new("ScreenGui")
	ui.Name = "Broken"
	pcall(function()
		ui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	end)
	ui.Parent = player.PlayerGui
	local a = FrostUI.frame(ui, "Alpha", UDim2.fromScale(0.4, 0.4), UDim2.fromScale(0.1, 0.1), FrostUI.GLASS, 0)
	local b = FrostUI.frame(ui, "Beta", UDim2.fromScale(0.4, 0.4), UDim2.fromScale(0.2, 0.2), FrostUI.GLASS, 0)
	a.Visible = true
	b.Visible = true
	local report = LayoutAudit.audit(player.PlayerGui, profile, { players = 1 })
	local hit = false
	for _, issue in report.issues do
		if issue.kind == "widget-overlap" then
			hit = true
		end
	end
	check(hit, "expected a widget-overlap issue")
end)

print(string.format("\n%d passed, %d failed", results.pass, results.fail))
if results.fail > 0 then
	process.exit(1)
end
