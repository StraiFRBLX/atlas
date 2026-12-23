--!strict

--[[
receipts.luau

Finds the latest receipt bundle for this set. The uploader checks each
receipt against the reviewed sheet and account before resuming it.
--]]

local process = require("@lune/process")
local github = require("./github")

local set = assert(process.env.ICONSET)
local bundles = github.get(`actions/artifacts?name=receipts-{set}&per_page=100`)
for _, artifact in bundles.artifacts do
    if not artifact.expired and artifact.workflow_run.head_branch == "main" then
        local run = artifact.workflow_run.id
        if github.trustedRun(run, "icons") then
            github.output({ artifact = tostring(artifact.id), run = tostring(run) })
            break
        end
    end
end
