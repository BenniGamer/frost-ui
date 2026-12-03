# FrostUI

Frost Glass UI kit and layout-overlap tests for Roblox (Luau).

A small, game-independent toolkit for building a translucent “frosted glass” HUD: dark glass panels, thin rims, soft shadows, gradient buttons, open/close tweens, and toasts. It also ships a reserved-zone layout helper and a headless overlap auditor so menus stay clear of Roblox’s top bar, chat, player list, jump button and thumbstick — on phones, tablets and desktop.

The kit is procedural by default. You do not need image assets or sound ids to use it. Optional art and click sounds can be registered later with `FrostUI.configure`.

## Install

**Rojo.** Add this repository as a subtree, a submodule, or just copy `src/FrostUI` into your place, then point a Rojo project at it:

```json
"ReplicatedStorage": {
  "$className": "ReplicatedStorage",
  "FrostUI": {
    "$path": "path/to/frost-ui/src/FrostUI"
  }
}
```

This repo already includes a `default.project.json` and a starter LocalScript in `examples/StarterHud.client.lua`. Sync with Rojo and play to see a sample HUD.

**Copy (Wally-style).** If you use [Wally](https://wally.run), the package name is `bennigamer/frost-ui`. You can also copy the `src/FrostUI` folder into `Packages` or `ReplicatedStorage` by hand — there are no extra dependencies.

## Usage

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FrostUI = require(ReplicatedStorage:WaitForChild("FrostUI"))
local Layout = FrostUI.Layout

local screen = Instance.new("ScreenGui")
screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
screen.Parent = player:WaitForChild("PlayerGui")

-- A glass panel with a drop shadow and open tween
local panel = FrostUI.panel(screen, "Menu", UDim2.fromScale(0.5, 0.62), UDim2.fromScale(0.5, 0.5))
FrostUI.openTween(panel.Open)

local buy = FrostUI.button(panel, "Buy", UDim2.fromScale(0.4, 0.12), UDim2.fromScale(0.3, 0.8), FrostUI.Blue, function()
    FrostUI.toast(screen, "Purchased", FrostUI.CYAN, 2)
end)
FrostUI.text(buy, "Label", "BUY", UDim2.fromScale(0.9, 0.7), UDim2.fromScale(0.05, 0.15), 28)

-- Place HUD widgets in reserved zones that avoid Roblox core UI
local currency = FrostUI.frame(screen, "Currency", UDim2.fromScale(0.2, 0.12), UDim2.new(), FrostUI.GLASS, 0.18)
Layout.apply(currency, "Currency")
Layout.watch(function()
    Layout.apply(currency, "Currency")
end)
```

`FrostUI.configure({ Assets = { Ic_Star = "rbxassetid://..." }, Sounds = { ButtonClick = "rbxassetid://..." } })` is optional. With empty tables (the default) every control falls back to a procedural look and stays silent.

### What’s in the box

| Module | Role |
| --- | --- |
| `FrostUI` (`UIKit`) | Colours, frames, text, buttons, tiles, chips, badges, glass panels, shadows, neon rims, tweens, toasts |
| `FrostUI.Button` | Hover/press feel, optional 9-slice art, 48 px touch hit pads that never steal a neighbour’s tap |
| `FrostUI.Layout` | Device classes, a starter zone map, `apply` / `fitPanel` / `watch`, chat + player-list helpers |
| `FrostUI.Panels` | Only one modal panel open at a time |

The starter zone map reserves boxes for a currency card, a six-tile menu rail (a row on phones, a column on PC/tablet), an event strip, toasts, and a large action button that stays above the jump button / clear of chat. Rename or replace the zones in your game; keep the boxes from intersecting and the overlap tests will stay green.

## Tests

The overlap auditor in `tests/layout.luau` is a headless layout engine for [Lune](https://lune-org.github.io/docs). It recomputes pixel rectangles (Scale/Offset, anchors, aspect ratios, list/grid layouts, safe insets) and reports widget overlaps, button-hit overlaps, core-UI collisions and off-screen widgets.

With [Lune](https://github.com/lune-org/lune) 0.11+ on your PATH, from the repo root:

```bash
lune run tests/run_tests.luau
```

The suite boots the kit in a DataModel (no `.rbxlx` needed), builds the starter HUD, and asserts zero overlaps on six device profiles: small, large and notched phones, a tablet, and 1366×768 / 1920×1080 desktop.

## License

MIT, © 2026 Bennet Nonnweiler. See [LICENSE](LICENSE).
