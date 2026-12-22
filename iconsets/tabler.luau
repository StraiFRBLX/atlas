--!strict

--[[
tabler.luau

Handles preparation and handover to the rest of the CI process.
Iconset: https://github.com/tabler/tabler-icons

Certain icons are excluded in order to align with the
Roblox Terms of Service & Community Standards.

Usage:
    lune run iconsets/tabler.luau <"version"|latest> > output/tabler.json
    -> Creates a `tabler.json` file in the untracked output directory of the project.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")

local loadPackage = require("../tools/npm")

local catalog = loadPackage("@tabler/icons", process.args[1], function(folder)
    local records = serde.decode("json", fs.readFile(`{folder}/icons.json`))
    local blacklist = fs.readFile(debug.info(1, "s") .. "_blacklist.json")
    for _, name in serde.decode("json", blacklist) do
        records[name] = nil
    end

    local icons = {}
    for name, record in records do
        if record.category == "Brand" then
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
