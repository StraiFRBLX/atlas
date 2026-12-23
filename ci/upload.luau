--!strict

--[[
upload.luau

The upload job uses the exact PNGs the maintainer reviewed. Roblox assigns
image IDs before moderation finishes, so an ID alone doesn't qualify a sheet for release.

USAGE:
> lune run ci/upload
Uploads changed sheets from review/ and writes the approved release to release/.
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local assets = require("./assets")
local generate = require("./generate")

local env = process.env
assert(env.GITHUB_ACTIONS == "true" and env.ATLAS_APPROVED == "true", "Maintainer approval required")
local user = assert(env.ROBLOX_USER_ID, "Missing ROBLOX_USER_ID")
local key = assert(env.ROBLOX_API_KEY, "Missing ROBLOX_API_KEY")
local catalog = serde.decode("json", fs.readFile("review/catalog.json"))
local manifest = serde.decode("json", fs.readFile("review/manifest.json"))
local set = catalog.set

-- Verify the complete reviewed set before creating any assets.
for number, sheet in manifest.sheets do
    assert(sheet.spdx, `Missing license for sheet {number}. Rebuild the review files.`)
    local png = fs.readFile(`review/{number}.png`)
    assert(serde.hash("sha256", png) == sheet.hash, `Sheet {number} changed after review`)
end

for number, sheet in manifest.sheets do
    if sheet.id then
        continue
    end

    assets.submit(key, user, set, number, sheet, fs.readFile(`review/{number}.png`))
end

-- An upload can finish before moderation does. Recheck reused images too.
for _, sheet in manifest.sheets do
    assets.awaitApproval(key, sheet.id)
end

generate(catalog, manifest)
