--!strict

--[[
hugeicons.luau

The CommonJS bundle declares each Stroke Rounded drawing once, then exports
aliases. Read the declarations as data without running the package's JavaScript.
Source: https://www.npmjs.com/package/@hugeicons/core-free-icons

USAGE:
> lune run iconsets/hugeicons latest > output/hugeicons.json
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")

local sets = require("../tools/sets")
local loadBlacklist = require("../tools/blacklist")
local loadPackage = require("../tools/npm")

-- Keep numbered variants and grid dimensions intact: Home01, ArrowDownAZ, Grid2x2Check.
local function iconName(stem: string): string
    return stem:gsub("(%u)(%u%l)", "%1-%2")
        :gsub("([%l%d])(%u)", "%1-%2")
        :gsub("(%a)(%d[%dx]*)", "%1-%2")
        :lower()
end

local shapes = { path = true, circle = true, ellipse = true, rect = true }
local function toSvg(name: string, data: string): string
    -- The node arrays are JSON apart from unquoted object keys.
    local json = data:gsub("(%w+):", '"%1":')
    local nodes = serde.decode("json", json)
    local parts = { '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none">' }
    for _, node in nodes do
        local tag, attributes = node[1], node[2]
        assert(shapes[tag], `Unexpected Hugeicons shape in {name}: {tag}`)
        table.insert(parts, `<{tag}`)
        for key, value in attributes do
            if key == "key" then
                continue
            end
            assert(key:match("^%a+$") and value:match("^[%w .(),%-]+$"), `Invalid SVG attribute in {name}: {key}`)
            local attribute = key:gsub("%u", "-%0"):lower()
            table.insert(parts, ` {attribute}="{value}"`)
        end
        table.insert(parts, "/>")
    end
    table.insert(parts, "</svg>")
    return table.concat(parts)
end

local excluded = loadBlacklist(debug.info(1, "s"))
local info = sets.hugeicons
local catalog = loadPackage(info.package, process.args[1], function(folder)
    local source = fs.readFile(`{folder}/dist/cjs/index.js`)
    local icons = {}
    for declaration in source:gmatch("const ([^;]+);") do
        local stem, data = declaration:match("^(%w+)Icon%s*=%s*(%b[])%s*$")
        assert(stem and data, "Unexpected Hugeicons declaration format")
        local name = iconName(stem)
        if excluded[name] then
            continue
        end
        assert(not icons[name], `Duplicate Hugeicons name: {name}`)
        icons[name] = { styles = { [info.defaultStyle] = toSvg(name, data) } }
    end
    assert(next(icons), "No Hugeicons drawings found")
    return icons
end)

assert(catalog.license.spdx == "MIT", "Review the updated Hugeicons license before importing")
catalog.set = "hugeicons"
catalog.author = "Hugeicons"
catalog.license.name = "MIT License"

stdio.write(serde.encode("json", catalog) .. "\n")
