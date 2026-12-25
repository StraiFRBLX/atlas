--!strict

--[[
tabler.luau

Tabler offers a filled variant for only some icons. The catalog follows the
style list for each icon and excludes the entire Brand category.
Source: https://github.com/tabler/tabler-icons

USAGE:
> lune run iconsets/tabler latest > output/tabler.json
Saves the latest Tabler SVGs with their categories, search tags and license.
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")

local sets = require("../tools/sets")
local loadBlacklist = require("../tools/blacklist")
local loadPackage = require("../tools/npm")

local catalog = loadPackage(sets.tabler.package, process.args[1], function(folder)
    local records = serde.decode("json", fs.readFile(`{folder}/icons.json`))
    local excluded = loadBlacklist(debug.info(1, "s"))

    local icons = {}
    for name, record in records do
        if excluded[name] or record.category == "Brand" then
            continue
        end

        local styles = {}
        for style in record.styles do
            styles[style] = fs.readFile(`{folder}/icons/{style}/{name}.svg`)
        end

        icons[name] = {
            category = if record.category ~= "" then record.category else nil,
            tags = if record.tags and #record.tags > 0 then record.tags else nil,
            styles = styles,
        }
    end

    return icons
end)

catalog.set = "tabler"
catalog.author = "Paweł Kuna"
catalog.license.name = catalog.license.text:match("^%s*([^\r\n]+)")

stdio.write(serde.encode("json", catalog) .. "\n")
