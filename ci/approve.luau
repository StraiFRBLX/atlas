--!strict

--[[
approve.luau

The approval command in the draft PR names the exact artifact to upload.
A newer proposal invalidates the previous command.

USAGE:
> lune run ci/approve
Sets ATLAS_APPROVED for the upload step once the maintainer and review match.
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local github = require("./github")

local env = process.env
local id = assert(env.REVIEW_ID, "Missing review ID")
assert(env.GITHUB_EVENT_NAME == "workflow_dispatch" and env.GITHUB_REF == "refs/heads/main"
    and env.GITHUB_RUN_ATTEMPT == "1", "Start a fresh approval from main")
assert(id:match("^%d+$") and id ~= "0", "Enter the review ID from the current draft")

local role = github.get(`collaborators/{env.GITHUB_ACTOR}/permission`).role_name
assert(role == "admin" or role == "maintain", "Maintainer approval required")
local proposal = github.proposal(env.ICONSET)
assert(proposal and proposal.artifact == id, "Review the current proposal before uploading")

local artifact = github.get(`actions/artifacts/{id}`)
assert(not artifact.expired and artifact.name == `weekly-{env.ICONSET}`, "Missing or expired review")
local run = artifact.workflow_run.id
assert(github.trustedRun(run, "weekly"), "Unexpected review origin")
github.output({ artifact = id, run = tostring(run) })
print(`Approved by {env.GITHUB_ACTOR}`)
fs.writeFile(env.GITHUB_ENV, "ATLAS_APPROVED=true\n")
