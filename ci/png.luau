--!strict

--[[
png.luau

The renderer needs only the alpha channel from resvg, but it checks both gray
and alpha after compression. Both inputs use 8-bit samples without interlacing.
--]]

local serde = require("@lune/serde")

local png = {}
local signature = "\137PNG\r\n\26\n"
-- PNG checksums cover the chunk name and data, but not the length.
local crc = {}
for byte = 0, 255 do
    local value = byte
    for _ = 1, 8 do
        local polynomial = if value % 2 == 1 then 0xedb88320 else 0
        value = bit32.bxor(bit32.rshift(value, 1), polynomial)
    end
    crc[byte] = value
end

local function chunk(name: string, data: string): string
    local body = name .. data
    local checksum = 0xffffffff
    for i = 1, #body do
        local index = bit32.band(bit32.bxor(checksum, string.byte(body, i)), 255)
        checksum = bit32.bxor(bit32.rshift(checksum, 8), crc[index])
    end
    return string.pack(">I4", #data) .. body .. string.pack(">I4", bit32.bnot(checksum))
end

-- Each row starts with a zero filter byte. Grayscale plus alpha keeps the
-- transparent pixels white without storing three identical color channels.
function png.encode(width: number, rows: buffer, alpha: boolean): string
    local header = string.pack(">I4I4BBBBB", width, width, 8, if alpha then 4 else 0, 0, 0, 0)
    return signature .. chunk("IHDR", header) .. chunk("IDAT", serde.compress("zlib", rows)) .. chunk("IEND", "")
end

local function paeth(left: number, above: number, corner: number): number
    -- Pick the neighbor closest to left + above - corner. PNG breaks ties in this order.
    local leftDistance = math.abs(above - corner)
    local aboveDistance = math.abs(left - corner)
    local cornerDistance = math.abs(left + above - 2 * corner)
    if leftDistance <= aboveDistance and leftDistance <= cornerDistance then
        return left
    end
    return if aboveDistance <= cornerDistance then above else corner
end

-- PNG filters predict each channel independently. For resvg's RGBA output
-- we only need alpha. For the optimized sheet we verify both gray and alpha.
function png.decode(data: string, width: number, rgba: boolean): buffer
    local w, h, depth, color, compression, filter, interlace = string.unpack(">I4I4BBBBB", data, 17)
    assert(w == width and h == width and depth == 8 and interlace == 0, "Unexpected PNG dimensions or format")
    assert(color == (if rgba then 6 else 4) and compression == 0 and filter == 0, "Unexpected PNG encoding")

    local blocks = {}
    local offset = 9
    while offset <= #data do
        local length, name = string.unpack(">I4c4", data, offset)
        if name == "IDAT" then
            table.insert(blocks, data:sub(offset + 8, offset + 7 + length))
        end
        offset += length + 12
    end

    local rows = buffer.fromstring(serde.decompress("zlib", table.concat(blocks)))
    local channels = if rgba then 4 else 2
    local stride = width * channels + 1
    local step = if rgba then 4 else 1
    for row = 0, width - 1 do
        local start = row * stride
        local mode = buffer.readu8(rows, start)
        if mode == 0 then
            continue
        end
        assert(mode <= 4, "Unknown PNG filter")
        buffer.writeu8(rows, start, 0)
        for i = start + step, start + stride - 1, step do
            local left = if i > start + channels then buffer.readu8(rows, i - channels) else 0
            local above = if row > 0 then buffer.readu8(rows, i - stride) else 0
            -- The four filters predict the byte from the left, above, their average, or Paeth.
            local prediction = left
            if mode == 2 then
                prediction = above
            elseif mode == 3 then
                prediction = (left + above) // 2
            elseif mode == 4 then
                local corner = if row > 0 and i > start + channels then buffer.readu8(rows, i - stride - channels) else 0
                prediction = paeth(left, above, corner)
            end
            -- writeu8 wraps the sum modulo 256, as PNG requires.
            buffer.writeu8(rows, i, buffer.readu8(rows, i) + prediction)
        end
    end
    return rows
end

return png
