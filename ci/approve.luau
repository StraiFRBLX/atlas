--!strict

--[[
approve.luau

We reuse the same pull request for later releases. The review ID in the
approval command ties it to the exact sheets the maintainer saw.

USAGE:
> lune run ci/approve
Start the workflow with the command in the draft pull request.
--]]

local fs = require("@lune/fs")
local process = require("@lune/process")

local github = require("./lib/github")

local env = process.env
local id = assert(env.REVIEW_ID, "Missing review ID")
assert(env.GITHUB_EVENT_NAME == "workflow_dispatch" and env.GITHUB_REF == "refs/heads/main"
    and env.GITHUB_RUN_ATTEMPT == "1", "Start a fresh approval from main")
assert(id:match("^%d+$") and id ~= "0", "Enter the review ID from the current draft")

local role = github.get(`collaborators/{env.GITHUB_ACTOR}/permission`).role_name
assert(role == "admin" or role == "maintain", "Maintainer approval required")
local set = assert(env.ICONSET)
local proposal = github.proposal(set)
assert(proposal and proposal.artifact == id, "Review the current proposal before uploading")

local artifact = github.get(`actions/artifacts/{id}`)
assert(not artifact.expired and artifact.name == `weekly-{set}`, "Missing or expired review")
local run = artifact.workflow_run.id
assert(github.trustedRun(run, "weekly"), "Unexpected review origin")

-- A failed run can still have receipts for sheets that Roblox accepted.
local outputs: { [string]: string } = { artifact = id, run = tostring(run) }
local bundles = github.get(`actions/artifacts?name=receipts-{set}&per_page=100`)
for _, bundle in bundles.artifacts do
    if bundle.expired or bundle.workflow_run.head_branch ~= "main" then
        continue
    end

    local receiptRun = bundle.workflow_run.id
    if github.trustedRun(receiptRun, "icons") then
        outputs.receiptArtifact = tostring(bundle.id)
        outputs.receiptRun = tostring(receiptRun)
        break
    end
end

github.output(outputs)
print(`Approved by {env.GITHUB_ACTOR}`)
fs.writeFile(env.GITHUB_ENV, "ATLAS_APPROVED=true\n")
