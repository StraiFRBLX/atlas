--!strict

--[[
weekly.luau

Compare npm's latest release with main and the latest iconset PR. A pending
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
-- Refresh drafts made before the viewer, even if their npm version hasn't changed.
local fingerprint = serde.hash("sha256", "viewer-v1:" .. base .. blacklist)
local proposal = github.proposal(set, true)
if proposal and proposal.version == version then
    if proposal.reopen ~= "" then
        print(`{set} {version} was closed; waiting for a new release`)
        return
    end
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

github.output({
    version = version,
    fingerprint = fingerprint,
    title = `Update {info.fullName} to {version}`,
    reopen = if proposal then proposal.reopen else "",
    head = if proposal then proposal.head else "",
})
