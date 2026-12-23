--!strict

--[[
viewer.luau

GitHub renders these pages on the private draft branch. Each SVG places the
original sheet over a dark background so white icons work in either theme.

USAGE:
> lune run ci/viewer solar 12345
Writes the review pages for artifact 12345 under updates/solar/12345/.
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local sets = require("./sets")

local set, id = process.args[1], process.args[2]
local info = assert(sets[set], "Expected an iconset name")
assert(id and id:match("^%d+$"), "Expected a review artifact ID")

local folder = `output/review/{set}`
local manifest = serde.decode("json", fs.readFile(`{folder}/manifest.json`))
local output = `updates/{set}/{id}`
fs.writeDir(output)

local perPage = 8
local count = #manifest.sheets
local pages = math.ceil(count / perPage)
local image = [=[<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 1024 1024" width="1024" height="1024">
<rect width="1024" height="1024" fill="#181818"/>
<image width="1024" height="1024" xlink:href="data:image/png;base64,%s"/>
</svg>]=]

for page = 1, pages do
    local links = { `Page {page} of {pages}` }
    if page > 1 then
        table.insert(links, `[Previous]({page - 1}.md)`)
    end
    if page < pages then
        table.insert(links, `[Next]({page + 1}.md)`)
    end
    local navigation = table.concat(links, " | ")
    local lines = { `# {info.fullName}`, navigation }
    for number = (page - 1) * perPage + 1, math.min(page * perPage, count) do
        local file = `{folder}/{number}.png`
        local png = fs.readFile(file)
        assert(serde.hash("sha256", png) == manifest.sheets[number].hash, `Sheet {number} changed after review`)
        local encoded = process.exec("base64", { "-w", "0" }, { stdio = { stdin = png } })
        assert(encoded.ok, encoded.stderr)
        fs.writeFile(`{output}/{number}.svg`, string.format(image, encoded.stdout))

        table.insert(lines, `## Sheet {number} of {count}`)
        table.insert(lines, `[![Sheet {number}]({number}.svg)]({number}.svg)`)
    end
    if pages > 1 then
        table.insert(lines, navigation)
    end
    fs.writeFile(`{output}/{page}.md`, table.concat(lines, "\n\n") .. "\n")
end
