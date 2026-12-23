--!strict

--[[
process.luau

Builds the review artifact from a saved catalog or an iconset release.
The index follows the grid so reviewers can identify each icon by position.

USAGE:
> lune run ci/process tabler latest
Builds the latest Tabler release in output/review/tabler/.

> lune run ci/process output/tabler.json
Uses a saved catalog instead of the npm release.
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local sheets = require("./sheets")

local input = assert(process.args[1], "Expected a catalog path or an iconset and version")
local function readCatalog(version: string?)
    if not version then
        return fs.readFile(input)
    end

    assert(input:match("^[%w_-]+$"), "Invalid iconset name")
    assert(version == "latest" or version:match("^%d+%.%d+%.%d+[%w%.%+%-]*$"), "Expected latest or an exact npm version")
    local result = process.exec("lune", { "run", `iconsets/{input}.luau`, version })
    assert(result.ok, result.stderr)
    return result.stdout
end

local catalog = serde.decode("json", readCatalog(process.args[2]))
local set = catalog.set
assert(set:match("^[%w_-]+$"), "Invalid iconset name")

local folder = `output/review/{set}`
local manifest = `manifests/{set}.json`
local previousSource = if fs.isFile(manifest) then fs.readFile(manifest) else ""
local previous = if previousSource ~= "" then serde.decode("json", previousSource) else {}
local slots = previous.slots or {}
local previousSheets = previous.sheets or {}

local drawings, count = sheets.prepare(catalog, slots)
assert(count > 0, `No icons in {input}`)
local columns = catalog.grid.columns

fs.writeDir(folder)
for _, file in fs.readDir(folder) do
    if file:match("^%d+%.png$") or file:match("^%d+%.preview%.png$") then
        fs.removeFile(`{folder}/{file}`)
    end
end

local review = {}
local manifestSheets = {}
local changed = 0
for number = 1, count do
    local sheet, names = sheets.build(folder, number, catalog, slots, drawings)
    local old = previousSheets[number]
    local status = "upload"
    if old and old.hash == sheet.hash and old.spdx == sheet.spdx and old.id then
        sheet.id = old.id
        status = `reuse {old.id}`
    else
        changed += 1
    end
    manifestSheets[number] = sheet
    table.insert(review, `Sheet {number} ({status})`)
    for row = 1, #names, columns do
        table.insert(review, table.concat(names, " | ", row, math.min(row + columns - 1, #names)))
    end
    table.insert(review, "")
end

fs.writeFile(`{folder}/review.txt`, table.concat(review, "\n"))
fs.writeFile(`{folder}/catalog.json`, serde.encode("json", catalog, true))
local reviewState = {
    slots = slots,
    sheets = manifestSheets,
    base = serde.hash("sha256", previousSource),
    blacklist = serde.hash("sha256", fs.readFile(`iconsets/{set}_blacklist.json`)),
}
fs.writeFile(`{folder}/manifest.json`, serde.encode("json", reviewState, true))
print(`{set} {catalog.version}: {count} sheets in {folder}`)

local summary = process.env.GITHUB_STEP_SUMMARY
if summary then
    local counts = `Review {set} {catalog.version}: {changed} of {count} sheets need uploading.`
    local instructions = "Check the previews against review.txt, the blacklist and the license in catalog.json before approving."
    fs.writeFile(summary, `{counts}\n\n{instructions}\n`)
end
