--!nocheck
-- Headless GUI layout engine + overlap audit (no Roblox layout engine in Lune).
-- Computes absolute pixel rectangles for every visible GuiObject of the local player's ScreenGuis
-- for a given device profile and reports overlaps between independent HUD widgets / buttons and
-- Roblox core UI zones (top bar, chat, leaderboard, mobile thumbstick + jump button).
-- Emulates: Scale/Offset sizing, AnchorPoint, ScreenInsets/IgnoreGuiInset, UIScale on a ScreenGui
-- (virtual canvas), UIAspectRatioConstraint, UISizeConstraint, UIPadding, UIListLayout, UIGridLayout.
local L = {}

-- Device profiles. Insets are approximations of Roblox core UI on each device class (2026 top bar = 58 px).
L.PROFILES = {
	{ name = "phone_landscape_844x390", w = 844, h = 390, touch = true, safe = { l = 47, t = 0, r = 47, b = 21 }, topbar = 58 },
	{ name = "phone_small_667x375", w = 667, h = 375, touch = true, safe = { l = 0, t = 0, r = 0, b = 0 }, topbar = 58 },
	{ name = "phone_large_932x430", w = 932, h = 430, touch = true, safe = { l = 59, t = 0, r = 59, b = 21 }, topbar = 58 },
	{ name = "tablet_1024x768", w = 1024, h = 768, touch = true, safe = { l = 0, t = 0, r = 0, b = 20 }, topbar = 58 },
	{ name = "pc_1366x768", w = 1366, h = 768, touch = false, safe = { l = 0, t = 0, r = 0, b = 0 }, topbar = 58 },
	{ name = "pc_1920x1080", w = 1920, h = 1080, touch = false, safe = { l = 0, t = 0, r = 0, b = 0 }, topbar = 58 },
}

-- Roblox core UI that the game cannot move (approximate pixel rects in viewport space).
function L.coreZones(p, players)
	local z = {}
	table.insert(z, { name = "TopBar", x = 0, y = 0, w = p.w, h = p.topbar })
	if p.touch then
		local small = math.min(p.w, p.h) <= 500
		-- TouchGui jump button (PlayerModule TouchJump) and where the thumb rests on the dynamic thumbstick
		if small then
			table.insert(z, { name = "JumpButton", x = p.w - p.safe.r - 95, y = p.h - 90, w = 70, h = 70 })
			table.insert(z, { name = "Thumbstick", x = p.safe.l, y = p.h - 150, w = 170, h = 150 })
		else
			table.insert(z, { name = "JumpButton", x = p.w - 170, y = p.h - 210, w = 120, h = 120 })
			table.insert(z, { name = "Thumbstick", x = 0, y = p.h - 260, w = 260, h = 260 })
		end
	else
		-- desktop: chat window is moved to the bottom-left; player list top-right (grows per player)
		local Hc = { WidthPx = 380, HeightPx = 278 }
		table.insert(z, { name = "Chat", x = 8, y = p.h - 8 - Hc.HeightPx, w = Hc.WidthPx, h = Hc.HeightPx })
		local n = players or 1
		local plH = 44 + 36 * n + 12
		table.insert(z, { name = "PlayerList", x = p.w - 8 - 460, y = p.topbar + 4, w = 460, h = plH })
	end
	return z
end

local function udimX(u, w, s) return u.Scale * w + u.Offset * s end

local function inter(a, b, pad)
	pad = pad or 0
	return a.x + pad < b.x + b.w and b.x + pad < a.x + a.w and a.y + pad < b.y + b.h and b.y + pad < a.y + a.h
end
L.intersects = inter

local function rootRect(sg, p)
	local insets = tostring(sg.ScreenInsets)
	local ignore = false
	pcall(function() ignore = sg.IgnoreGuiInset end)
	local x, y, w, h = 0, 0, p.w, p.h
	if insets:find("CoreUISafeInsets") then
		x, y = p.safe.l, p.safe.t + p.topbar
		w, h = p.w - p.safe.l - p.safe.r, p.h - y - p.safe.b
	elseif insets:find("DeviceSafeInsets") then
		x, y = p.safe.l, p.safe.t
		w, h = p.w - p.safe.l - p.safe.r, p.h - p.safe.t - p.safe.b
	elseif not ignore then
		y = p.topbar; h = p.h - p.topbar
	end
	return { x = x, y = y, w = w, h = h }
end

local function constrain(o, w, h)
	local ar = o:FindFirstChildOfClass("UIAspectRatioConstraint")
	if ar and ar.AspectRatio > 0 then
		local r = ar.AspectRatio
		if tostring(ar.AspectType):find("ScaleWithParentSize") then
			if tostring(ar.DominantAxis):find("Height") then w = h * r else h = w / r end
		else
			if h > 0 and w / h > r then w = h * r else h = w / r end
		end
	end
	local sc = o:FindFirstChildOfClass("UISizeConstraint")
	if sc then
		w = math.clamp(w, sc.MinSize.X, math.max(sc.MinSize.X, sc.MaxSize.X))
		h = math.clamp(h, sc.MinSize.Y, math.max(sc.MinSize.Y, sc.MaxSize.Y))
	end
	return w, h
end

local function contentRect(o, r, s)
	local pad = o:FindFirstChildOfClass("UIPadding")
	if not pad then return r end
	local l = udimX(pad.PaddingLeft, r.w, s)
	local rr = udimX(pad.PaddingRight, r.w, s)
	local t = udimX(pad.PaddingTop, r.h, s)
	local b = udimX(pad.PaddingBottom, r.h, s)
	return { x = r.x + l, y = r.y + t, w = math.max(0, r.w - l - rr), h = math.max(0, r.h - t - b) }
end

local function visibleKids(o)
	local out = {}
	for _, c in o:GetChildren() do
		if c:IsA("GuiObject") and c.Visible then table.insert(out, c) end
	end
	return out
end

local function sizeOf(c, pr, s)
	local w = udimX(c.Size.X, pr.w, s)
	local h = udimX(c.Size.Y, pr.h, s)
	return constrain(c, w, h)
end

-- returns { [GuiObject] = rect } for one ScreenGui
function L.layoutScreen(sg, p)
	local rects = {}
	local root = rootRect(sg, p)
	local s = 1
	local us = sg:FindFirstChildOfClass("UIScale")
	if us then s = us.Scale end
	-- virtual canvas: scale-based UI keeps its proportions, offsets shrink/grow with the UIScale
	local vroot = { x = 0, y = 0, w = root.w / s, h = root.h / s }
	local function toScreen(r)
		return { x = root.x + r.x * s, y = root.y + r.y * s, w = r.w * s, h = r.h * s }
	end
	local function place(o, pr)
		local kids = visibleKids(o)
		local cr = contentRect(o, pr, 1)
		local list = o:FindFirstChildOfClass("UIListLayout")
		local grid = o:FindFirstChildOfClass("UIGridLayout")
		local virt = {}
		if grid then
			table.sort(kids, function(a, b)
				if a.LayoutOrder ~= b.LayoutOrder then return a.LayoutOrder < b.LayoutOrder end
				return a.Name < b.Name
			end)
			local cw = udimX(grid.CellSize.X, cr.w, 1)
			local ch = udimX(grid.CellSize.Y, cr.h, 1)
			local px = udimX(grid.CellPadding.X, cr.w, 1)
			local py = udimX(grid.CellPadding.Y, cr.h, 1)
			local ar = grid:FindFirstChildOfClass("UIAspectRatioConstraint")
			if ar then cw, ch = constrain(grid, cw, ch) end
			local cols = math.max(1, math.floor((cr.w + px + 1e-6) / math.max(1, cw + px)))
			local used = math.min(#kids, cols) * (cw + px) - px
			local x0 = cr.x
			local ha = tostring(grid.HorizontalAlignment)
			if ha:find("Center") then x0 = cr.x + (cr.w - used) / 2 elseif ha:find("Right") then x0 = cr.x + cr.w - used end
			for i, c in kids do
				local col = (i - 1) % cols
				local row = (i - 1) // cols
				virt[c] = { x = x0 + col * (cw + px), y = cr.y + row * (ch + py), w = cw, h = ch }
			end
		elseif list then
			table.sort(kids, function(a, b)
				if a.LayoutOrder ~= b.LayoutOrder then return a.LayoutOrder < b.LayoutOrder end
				return false
			end)
			local horiz = tostring(list.FillDirection):find("Horizontal") ~= nil
			local padPx = udimX(list.Padding, if horiz then cr.w else cr.h, 1)
			local sizes, total = {}, 0
			for i, c in kids do
				local w, h = sizeOf(c, cr, 1)
				sizes[i] = { w, h }
				total += (if horiz then w else h) + (if i > 1 then padPx else 0)
			end
			local ha, va = tostring(list.HorizontalAlignment), tostring(list.VerticalAlignment)
			local cursor
			if horiz then
				cursor = cr.x
				if ha:find("Center") then cursor = cr.x + (cr.w - total) / 2 elseif ha:find("Right") then cursor = cr.x + cr.w - total end
			else
				cursor = cr.y
				if va:find("Center") then cursor = cr.y + (cr.h - total) / 2 elseif va:find("Bottom") then cursor = cr.y + cr.h - total end
			end
			for i, c in kids do
				local w, h = sizes[i][1], sizes[i][2]
				local x, y
				if horiz then
					x = cursor
					y = cr.y
					if va:find("Center") then y = cr.y + (cr.h - h) / 2 elseif va:find("Bottom") then y = cr.y + cr.h - h end
					cursor += w + padPx
				else
					y = cursor
					x = cr.x
					if ha:find("Center") then x = cr.x + (cr.w - w) / 2 elseif ha:find("Right") then x = cr.x + cr.w - w end
					cursor += h + padPx
				end
				virt[c] = { x = x, y = y, w = w, h = h }
			end
		else
			for _, c in kids do
				local w, h = sizeOf(c, cr, 1)
				local x = cr.x + udimX(c.Position.X, cr.w, 1) - c.AnchorPoint.X * w
				local y = cr.y + udimX(c.Position.Y, cr.h, 1) - c.AnchorPoint.Y * h
				virt[c] = { x = x, y = y, w = w, h = h }
			end
		end
		for _, c in kids do
			local r = virt[c]
			rects[c] = toScreen(r)
			-- ScrollingFrame content scrolls/clips: lay it out against the frame (canvas = frame)
			place(c, r)
		end
	end
	place(sg, vroot)
	return rects, toScreen(vroot), s
end

-- "solid": something a player sees or taps (not an invisible layout container)
local function solid(o)
	if o:IsA("GuiButton") or o:IsA("TextBox") then return true end
	if o.BackgroundTransparency < 0.9 then return true end
	if (o:IsA("ImageLabel")) and o.Image ~= "" and o.ImageTransparency < 0.9 then return true end
	if o:IsA("TextLabel") and o.Text ~= "" and o.TextTransparency < 0.9 then return true end
	return false
end
L.solid = solid

-- elements marked decorative (full-screen flashes, vignettes, glows) are excluded
local function decorative(o)
	local n = o
	while n and n:IsA("GuiObject") do
		if n:GetAttribute("LayoutIgnore") == true then return true end
		n = n.Parent
	end
	return false
end

local function clipRect(o, rects)
	-- the visible part of o after every clipping ancestor (ScrollingFrame / ClipsDescendants); nil = hidden
	local r = rects[o]
	local x0, y0, x1, y1 = r.x, r.y, r.x + r.w, r.y + r.h
	local n = o.Parent
	while n and n:IsA("GuiObject") do
		if (n:IsA("ScrollingFrame") or n.ClipsDescendants) and rects[n] then
			local pr = rects[n]
			x0 = math.max(x0, pr.x); y0 = math.max(y0, pr.y)
			x1 = math.min(x1, pr.x + pr.w); y1 = math.min(y1, pr.y + pr.h)
		end
		n = n.Parent
	end
	if x1 - x0 < 0.5 or y1 - y0 < 0.5 then return nil end
	return { x = x0, y = y0, w = x1 - x0, h = y1 - y0 }
end

local function insideScroller(o)
	local n = o.Parent
	while n and n:IsA("GuiObject") do
		if n:IsA("ScrollingFrame") then return true end
		n = n.Parent
	end
	return false
end

local function topOf(o, sg)
	local n = o
	while n.Parent and n.Parent ~= sg do n = n.Parent end
	return n
end

-- Audit all enabled ScreenGuis of playerGui for profile p.
-- Returns { issues = { {kind, a, b, ...} }, widgets = { {gui, name, rect, kind} } }
function L.audit(playerGui, p, opts)
	opts = opts or {}
	local issues, widgets = {}, {}
	local groups = {} -- top-level widget -> list of solid rects
	local buttons = {}
	local zones = L.coreZones(p, opts.players)
	for _, sg in playerGui:GetChildren() do
		if not sg:IsA("ScreenGui") or not sg.Enabled then continue end
		if sg:GetAttribute("LayoutIgnore") == true then continue end
		local rects = L.layoutScreen(sg, p)
		local clipped = {}
		for o in rects do
			if not decorative(o) then clipped[o] = clipRect(o, rects) end
		end
		for o, r in clipped do
			local top = topOf(o, sg)
			local key = sg.Name .. "." .. top.Name
			if solid(o) then
				local g = groups[key]
				if not g then
					g = { gui = sg, top = top, rects = {}, name = key, order = sg.DisplayOrder }
					groups[key] = g
				end
				table.insert(g.rects, { o = o, r = r })
				table.insert(widgets, { gui = sg.Name, name = o:GetFullName(), rect = r, button = o:IsA("GuiButton"), top = key, z = o.ZIndex, cls = o.ClassName })
			end
			if o:IsA("GuiButton") and o.Active ~= false and not insideScroller(o) then
				table.insert(buttons, { o = o, r = r, key = key })
			end
		end
	end
	-- 1) independent top-level widgets must not overlap (a modal panel may cover the HUD only when it
	--    is listed in opts.modal; then HUD buttons under it are reported as "covered" instead)
	local keys = {}
	for k in groups do table.insert(keys, k) end
	table.sort(keys)
	local function bbox(g)
		local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
		for _, e in g.rects do
			x0 = math.min(x0, e.r.x); y0 = math.min(y0, e.r.y)
			x1 = math.max(x1, e.r.x + e.r.w); y1 = math.max(y1, e.r.y + e.r.h)
		end
		return { x = x0, y = y0, w = x1 - x0, h = y1 - y0 }
	end
	for i = 1, #keys do
		for j = i + 1, #keys do
			local a, b = groups[keys[i]], groups[keys[j]]
			if opts.modal and (opts.modal[keys[i]] or opts.modal[keys[j]]) then continue end
			local hit
			for _, ea in a.rects do
				for _, eb in b.rects do
					if inter(ea.r, eb.r, 1) then hit = { ea.o, eb.o, ea.r, eb.r }; break end
				end
				if hit then break end
			end
			if hit then
				table.insert(issues, { kind = "widget-overlap", a = keys[i], b = keys[j], detail = hit[1]:GetFullName() .. " x " .. hit[2]:GetFullName() .. string.format(" [%d,%d,%dx%d] vs [%d,%d,%dx%d]", hit[3].x, hit[3].y, hit[3].w, hit[3].h, hit[4].x, hit[4].y, hit[4].w, hit[4].h) })
			end
		end
	end
	-- 2) buttons inside the same widget must not overlap each other (ancestor/descendant pairs excepted)
	for i = 1, #buttons do
		for j = i + 1, #buttons do
			local a, b = buttons[i], buttons[j]
			if a.key ~= b.key then continue end
			if a.o:IsDescendantOf(b.o) or b.o:IsDescendantOf(a.o) then continue end
			if inter(a.r, b.r, 1) then
				table.insert(issues, { kind = "button-overlap", a = a.o:GetFullName(), b = b.o:GetFullName() })
			end
		end
	end
	-- 2b) touch padding (Button.ensureTouch): buttons smaller than 48 px get invisible hit strips that
	--     stop halfway to the nearest sibling button; a padded area must never reach another button
	if p.touch then
		local MIN = 48
		for _, a in buttons do
			if a.o:GetAttribute("FrostButton") ~= true then continue end
			local wantX = math.max(0, MIN - a.r.w) / 2
			local wantY = math.max(0, MIN - a.r.h) / 2
			if wantX <= 0.5 and wantY <= 0.5 then continue end
			local l, r, t, bt = wantX, wantX, wantY, wantY
			local parent = a.o.Parent
			local grand = parent and parent.Parent
			local function near(o)
				if o.Parent == parent then return true end
				return parent:IsA("GuiObject") and grand and grand:IsA("GuiObject") and o.Parent and o.Parent.Parent == grand
			end
			for _, o in buttons do
				if o.o == a.o or not near(o.o) then continue end
				local overlapY = o.r.y < a.r.y + a.r.h and a.r.y < o.r.y + o.r.h
				local overlapX = o.r.x < a.r.x + a.r.w and a.r.x < o.r.x + o.r.w
				if overlapY then
					if o.r.x >= a.r.x + a.r.w then r = math.min(r, (o.r.x - (a.r.x + a.r.w)) / 2) end
					if o.r.x + o.r.w <= a.r.x then l = math.min(l, (a.r.x - (o.r.x + o.r.w)) / 2) end
				end
				if overlapX then
					if o.r.y >= a.r.y + a.r.h then bt = math.min(bt, (o.r.y - (a.r.y + a.r.h)) / 2) end
					if o.r.y + o.r.h <= a.r.y then t = math.min(t, (a.r.y - (o.r.y + o.r.h)) / 2) end
				end
			end
			local padded = { x = a.r.x - l, y = a.r.y - t, w = a.r.w + l + r, h = a.r.h + t + bt }
			for _, o in buttons do
				if o.o == a.o or o.o:IsDescendantOf(a.o) or a.o:IsDescendantOf(o.o) then continue end
				if inter(padded, o.r, 0.5) then
					table.insert(issues, { kind = "touch-pad", a = a.o:GetFullName(), b = o.o:GetFullName(), detail = string.format("pad(%.0f,%.0f,%.0f,%.0f) vs (%.0f,%.0f,%.0f,%.0f)", padded.x, padded.y, padded.w, padded.h, o.r.x, o.r.y, o.r.w, o.r.h) })
					break
				end
			end
		end
	end
	-- 3) core UI zones (only widgets of the root canvas; modal panels are checked against the top bar only)
	for _, k in keys do
		local g = groups[k]
		for _, zn in zones do
			if opts.modal and opts.modal[k] and zn.name ~= "TopBar" then continue end
			for _, e in g.rects do
				if inter(e.r, zn, 1) then
					table.insert(issues, { kind = "core-ui", a = k, b = zn.name, detail = e.o:GetFullName() })
					break
				end
			end
		end
	end
	-- 4) off-screen: any solid rect outside the viewport
	for _, k in keys do
		for _, e in groups[k].rects do
			local r = e.r
			if r.x < -1 or r.y < -1 or r.x + r.w > p.w + 1 or r.y + r.h > p.h + 1 then
				table.insert(issues, { kind = "offscreen", a = k, detail = e.o:GetFullName() })
				break
			end
		end
	end
	local bboxes = {}
	for _, k in keys do bboxes[k] = bbox(groups[k]) end
	return { issues = issues, widgets = widgets, zones = zones, bboxes = bboxes }
end

function L.setViewport(H, cam, p)
	local roblox = require("@lune/roblox")
	local uis = H.game:GetService("UserInputService")
	pcall(function()
		uis.TouchEnabled = p.touch
		uis.KeyboardEnabled = not p.touch
		uis.MouseEnabled = not p.touch
	end)
	cam.ViewportSize = roblox.Vector2.new(p.w, p.h)
	H.fire(cam, "prop:ViewportSize")
end

return L
