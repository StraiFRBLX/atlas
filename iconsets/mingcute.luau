--!strict

--[[
mingcute.luau

Core Regular and Core Filled share filenames. Use the published SVG stems
rather than the mixed-case, underscored names in the metadata.
Source: https://github.com/mingcute-design/mingcute-icons/tree/main/packages/svg

USAGE:
> lune run iconsets/mingcute latest > output/mingcute.json
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")

local sets = require("../tools/sets")
local loadBlacklist = require("../tools/blacklist")
local loadPackage = require("../tools/npm")

local excluded = loadBlacklist(debug.info(1, "s"))
local catalog = loadPackage(sets.mingcute.package, process.args[1], function(folder)
    local records = serde.decode("json", fs.readFile(`{folder}/core-regular/metadata.json`))
    local icons = {}
    for _, record in records do
        local name = assert(record.file:match("^([a-z0-9-]+)%.svg$"), `Invalid MingCute filename: {record.file}`)
        if excluded[name] or record.category == "brands" or record.category == "cryptocurrency" then
            continue
        end

        icons[name] = {
            category = record.category,
            styles = {
                regular = fs.readFile(`{folder}/core-regular/{record.file}`),
                filled = fs.readFile(`{folder}/core-filled/{record.file}`),
            },
        }
    end
    return icons
end)

assert(catalog.license.spdx == "Apache-2.0", "Review the updated MingCute license before importing")
catalog.set = "mingcute"
catalog.author = "MingCute Design"
catalog.license.name = "Apache License 2.0"

stdio.write(serde.encode("json", catalog) .. "\n")
