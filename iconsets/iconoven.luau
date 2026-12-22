--!strict

--[[
iconoven.luau

Handles preparation and handover to the rest of the CI process.
Iconset: https://iconoven.com

Certain icons are excluded in order to align with the
Roblox Terms of Service & Community Standards.

Usage:
    lune run iconsets/iconoven.luau <"version"|latest> > output/iconoven.json
    -> Creates a `iconoven.json` file in the untracked output directory of the project.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")

local loadPackage = require("../tools/npm")

local blacklist = fs.readFile(debug.info(1, "s") .. "_blacklist.json")
local excluded = {}
for _, name in serde.decode("json", blacklist) do
    excluded[name] = true
end

local catalog = loadPackage("@iconoven/svg", process.args[1], function(folder)
    local index = serde.decode("json", fs.readFile(`{folder}/icons.json`))
    local icons = {}

    -- The names list omits duplicate files that IconOven ships for aliases.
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
