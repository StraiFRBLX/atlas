--!strict

--[[
approve.luau

A maintainer can approve a weekly preview by dispatching its exact artifact ID.
Fresh manual builds still require a review of the roblox-upload deployment.

USAGE:
> lune run ci/approve
Sets ATLAS_APPROVED for the upload step once the maintainer and review match.
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local github = require("./github")

local env = process.env
local function maintainer(login: string): boolean
    local role = github.get(`collaborators/{login}/permission`).role_name
    return role == "admin" or role == "maintain"
end

local function deploymentReviewer(): string
    for _, review in github.get(`actions/runs/{env.GITHUB_RUN_ID}/approvals`) do
        if review.state ~= "approved" then
            continue
        end
        for _, environment in review.environments do
            if environment.name == "roblox-upload" and maintainer(review.user.login) then
                return review.user.login
            end
        end
    end
    error("The roblox-upload environment requires approval by a maintainer or administrator.")
end

local function weeklyReviewer(id: string): string
    assert(env.GITHUB_EVENT_NAME == "workflow_dispatch" and env.GITHUB_REF == "refs/heads/main"
        and env.GITHUB_RUN_ATTEMPT == "1", "Start a fresh approval from main")
    assert(id:match("^%d+$") and maintainer(env.GITHUB_ACTOR), "A maintainer must supply a numeric review ID")
    local proposal = github.proposal(env.ICONSET)
    assert(proposal and proposal.artifact == id, "Review the current proposal before uploading")

    local artifact = github.get(`actions/artifacts/{id}`)
    assert(not artifact.expired and artifact.name == `weekly-{env.ICONSET}`, "Missing or expired weekly preview")
    local run = artifact.workflow_run.id
    assert(github.trustedRun(run, "weekly"), "Unexpected preview origin")
    github.output({ artifact = id, run = tostring(run) })
    return env.GITHUB_ACTOR
end

local id = env.REVIEW_ID or ""
local reviewer = if id == "" then deploymentReviewer() else weeklyReviewer(id)
print(`Approved by {reviewer}`)
fs.writeFile(env.GITHUB_ENV, "ATLAS_APPROVED=true\n")
