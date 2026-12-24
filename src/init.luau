--!strict

--[[
ATLAS
Your gateway to thousands of free and open-source icons for your UI.

Atlas intentionally excludes some icons during the CI/CD build process
in order to comply with Roblox's Terms of Use and Community Standards.

Copyright (c) 2026 StraiFRBLX. Licensed under the MIT License.
--]]

--[[--------------------------------------------------------------------
(!) WARNING!

The MIT License covers the Atlas code EXCLUSIVELY. Each icon retains its
original license, which can vary even within the same iconset.

Check the iconset's module in the Generated folder under this script for
the terms that apply to your particular chosen icons.

Credit the author and include the license or copyright notice when its
terms require you to do so.
------------------------------------------------------------------------
--]]

local Names = require("@self/Generated/Names")
local catalogFolder = assert(script:FindFirstChild("Generated"))

type Iconset = keyof<Names.Styles>
export type Icon<Set = Iconset> = Names.Icon<Set>
export type Style<Set = Iconset> = index<Names.Styles, Set> | "default"

type Manifest = {
    grid: { columns: number, size: number },
    sheets: { string },
    icons: { [string]: { styles: { [string]: number } } },
}

local requireManifest: (ModuleScript) -> Manifest = require
local Atlas = {}

--- Returns `Image`, `ImageRectOffset`, and `ImageRectSize` of a given icon in that order.
--- Omit `style` or pass `"default"` to use the iconset's default style.
--- Raises an error if the iconset, icon, or style is unavailable.
---
--- `local image, offset, size = Atlas.get(Atlas.tabler.home, "filled")`
function Atlas.get<Set>(icon: Icon<Set>, style: Style<Set>?): (string, Vector2, Vector2)
    local set, name = icon.set, icon.name
    local module = catalogFolder:FindFirstChild(set)
    if not module or not module:IsA("ModuleScript") then
        error(`Atlas: iconset "{set}" is not available.`, 2)
    end

    local manifest = requireManifest(module)
    local entry = manifest.icons[name]
    if not entry then
        error(`Atlas: unknown icon "{name}" in {set}`, 2)
    end

    local styleName = if style == nil or style == "default" then icon.defaultStyle else style
    local slot = entry.styles[styleName]
    if slot == nil then
        error(`Atlas: {set}/{name} has no "{styleName}" style`, 2)
    end

    -- Slots start at zero and continue across square sheets. Sheet indices start at one.
    local columns, size = manifest.grid.columns, manifest.grid.size
    local row = slot // columns
    local sheetIndex = row // columns + 1
    local x = (slot % columns) * size
    local y = (row % columns) * size
    return manifest.sheets[sheetIndex], Vector2.new(x, y), Vector2.new(size, size)
end

--- Sets the image and sprite rectangle on an `ImageLabel` or `ImageButton`.
--- Uses the same style defaults as `Atlas.get`. If lookup fails, the target stays unchanged.
---
--- `Atlas.apply(button, Atlas.solar.heart, "bold")`
function Atlas.apply<Set>(target: ImageLabel | ImageButton, icon: Icon<Set>, style: Style<Set>?): ()
    target.Image, target.ImageRectOffset, target.ImageRectSize = Atlas.get(icon, style)
end

return table.freeze(setmetatable(Atlas, { __index = Names }))