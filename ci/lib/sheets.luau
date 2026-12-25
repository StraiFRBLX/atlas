--!strict

--[[
sheets.luau

Sorting the whole set after one addition could shift thousands of icons
and force us to upload every sheet again. We sort only the new names and
leave a gap when an icon disappears.
--]]

local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")

local png = require("./png")

local width = 1024
local size = 64
local columns = width // size
local capacity = columns * columns

local sheets = {}

-- Keep vacant slots in the manifest, but replace SVGs with zero-based slots in the catalog.
function sheets.prepare(catalog: any, slots: { string })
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

local function render(path: string, icons: { string }): string
    local images = { `<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{width}">` }

    -- An embedded SVG keeps each icon's viewBox, styles and IDs independent.
    for index, svg in icons do
        if svg == "" then
            continue
        end
        local x = (index - 1) % columns * size
        local y = (index - 1) // columns * size
        local source = net.urlEncode(svg, true)
        table.insert(images, `<image x="{x}" y="{y}" width="{size}" height="{size}" href="data:image/svg+xml,{source}"/>`)
    end
    table.insert(images, "</svg>")

    local result = process.exec("resvg", { "--skip-system-fonts", "-", "-c" }, {
        stdio = { stdin = table.concat(images) },
    })
    assert(result.ok, result.stderr)
    local pixels = png.decode(result.stdout, width, true)
    local mask = buffer.create(width * (width * 2 + 1))
    local visible = {}

    -- Each row starts with a filter byte. RGBA uses four bytes per pixel, the mask two.
    for y = 0, width - 1 do
        local row = y // size * columns
        local input = y * (width * 4 + 1)
        local output = y * (width * 2 + 1)
        for x = 0, width - 1 do
            local alpha = buffer.readu8(pixels, input + x * 4 + 4)
            if alpha > 0 then
                visible[row + x // size + 1] = true
            end
            buffer.writeu8(mask, output + x * 2 + 1, 255)
            buffer.writeu8(mask, output + x * 2 + 2, alpha)
        end
    end
    for index, svg in icons do
        assert(svg == "" or visible[index], `Empty icon in {path}, slot {index - 1}: {result.stderr}`)
    end

    local file = `{path}.png`
    fs.writeFile(file, png.encode(width, mask))
    -- Never use --alpha here. It can discard the white under transparent pixels.
    -- Keep the color type and bit depth for the byte comparison below.
    local optimized = process.exec("oxipng", { "-o", "3", "--nc", "--nb", file })
    assert(optimized.ok, optimized.stderr)
    local data = fs.readFile(file)
    local decoded = png.decode(data, width, false)
    assert(buffer.tostring(decoded) == buffer.tostring(mask), `Optimization changed pixels in {file}`)
    return data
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

function sheets.build(folder: string, number: number, catalog: any, slots: { string }, drawings: any)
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

    local data = render(`{folder}/{number}`, icons)
    return {
        hash = serde.hash("sha256", data),
        spdx = licenseExpression(catalog, used),
    }, names
end

return sheets
