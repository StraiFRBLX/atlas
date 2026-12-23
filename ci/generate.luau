--!strict

--[[
generate.luau

The release has two parts. The Luau module pairs icon slots with Roblox image
IDs and carries the license notices. The manifest preserves the grid for the next build.
--]]

local fs = require("@lune/fs")
local serde = require("@lune/serde")

-- Quote upstream names and license text as data, never as Luau expressions.
local function literal(value: any, indent: string): string
    if type(value) == "string" then
        return string.format("%q", value)
    elseif type(value) ~= "table" then
        return tostring(value)
    end

    -- Stable key order keeps unrelated metadata out of the next release diff.
    local keys = {}
    for key in value do
        table.insert(keys, key)
    end
    table.sort(keys)

    local lines = { "{" }
    local nested = indent .. "    "
    for _, key in keys do
        local field = if type(key) == "number" then "" else string.format("[%q] = ", key)
        table.insert(lines, nested .. field .. literal(value[key], nested) .. ",")
    end
    table.insert(lines, indent .. "}")
    return table.concat(lines, "\n")
end

return function(catalog: any, manifest: any)
    local set = catalog.set
    local sheets = {}
    for number, sheet in manifest.sheets do
        assert(sheet.id, `Sheet {number} has no approved image`)
        sheets[number] = `rbxassetid://{sheet.id}`
    end
    catalog.sheets = sheets
    catalog.modifications = "Rasterized as white alpha masks and packed into spritesheets."

    fs.writeDir("release/src")
    fs.writeDir("release/manifests")
    fs.writeFile(`release/src/{set}.luau`, "--!strict\n\nreturn " .. literal(catalog, "") .. "\n")
    fs.writeFile(`release/manifests/{set}.json`, serde.encode("json", manifest, true))
end
