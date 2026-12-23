--!strict

--[[
sheets.luau

Each icon and style pair keeps its slot across releases. New pairs go at the
end of the grid so that adding one icon doesn't force a reupload of every sheet.
--]]

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local render = require("./render")

local width = 1024
local size = 128
local columns = width // size
local capacity = columns * columns

local sheets = {}

-- Keep vacant slots in the manifest, but replace SVGs with zero-based slots in the catalog.
function sheets.prepare(catalog: any, slots: {string})
    local assigned = {}
    for index, key in slots do
        assigned[key] = index - 1
    end

    local drawings = {}
    local additions = {}
    for name, icon in catalog.icons do
        for style, svg in icon.styles do
            local key = `{style}/{name}`
            drawings[key] = {
                -- resvg ignores CSS variables. Use the fallback opacity for Solar's duotone icons.
                svg = svg:gsub("var%(%-%-[%w_-]+,%s*([^()]+)%)", "%1"),
                license = icon.license or catalog.license.spdx,
            }
            if assigned[key] == nil then
                table.insert(additions, key)
            end
        end
    end

    table.sort(additions)
    for _, key in additions do
        assigned[key] = #slots
        table.insert(slots, key)
    end
    for name, icon in catalog.icons do
        for style in icon.styles do
            icon.styles[style] = assigned[`{style}/{name}`]
        end
    end

    catalog.grid = { size = size, gutter = 0, columns = columns }
    return drawings, math.ceil(#slots / capacity)
end

local function licenseExpression(catalog: any, used: { [string]: boolean }): string
    if catalog.license then
        return catalog.license.spdx
    end

    -- Solar mixes licenses. A fully vacant sheet falls back to the set's licenses.
    local identifiers = {}
    for id in (if next(used) then used else catalog.licenses) do
        table.insert(identifiers, id)
    end
    table.sort(identifiers)
    return table.concat(identifiers, " AND ")
end

function sheets.build(folder: string, number: number, catalog: any, slots: {string}, drawings: any)
    local first = (number - 1) * capacity + 1
    local icons = {}
    local names = {}
    local used = {}
    for index = first, math.min(first + capacity - 1, #slots) do
        local key = slots[index]
        local drawing = drawings[key]
        if drawing then
            used[drawing.license] = true
        end
        table.insert(icons, if drawing then drawing.svg else "")
        table.insert(names, if drawing then key else "(removed)")
    end

    local path = `{folder}/{number}`
    render(path, icons, width, catalog.grid)
    return {
        hash = serde.hash("sha256", fs.readFile(`{path}.png`)),
        spdx = licenseExpression(catalog, used),
    }, names
end

return sheets
