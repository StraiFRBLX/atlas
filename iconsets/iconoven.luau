--!strict

--[[
iconoven.luau

IconOven ships duplicate SVGs under alternate names. The catalog uses the
canonical names in icons.json and keeps both round and sharp variants.
Source: https://iconoven.com

USAGE:
> lune run iconsets/iconoven latest > output/iconoven.json
Saves the latest IconOven catalog with its license and scope notice.
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")

local sets = require("../tools/sets")
local loadBlacklist = require("../tools/blacklist")
local loadPackage = require("../tools/npm")

local excluded = loadBlacklist(debug.info(1, "s"))
local catalog = loadPackage(sets.iconoven.package, process.args[1], function(folder)
    local index = serde.decode("json", fs.readFile(`{folder}/icons.json`))
    local icons = {}

    for _, name in index.names do
        if excluded[name] then
            continue
        end

        icons[name] = {
            styles = {
                round = fs.readFile(`{folder}/round/{name}.svg`),
                sharp = fs.readFile(`{folder}/sharp/{name}.svg`),
            },
        }
    end

    return icons
end)

catalog.set = "iconoven"
catalog.author = "Appic Marketing LLC"

-- The license starts with a scope notice before the MIT text.
catalog.license.name = "MIT License"

stdio.write(serde.encode("json", catalog) .. "\n")
