--!strict

--[[
approve.luau

GitHub can start a deployment without a review. Atlas requires a recorded
approval from a maintainer or administrator for the roblox-upload environment.

USAGE:
> lune run ci/approve
Sets ATLAS_APPROVED for the upload step if the review qualifies.
--]]

local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")

local env = process.env
local token = assert(env.GH_TOKEN, "Missing GitHub token")
local function github(path: string)
    local response = net.request({
        url = `https://api.github.com/repos/{env.GITHUB_REPOSITORY}/{path}`,
        headers = {
            Authorization = `Bearer {token}`,
            ["User-Agent"] = "Atlas",
        },
    })
    assert(response.ok, `GitHub {path}: HTTP {response.statusCode}`)
    return serde.decode("json", response.body)
end

local function approvedUpload(review: any): boolean
    if review.state ~= "approved" then
        return false
    end
    for _, environment in review.environments do
        if environment.name == "roblox-upload" then
            return true
        end
    end
    return false
end

local reviews = github(`actions/runs/{env.GITHUB_RUN_ID}/approvals`)
for _, review in reviews do
    if not approvedUpload(review) then
        continue
    end

    local reviewer = review.user.login
    local role = github(`collaborators/{reviewer}/permission`).role_name
    if role == "admin" or role == "maintain" then
        print(`Approved by {reviewer}`)
        fs.writeFile(env.GITHUB_ENV, "ATLAS_APPROVED=true\n")
        return
    end
end

error("The roblox-upload environment requires approval by a maintainer or administrator.")
