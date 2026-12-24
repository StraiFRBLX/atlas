--!strict

--[[
upload.luau

The upload job uses the exact PNGs the maintainer reviewed. Roblox assigns
image IDs before moderation finishes, so an ID alone doesn't qualify a sheet for release.

USAGE:
> lune run ci/upload
Updates manifests/<set>.json after every sheet passes moderation.
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")

local assets = require("./assets")
local sets = require("./sets")

local concurrency = 6

local function parallel(count: number, work: (number) -> ())
    if count == 0 then
        return
    end

    local caller = coroutine.running()
    local remaining = math.min(count, concurrency)
    local nextIndex = 1
    local failure: string? = nil

    local function worker()
        while not failure and nextIndex <= count do
            -- Claim the index before the first operation that can yield.
            local index = nextIndex
            nextIndex += 1
            local ok, message = pcall(work, index)
            if not ok then
                failure = failure or tostring(message)
            end
        end

        -- Let in-flight uploads save their receipts even if another worker failed.
        remaining -= 1
        if remaining == 0 then
            task.defer(caller)
        end
    end

    for _ = 1, remaining do
        task.defer(worker)
    end
    coroutine.yield()
    if failure then
        error(failure, 0)
    end
end

local env = process.env
assert(env.GITHUB_ACTIONS == "true" and env.ATLAS_APPROVED == "true", "Maintainer approval required")
local user = assert(env.ROBLOX_USER_ID, "Missing ROBLOX_USER_ID")
local key = assert(env.ROBLOX_API_KEY, "Missing ROBLOX_API_KEY")
local catalog = serde.decode("json", fs.readFile("review/catalog.json"))
local manifest = serde.decode("json", fs.readFile("review/manifest.json"))
local set = catalog.set
assert(sets[set], `Unknown iconset: {set}`)
assert(not env.ICONSET or env.ICONSET == set, "Reviewed catalog does not match the requested iconset")

-- A weekly proposal may have waited while another release or exclusion landed.
local previous = `manifests/{set}.json`
local base = if fs.isFile(previous) then fs.readFile(previous) else ""
local blacklist = fs.readFile(`iconsets/{set}_blacklist.json`)
assert(serde.hash("sha256", base) == manifest.base, "The slot manifest changed. Rebuild the review.")
assert(serde.hash("sha256", blacklist) == manifest.blacklist, "The blacklist changed. Rebuild the review.")

-- Verify the complete reviewed set before creating any assets.
for number, sheet in manifest.sheets do
    assert(sheet.spdx, `Missing license for sheet {number}. Rebuild the review files.`)
    local png = fs.readFile(`review/{number}.png`)
    assert(serde.hash("sha256", png) == sheet.hash, `Sheet {number} changed after review`)
end

fs.writeDir("progress")
parallel(#manifest.sheets, function(number)
    local sheet = manifest.sheets[number]
    if not sheet.id then
        assets.submit(key, user, set, number, sheet, fs.readFile(`review/{number}.png`))
    end
end)

-- Poll in rounds so a slow review never occupies a worker between requests.
local pending = manifest.sheets
for attempt = 1, 60 do
    local reviewing = {}
    parallel(#pending, function(index)
        local sheet = pending[index]
        if not assets.isApproved(key, sheet.id) then
            table.insert(reviewing, sheet)
        end
    end)
    if #reviewing == 0 then
        break
    end
    assert(attempt < 60, `{#reviewing} images still await moderation, including {reviewing[1].id}`)
    pending = reviewing
    task.wait(10)
end

-- Slots retain removed variants. Only the reviewed catalog defines active icons.
local release = {
    author = catalog.author,
    version = catalog.version,
    publishedAt = catalog.publishedAt,
    source = catalog.source,
    licenses = catalog.licenses or { [catalog.license.spdx] = catalog.license },
    grid = catalog.grid,
    icons = catalog.icons,
    slots = manifest.slots,
    sheets = manifest.sheets,
}
fs.writeDir("manifests")
fs.writeFile(previous, serde.encode("json", release, true))

if env.GITHUB_OUTPUT then
    local github = require("./github")
    github.output({ version = catalog.version, name = sets[set].fullName })
end
