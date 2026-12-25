--!strict

--[[
build.luau

The editor needs every icon name for autocomplete, but it doesn't need
thousands of lines of license text and sprite data. We keep the names
in a separate module so opening Atlas doesn't load the catalogs.

USAGE:
> embr run build
Run this after cloning Atlas. We don't check src/Generated/ into Git.
--]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")

local sets = require("../tools/sets")

local function sortedKeys(values: any)
    local keys = {}
    for key in values do
        table.insert(keys, key)
    end
    table.sort(keys)
    return keys
end

-- Quote upstream names and license text as data, never as Luau expressions.
local function literal(value: any): string
    if type(value) == "string" then
        return string.format("%q", value)
    elseif type(value) ~= "table" then
        return tostring(value)
    end

    local fields = {}
    for _, key in sortedKeys(value) do
        local field = if type(key) == "number" then "" else string.format("[%q] = ", key)
        table.insert(fields, field .. literal(value[key]))
    end
    return "{" .. table.concat(fields, ", ") .. "}"
end

-- Keep the attribution and license terms in the module. The build manifest retains
-- the original notices, including links that don't belong in the Roblox package.
local function runtimeLicenses(licenses: any)
    local result = {}
    for id, original in licenses do
        local license = table.clone(original)
        license.source = nil
        if id == "CC-BY-4.0" then
            -- The introductory notes and the trademark appendix aren't license terms.
            license.text = assert(original.text:match("(Creative Commons Attribution 4%.0 International Public License\n.-)\n===+"),
                "Could not identify the CC BY 4.0 license terms")
            license.notice = original.notice:gsub("For more details, please visit: [^\n]+\n+", "")
                :gsub("%[([^%]]+)%]%(https?://[^%)]+%)", "%1")
        elseif id == "Apache-2.0" then
            -- Omit the header URL and the appendix's sample attribution, not the license terms.
            local terms = assert(original.text:match("(Apache License.-END OF TERMS AND CONDITIONS)"),
                "Could not identify the Apache 2.0 license terms")
            license.text = terms:gsub("[ \t]+https?://www%.apache%.org/licenses/\r?\n", "")
        elseif id == "MIT" then
            license.text = original.text:gsub(" %(see https?://[^%)]+%)", "")
        end
        result[id] = license
    end
    return result
end

local function generate(set: string, catalog: any)
    local info = assert(sets[set], `Unknown iconset: {set}`)
    local sheets = {}
    for number, sheet in catalog.sheets do
        assert(sheet.id, `Sheet {number} has no approved image`)
        sheets[number] = `rbxassetid://{sheet.id}`
    end

    local icons = sortedKeys(catalog.icons)
    local styles = {}
    local variants = 0
    local capacity = catalog.grid.columns ^ 2
    for name, icon in catalog.icons do
        assert(name ~= "" and not name:find("\n"), `Expected a single-line icon name in {set}`)
        assert(icon.styles[info.defaultStyle], `{set}/{name} has no default style "{info.defaultStyle}"`)
        for style, slot in icon.styles do
            assert(catalog.slots[slot + 1] == `{style}/{name}`, `Invalid slot for {set}/{style}/{name}`)
            assert(sheets[slot // capacity + 1], `Missing sheet for {set}/{style}/{name}`)
            styles[style] = true
            variants += 1
        end
    end

    local styleNames = sortedKeys(styles)

    local header = [=[--!strict

--[[
%s.luau

The slots in icons[name].styles start at zero and span all sheets.
The first sheet is sheets[1], not sheets[0].
--]]

type Icon = {
    styles: { [string]: number },
    category: string?,
    tags: { string }?,
    author: string?,
    license: string?,
}
]=]
    local lines = {
        string.format(header, set),
        "return {",
        `    set = {literal(set)},`,
        `    fullName = {literal(info.fullName)},`,
        `    author = {literal(catalog.author)},`,
        `    version = {literal(catalog.version)},`,
        `    publishedAt = {literal(catalog.publishedAt)},`,
        `    licenses = {literal(runtimeLicenses(catalog.licenses))},`,
        '    modifications = "Rasterized as white alpha masks and packed into spritesheets.",',
        `    iconCount = {#icons},`,
        `    variantCount = {variants},`,
        `    styles = {literal(styleNames)},`,
        `    grid = {literal(catalog.grid)},`,
        `    sheets = {literal(sheets)},`,
        "    icons = {",
    }
    -- One line per icon keeps release diffs local to the names that changed.
    for _, name in icons do
        table.insert(lines, `        [{literal(name)}] = {literal(catalog.icons[name])} :: Icon,`)
    end
    table.insert(lines, "    },\n}\n")
    local source = table.concat(lines, "\n")
    local lower = source:lower()
    assert(not lower:find("https?://") and not lower:find("www%.") and not lower:find("creativecommons%.org"),
        `Off-site link in {set} metadata. Review the upstream notices before exporting.`)
    return source, icons, styleNames
end

local output = "src/Generated"
fs.writeDir(output)
local files = fs.readDir("manifests")
table.sort(files)

local styles, declarations, properties = {}, {}, {}
for _, file in files do
    local set = file:match("^([%w_]+)%.json$")
    if not set then
        continue
    end

    local catalog = serde.decode("json", fs.readFile(`manifests/{file}`))
    local module, names, styleNames = generate(set, catalog)
    luau.compile(module)
    fs.writeFile(`{output}/{set}.luau`, module)

    local default = sets[set].defaultStyle
    local variants = {}
    for _, style in styleNames do
        table.insert(variants, string.format("%q", style))
    end
    local key = string.format("%q", set)
    table.insert(styles, `    [{key}]: {table.concat(variants, " | ")},`)

    -- One string per set costs less to analyze than a union of thousands of names.
    local nameList = literal(table.concat(names, "\n"))
    table.insert(declarations, `type Icons_{set} = iconProperties<Icon<{key}>, {nameList}>`)
    table.insert(declarations, `local icons_{set}: Icons_{set} = Set({key} :: {key}, {string.format("%q", default)})`)
    table.insert(properties, `    [{key}] = icons_{set},`)
end

assert(#properties > 0, "No released iconsets found")
local source = string.format([=[--!strict

-- Generated by ci/build.luau. Set creates each icon only when you use it.
local Set = require("../Set")

export type Icon<S> = Set.Icon<S>
export type Styles = {
%s
}

type function iconProperties(icon, names)
    local properties = types.newtable()
    for name in string.gmatch(names:value() :: string, "[^\n]+") do
        properties:setproperty(types.singleton(name), icon)
    end
    return properties
end

%s

return table.freeze({
%s
})
]=], table.concat(styles, "\n"), table.concat(declarations, "\n"), table.concat(properties, "\n"))
luau.compile(source)
fs.writeFile(`{output}/Names.luau`, source)

-- A removed manifest must not leave a module in the next local package.
for _, file in fs.readDir(output) do
    local set = file:match("^([%w_]+)%.luau$")
    if set and set ~= "Names" and not fs.isFile(`manifests/{set}.json`) then
        fs.removeFile(`{output}/{file}`)
    end
end
