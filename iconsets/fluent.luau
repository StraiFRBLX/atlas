--!strict

--[[
fluent.luau

Use the largest default-locale drawing for each monochrome style. Atlas
renders 64px masks, so smaller sizes and the color palette would be lost.
Source: https://github.com/microsoft/fluentui-system-icons

USAGE:
> lune run iconsets/fluent latest > output/fluent.json
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")

local sets = require("../tools/sets")
local loadBlacklist = require("../tools/blacklist")
local loadPackage = require("../tools/npm")

-- The npm tarball omits the repository's LICENSE.
-- https://github.com/microsoft/fluentui-system-icons/blob/953b27cf2619d09f10a700ab48f11f423140e1aa/LICENSE
local license = [[MIT License

Copyright (c) 2020 Microsoft Corporation

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
]]

local excluded = loadBlacklist(debug.info(1, "s"))
local info = sets.fluent
local catalog = loadPackage(info.package, process.args[1], function(folder)
    local assets = `{folder}/icons`
    local sizes: { [string]: { [string]: number } } = {}
    for _, file in fs.readDir(assets) do
        local name, size, style = file:match("^(.+)_(%d+)_(%a+)%.svg$")
        if style ~= "regular" and style ~= "filled" and style ~= "light" then
            continue
        end

        local variants = sizes[name] or {}
        variants[style] = math.max(variants[style] or 0, tonumber(size) :: number)
        sizes[name] = variants
    end

    local icons = {}
    for stem, variants in sizes do
        local name = stem:gsub("_", "-")
        if excluded[name] or not variants[info.defaultStyle] then
            continue
        end

        local styles = {}
        for style, size in variants do
            styles[style] = fs.readFile(`{assets}/{stem}_{size}_{style}.svg`)
        end
        icons[name] = { styles = styles }
    end
    return icons
end, license)

assert(catalog.license.spdx == "MIT", "Review the updated Fluent license before importing")
catalog.set = "fluent"
catalog.author = "Microsoft Corporation"
catalog.license.name = "MIT License"

stdio.write(serde.encode("json", catalog) .. "\n")
