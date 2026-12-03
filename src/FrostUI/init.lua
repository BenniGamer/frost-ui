-- FrostUI: Frost Glass UI kit for Roblox (Luau).
--   local FrostUI = require(ReplicatedStorage.FrostUI)
--   local btn = FrostUI.button(parent, "Shop", size, pos, FrostUI.Blue, onClick)
local UIKit = require(script:WaitForChild("UIKit"))

UIKit.Button = require(script:WaitForChild("Button"))
UIKit.Layout = require(script:WaitForChild("Layout"))
UIKit.Panels = require(script:WaitForChild("PanelManager"))

return UIKit
