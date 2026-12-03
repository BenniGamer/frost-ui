-- FrostUI.PanelManager: only one modal panel is open at a time.
-- Opening one closes the others. HUD widgets that would sit on top of a panel
-- can listen to `Changed` and step aside.
-- Client-only module (shared by every LocalScript of this player through the require cache).
local PanelManager = {}

local closers: { [string]: () -> () } = {}
local current: string? = nil
local listeners: { (string?) -> () } = {}

PanelManager.Changed = {
	Connect = function(_self: any, fn: (string?) -> ())
		table.insert(listeners, fn)
		return {
			Disconnect = function()
				local i = table.find(listeners, fn)
				if i then
					table.remove(listeners, i)
				end
			end,
		}
	end,
}

local function fire(v: string?)
	for _, fn in listeners do
		task.spawn(fn, v)
	end
end

function PanelManager.register(name: string, close: () -> ())
	closers[name] = close
end

-- Call right before a panel becomes visible.
function PanelManager.opening(name: string)
	for other, close in closers do
		if other ~= name then
			local ok, err = pcall(function()
				close()
			end)
			if not ok then
				warn("[FrostUI.Panels] close " .. other .. ": " .. tostring(err))
			end
		end
	end
	current = name
	fire(current)
end

-- Call when a panel was closed (by its own close button, a toggle, or another panel).
function PanelManager.closed(name: string)
	if current == name then
		current = nil
		fire(nil)
	end
end

function PanelManager.current(): string?
	return current
end

return PanelManager
