--!strict

--[[
weekly.luau

Compare npm's latest release with main and the open iconset PR. A pending
review stays valid until its artifact expires or its build inputs change.
--]]

local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")

local github = require("./github")
local sets = require("./sets")

local set = assert(process.env.ICONSET)
local info = sets[set]
local reviewId = process.env.REVIEW_ID
if reviewId then
    local index = fs.readFile(`output/review/{set}/review.txt`)
    fs.writeDir("updates")
    fs.writeFile(`updates/{set}.txt`, `{index}\nReview ID: {reviewId}\n`)
    return
end

local response = net.request(`https://registry.npmjs.org/{info.package}/latest`)
assert(response.ok, `npm registry: HTTP {response.statusCode}`)
local version = serde.decode("json", response.body).version
assert(version:match("^%d+%.%d+%.%d+[%w%.%+%-]*$"), "Invalid npm version")

local path = `manifests/{set}.json`
local base = if fs.isFile(path) then fs.readFile(path) else ""
if base ~= "" and serde.decode("json", base).version == version then
    print(`{set} {version} is already on main`)
    return
end

local blacklist = fs.readFile(`iconsets/{set}_blacklist.json`)
local fingerprint = serde.hash("sha256", base .. blacklist)
local proposal = github.proposal(set)
if proposal and proposal.version == version then
    if proposal.artifact == "0" then
        print(`{set} {version} is ready to merge`)
        return
    end
    local preview = github.get(`actions/artifacts/{proposal.artifact}`, true)
    if preview and not preview.expired and proposal.fingerprint == fingerprint then
        print(`{set} {version} already has a current review`)
        return
    end
end

github.output({ version = version, fingerprint = fingerprint, title = `Update {info.fullName} to {version}` })
