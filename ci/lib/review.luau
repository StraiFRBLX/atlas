--!strict

--[[
review.luau

The npm version alone can't identify a review. A new release on main can
change the slot assignments, and a blacklist edit can remove icons.
--]]

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local review = {}

function review.readBase(set: string): string
    local path = `manifests/{set}.json`
    -- An iconset has no manifest before its first approved release.
    return if fs.isFile(path) then fs.readFile(path) else ""
end

function review.readBlacklist(set: string): string
    return fs.readFile(`iconsets/{set}_blacklist.json`)
end

function review.hashInputs(set: string, base: string): (string, string)
    local blacklist = review.readBlacklist(set)
    return serde.hash("sha256", base), serde.hash("sha256", blacklist)
end

function review.readSheet(folder: string, number: number, hash: string): string
    local png = fs.readFile(`{folder}/{number}.png`)
    assert(serde.hash("sha256", png) == hash, `Sheet {number} changed after review`)
    return png
end

return review
