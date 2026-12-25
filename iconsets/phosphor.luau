--!strict

--[[
phosphor.luau

Only the regular weight uses unsuffixed names. Read those directly rather
than executing the npm package's JavaScript catalog.
Source: https://github.com/phosphor-icons/core

USAGE:
> lune run iconsets/phosphor latest > output/phosphor.json
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")

local sets = require("../tools/sets")
local loadBlacklist = require("../tools/blacklist")
local loadPackage = require("../tools/npm")

local excluded = loadBlacklist(debug.info(1, "s"))
local weights = { "thin", "light", "bold", "fill", "duotone" }
local catalog = loadPackage(sets.phosphor.package, process.args[1], function(folder)
    local assets = `{folder}/assets`
    local icons = {}
    for _, file in fs.readDir(`{assets}/regular`) do
        local name = file:match("^(.+)%.svg$")
        -- Include variants such as gitlab-logo-simple in the logo exclusion.
        if not name or excluded[name] or name:find("-logo", 1, true) then
            continue
        end

        local styles: { [string]: string } = { regular = fs.readFile(`{assets}/regular/{file}`) }
        for _, weight in weights do
            styles[weight] = fs.readFile(`{assets}/{weight}/{name}-{weight}.svg`)
        end
        icons[name] = { styles = styles }
    end
    return icons
end)

catalog.set = "phosphor"
catalog.author = "Phosphor Icons"
catalog.license.name = "MIT License"

stdio.write(serde.encode("json", catalog) .. "\n")
