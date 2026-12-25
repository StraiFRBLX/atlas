--!strict

--[[
lucide.luau

Lucide ships legacy aliases in icons/. Use tags.json for canonical names only.
The blacklist also covers brand icons from older releases requested by version.
Source: https://github.com/lucide-icons/lucide

USAGE:
> lune run iconsets/lucide latest > output/lucide.json
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")

local sets = require("../tools/sets")
local loadBlacklist = require("../tools/blacklist")
local loadPackage = require("../tools/npm")

local excluded = loadBlacklist(debug.info(1, "s"))
local catalog = loadPackage(sets.lucide.package, process.args[1], function(folder)
    local index = serde.decode("json", fs.readFile(`{folder}/tags.json`))
    local icons = {}
    for name, tags in index do
        if excluded[name] then
            continue
        end

        icons[name] = {
            tags = if #tags > 0 then tags else nil,
            styles = {
                outline = fs.readFile(`{folder}/icons/{name}.svg`),
            },
        }
    end
    return icons
end)

catalog.set = "lucide"
catalog.author = "Lucide Icons and Contributors"
-- npm lists ISC, but the bundled LICENSE also covers Feather derivatives under MIT.
catalog.license.name = "ISC and MIT Licenses"
catalog.license.spdx = "ISC AND MIT"

stdio.write(serde.encode("json", catalog) .. "\n")
