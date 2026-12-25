--!strict

--[[
process.luau

If an icon looks wrong, find its row and column in review.txt to get
its name and style. Empty slots mark icons we removed in earlier releases.

USAGE:
> lune run ci/process tabler latest
You can replace latest with an exact npm version.

> lune run ci/process output/tabler.json
Use a saved catalog to try changes without another npm download.
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local review = require("./lib/review")
local sheets = require("./lib/sheets")

local function readCatalog(input: string, version: string?)
    if not version then
        return fs.readFile(input)
    end

    assert(input:match("^[%w_-]+$"), "Invalid iconset name")
    assert(version == "latest" or version:match("^%d+%.%d+%.%d+[%w%.%+%-]*$"), "Expected latest or an exact npm version")
    local result = process.exec("lune", { "run", `iconsets/{input}.luau`, version })
    assert(result.ok, result.stderr)
    return result.stdout
end

local input = assert(process.args[1], "Expected a catalog path or an iconset and version")
local catalog = serde.decode("json", readCatalog(input, process.args[2]))
local set = catalog.set
assert(set:match("^[%w_-]+$"), "Invalid iconset name")

local folder = `output/review/{set}`
local base = review.readBase(set)
local previous = if base ~= "" then serde.decode("json", base) else {}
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

local lines = {}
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
    table.insert(lines, `Sheet {number} ({status})`)
    for row = 1, #names, columns do
        table.insert(lines, table.concat(names, " | ", row, math.min(row + columns - 1, #names)))
    end
    table.insert(lines, "")
end

fs.writeFile(`{folder}/review.txt`, table.concat(lines, "\n"))
fs.writeFile(`{folder}/catalog.json`, serde.encode("json", catalog, true))
local baseHash, blacklistHash = review.hashInputs(set, base)
local reviewState = {
    slots = slots,
    sheets = manifestSheets,
    base = baseHash,
    blacklist = blacklistHash,
}
fs.writeFile(`{folder}/manifest.json`, serde.encode("json", reviewState, true))
print(`{set} {catalog.version}: {count} sheets in {folder}`)

local summary = process.env.GITHUB_STEP_SUMMARY
if summary then
    local counts = `Review {set} {catalog.version}: {changed} of {count} sheets need uploading.`
    fs.writeFile(summary, `{counts}\n`)
end
