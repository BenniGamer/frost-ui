--!nocheck
-- Slim Lune harness for FrostUI: a DataModel, the engine services the kit uses,
-- a task scheduler, and a ModuleScript loader. No place file required.
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local Instance = roblox.Instance
local Vector2 = roblox.Vector2

local function newInstance(class, parent)
	local inst = Instance.new(class)
	if inst:IsA("GuiObject") then
		pcall(function()
			inst.AbsoluteSize = Vector2.zero
			inst.AbsolutePosition = Vector2.zero
		end)
	elseif inst:IsA("Camera") then
		pcall(function()
			inst.ViewportSize = Vector2.new(1280, 720)
		end)
	end
	if parent ~= nil then
		inst.Parent = parent
	end
	return inst
end
local InstanceLib = setmetatable({ new = newInstance }, { __index = Instance })

local H = {}
H.errors = {}
H.warnings = {}
H.logs = {}
H.coreGui = { PlayerList = true }

-------------------------------------------------------------------- clock / scheduler
local Clock = { now = 1_780_000_000, clock = 1000 }
H.Clock = Clock
local queue = {}
local cancelled = {}

local function resume(co, ...)
	if cancelled[co] or coroutine.status(co) == "dead" then
		return
	end
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		table.insert(H.errors, debug.traceback(co, tostring(err)))
	end
end

local taskLib = {}
function taskLib.spawn(f, ...)
	local co = if type(f) == "function" then coroutine.create(f) else f
	resume(co, ...)
	return co
end
function taskLib.defer(f, ...)
	local co = if type(f) == "function" then coroutine.create(f) else f
	table.insert(queue, { co = co, at = Clock.clock, args = table.pack(...) })
	return co
end
function taskLib.delay(t, f, ...)
	local co = if type(f) == "function" then coroutine.create(f) else f
	table.insert(queue, { co = co, at = Clock.clock + (t or 0), args = table.pack(...) })
	return co
end
function taskLib.wait(t)
	local co = coroutine.running()
	local start = Clock.clock
	table.insert(queue, { co = co, at = Clock.clock + math.max(t or 0, 1 / 60), start = start })
	return coroutine.yield()
end
function taskLib.cancel(co)
	cancelled[co] = true
end
H.task = taskLib

local function runQueue()
	for _ = 1, 10000 do
		local idx, best = nil, nil
		for i, item in queue do
			if item.at <= Clock.clock + 1e-9 and (best == nil or item.at < best.at) then
				idx, best = i, item
			end
		end
		if not idx then
			return
		end
		table.remove(queue, idx)
		if best.start then
			resume(best.co, Clock.clock - best.start)
		else
			resume(best.co, table.unpack(best.args, 1, best.args.n))
		end
	end
	error("scheduler runaway")
end
H.runQueue = runQueue

-------------------------------------------------------------------- signals
local Signal = {}
Signal.__index = Signal
function Signal.new(name)
	return setmetatable({ conns = {}, waiting = {}, name = name }, Signal)
end
function Signal:Connect(fn)
	local conn = { Connected = true, fn = fn }
	function conn.Disconnect(c)
		c.Connected = false
	end
	table.insert(self.conns, conn)
	return conn
end
function Signal:Once(fn)
	local conn
	conn = self:Connect(function(...)
		conn:Disconnect()
		fn(...)
	end)
	return conn
end
function Signal:Wait()
	table.insert(self.waiting, coroutine.running())
	return coroutine.yield()
end
function Signal:Fire(...)
	for _, c in table.clone(self.conns) do
		if c.Connected then
			resume(coroutine.create(c.fn), ...)
		end
	end
	local w = self.waiting
	self.waiting = {}
	for _, co in w do
		resume(co, ...)
	end
end
H.Signal = Signal

local instSignals = {}
local function sigOf(inst, name)
	local t = instSignals[inst]
	if not t then
		t = {}
		instSignals[inst] = t
	end
	local s = t[name]
	if not s then
		s = Signal.new(name)
		t[name] = s
	end
	return s
end
H.sigOf = sigOf
function H.fire(inst, name, ...)
	sigOf(inst, name):Fire(...)
end

local EVENTS = {
	"Activated", "MouseButton1Click", "MouseButton1Down", "MouseButton1Up",
	"MouseEnter", "MouseLeave", "Heartbeat", "RenderStepped", "Stepped",
	"Changed", "ChildAdded", "ChildRemoved", "PlayerAdded", "PlayerRemoving",
	"LastInputTypeChanged", "AttributeChanged",
}
for _, name in EVENTS do
	roblox.implementProperty("Instance", name, function(self)
		return sigOf(self, name)
	end)
end
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(self, prop)
	return sigOf(self, "prop:" .. prop)
end)
roblox.implementMethod("Instance", "GetAttributeChangedSignal", function(self, attr)
	return sigOf(self, "attr:" .. attr)
end)
roblox.implementMethod("Instance", "WaitForChild", function(self, name, timeout)
	local c = self:FindFirstChild(name)
	if c == nil then
		table.insert(H.warnings, "WaitForChild missed " .. self:GetFullName() .. "." .. tostring(name))
	end
	return c
end)

roblox.implementMethod("Players", "GetPlayers", function(self)
	local list = {}
	for _, c in self:GetChildren() do
		if c:IsA("Player") then
			table.insert(list, c)
		end
	end
	return list
end)

roblox.implementMethod("TweenService", "Create", function(_, inst, info, props)
	assert(typeof(inst) == "Instance", "TweenService:Create arg1 must be Instance")
	assert(type(info) == "table" and info.__TweenInfo, "TweenService:Create arg2 must be TweenInfo")
	local tween = { Completed = Signal.new("Completed"), PlaybackState = "Begin", Instance = inst }
	function tween.Play(tw)
		for k, v in props do
			pcall(function()
				inst[k] = v
			end)
		end
		taskLib.delay(info.Time + (info.DelayTime or 0), function()
			tw.Completed:Fire("Completed")
		end)
	end
	function tween.Cancel() end
	function tween.Pause() end
	function tween.Destroy() end
	return tween
end)

roblox.implementMethod("SoundService", "PlayLocalSound", function(_, s)
	assert(typeof(s) == "Instance" and s:IsA("Sound"), "PlayLocalSound expects Sound")
end)

roblox.implementMethod("StarterGui", "SetCoreGuiEnabled", function(_, kind, on)
	H.coreGui[tostring(kind)] = on and true or false
end)

roblox.implementMethod("RunService", "IsStudio", function()
	return true
end)
roblox.implementMethod("RunService", "IsClient", function()
	return true
end)
roblox.implementMethod("RunService", "IsServer", function()
	return false
end)

local TweenInfoLib = {
	new = function(time, style, dir, rep, rev, delay)
		return {
			__TweenInfo = true,
			Time = time or 1,
			EasingStyle = style,
			EasingDirection = dir,
			RepeatCount = rep or 0,
			Reverses = rev or false,
			DelayTime = delay or 0,
		}
	end,
}

-------------------------------------------------------------------- module loader
local moduleCache = {}
local moduleLoading = {}
local makeEnv
local function compile(scriptInst)
	local src = scriptInst.Source
	local env = makeEnv(scriptInst)
	return luau.load(src, { debugName = scriptInst:GetFullName(), environment = env })
end
local function requireModule(m)
	if typeof(m) ~= "Instance" or not m:IsA("ModuleScript") then
		error("require expects a ModuleScript")
	end
	if moduleCache[m] ~= nil then
		return moduleCache[m].value
	end
	if moduleLoading[m] then
		error("recursive require: " .. m:GetFullName())
	end
	moduleLoading[m] = true
	local fn = compile(m)
	local res = table.pack(fn())
	moduleLoading[m] = nil
	if res.n ~= 1 then
		error("Module did not return exactly one value: " .. m:GetFullName())
	end
	moduleCache[m] = { value = res[1] }
	return res[1]
end
H.require = requireModule

makeEnv = function(scriptInst)
	local base = {
		script = scriptInst,
		game = H.game,
		workspace = H.game and H.game.Workspace,
		Workspace = H.game and H.game.Workspace,
		require = requireModule,
		Instance = InstanceLib,
		TweenInfo = TweenInfoLib,
		task = taskLib,
		tick = function()
			return Clock.now
		end,
		time = function()
			return Clock.clock - 1000
		end,
		wait = taskLib.wait,
		delay = taskLib.delay,
		spawn = taskLib.spawn,
		print = print,
		warn = function(...)
			local parts = table.pack(...)
			for i = 1, parts.n do
				parts[i] = tostring(parts[i])
			end
			table.insert(H.warnings, table.concat(parts, " ", 1, parts.n))
		end,
	}
	for k, v in roblox do
		if base[k] == nil and type(k) == "string" and k:match("^%u") and k ~= "Instance" then
			base[k] = v
		end
	end
	return setmetatable(base, {
		__index = function(_, k)
			return (getfenv(0) :: any)[k]
		end,
	})
end

-------------------------------------------------------------------- boot
local function rootDir(): string
	-- tests/ is the script folder when run as `lune run tests/run_tests.luau`
	local cwd = process.cwd
	if fs.isDir(cwd .. "/src/FrostUI") then
		return cwd
	end
	if fs.isDir(cwd .. "/../src/FrostUI") then
		return cwd .. "/.."
	end
	return cwd
end

function H.addModule(parent, name, source)
	local m = InstanceLib.new("ModuleScript")
	m.Name = name
	m.Source = source
	m.Parent = parent
	return m
end

function H.boot()
	moduleCache = {}
	moduleLoading = {}
	local g = InstanceLib.new("DataModel")
	H.game = g
	local cam = g.Workspace:FindFirstChildOfClass("Camera")
	if not cam then
		cam = InstanceLib.new("Camera")
		cam.Name = "Camera"
		cam.Parent = g.Workspace
	end
	g.Workspace.CurrentCamera = cam
	cam.ViewportSize = Vector2.new(1280, 720)
	local uis = g:GetService("UserInputService")
	pcall(function()
		uis.TouchEnabled = false
		uis.KeyboardEnabled = true
		uis.MouseEnabled = true
	end)
	local root = rootDir()
	H.root = root
	local frost = H.addModule(g:GetService("ReplicatedStorage"), "FrostUI", fs.readFile(root .. "/src/FrostUI/init.lua"))
	for _, name in { "UIKit", "Button", "Layout", "PanelManager" } do
		H.addModule(frost, name, fs.readFile(root .. "/src/FrostUI/" .. name .. ".lua"))
	end
	H.FrostUI = frost
	return g
end

function H.addPlayer(name, userId)
	local p = InstanceLib.new("Player")
	p.Name = name or "Player"
	pcall(function()
		p.UserId = userId or 1
	end)
	local pg = InstanceLib.new("PlayerGui")
	pg.Name = "PlayerGui"
	pg.Parent = p
	p.Parent = H.game:GetService("Players")
	pcall(function()
		H.game:GetService("Players").LocalPlayer = p
	end)
	H.fire(H.game:GetService("Players"), "PlayerAdded", p)
	return p
end

function H.step(dt)
	Clock.clock += dt
	Clock.now += dt
	runQueue()
	if H.game then
		local rs = H.game:GetService("RunService")
		sigOf(rs, "Heartbeat"):Fire(dt)
	end
end

function H.advance(seconds, frame)
	frame = frame or 1 / 30
	local t = 0
	while t < seconds - 1e-9 do
		local d = math.min(frame, seconds - t)
		H.step(d)
		t += d
	end
end

function H.setViewport(w, h, touch)
	local cam = H.game.Workspace.CurrentCamera
	cam.ViewportSize = Vector2.new(w, h)
	local uis = H.game:GetService("UserInputService")
	pcall(function()
		uis.TouchEnabled = touch and true or false
		uis.KeyboardEnabled = not touch
		uis.MouseEnabled = not touch
	end)
	H.fire(cam, "prop:ViewportSize")
end

return H
