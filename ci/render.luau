--!strict

--[[
render.luau

Each sheet has two versions. Roblox uses a white mask so callers can tint the
icons with ImageColor3. The review copy uses a dark background for contrast.
--]]

local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")

local png = require("./png")

return function(path: string, icons: {string}, width: number, grid: { [string]: number })
    local size = grid.size
    local images = { `<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{width}">` }

    -- An embedded SVG keeps each icon's viewBox, styles and IDs independent.
    for index, svg in icons do
        if svg == "" then
            continue
        end
        local x = (index - 1) % grid.columns * size
        local y = (index - 1) // grid.columns * size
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
    local preview = buffer.create(width * (width + 1))
    local visible = {}

    -- Each row starts with a filter byte. The input has four bytes per pixel,
    -- the white mask has two, and the grayscale preview has one.
    for y = 0, width - 1 do
        local row = y // size * grid.columns
        local input = y * (width * 4 + 1)
        local output = y * (width * 2 + 1)
        local background = y * (width + 1)
        for x = 0, width - 1 do
            local alpha = buffer.readu8(pixels, input + x * 4 + 4)
            if alpha > 0 then
                visible[row + x // size + 1] = true
            end
            -- White under transparent pixels prevents dark edges when Roblox scales the image.
            buffer.writeu8(mask, output + x * 2 + 1, 255)
            buffer.writeu8(mask, output + x * 2 + 2, alpha)
            buffer.writeu8(preview, background + x + 1, 24 + alpha * 231 // 255)
        end
    end
    for index, svg in icons do
        assert(svg == "" or visible[index], `Empty icon in {path}, slot {index - 1}: {result.stderr}`)
    end

    local file = `{path}.png`
    fs.writeFile(file, png.encode(width, mask, true))
    -- Never use --alpha here. It can discard the white under transparent pixels.
    -- Keep the color type and bit depth for the byte comparison below.
    local optimized = process.exec("oxipng", { "-o", "max", "--zopfli", "--nc", "--nb", file })
    assert(optimized.ok, optimized.stderr)
    local decoded = png.decode(fs.readFile(file), width, false)
    assert(buffer.tostring(decoded) == buffer.tostring(mask), `Optimization changed pixels in {file}`)
    fs.writeFile(`{path}.preview.png`, png.encode(width, preview, false))
end
