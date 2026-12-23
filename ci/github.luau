--!strict

--[[
github.luau

Workflow artifacts can also come from forks and feature branches. Check the
producing workflow and branch before using an artifact in an upload job.
--]]

local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")

local env = process.env
local github = {}

function github.get(path: string, optional: boolean?)
    local response = net.request({
        url = `https://api.github.com/repos/{env.GITHUB_REPOSITORY}/{path}`,
        headers = {
            Authorization = `Bearer {assert(env.GH_TOKEN, "Missing GitHub token")}`,
            ["User-Agent"] = "Atlas",
        },
    })
    if optional and response.statusCode == 404 then
        return nil
    end
    assert(response.ok, `GitHub {path}: HTTP {response.statusCode}`)
    return serde.decode("json", response.body)
end

function github.trustedRun(id: number, workflow: string)
    local run = github.get(`actions/runs/{id}`)
    return run.path == `.github/workflows/{workflow}.yml`
        and run.head_branch == "main"
        and run.head_repository.full_name == env.GITHUB_REPOSITORY
        and (run.event == "workflow_dispatch" or run.event == "schedule")
end

-- The action maintains one branch per set. Only an open PR on that branch counts.
function github.proposal(set: string)
    local owner = env.GITHUB_REPOSITORY:match("^[^/]+")
    local pulls = github.get(`pulls?state=open&base=main&head={owner}:atlas/icons/{set}`)
    local pull = pulls[1]
    if not pull or pull.head.repo.full_name ~= env.GITHUB_REPOSITORY then
        return nil
    end
    local version, artifact, fingerprint = (pull.body or ""):match("<!%-%- atlas ([%w%.%+%-]+) (%d+) (%w+) %-%->")
    if version then
        return { version = version, artifact = artifact, fingerprint = fingerprint }
    end
    return nil
end

function github.output(values: { [string]: string })
    local lines = {}
    for key, value in values do
        assert(not value:find("[\r\n]"), `Invalid output: {key}`)
        table.insert(lines, `{key}={value}\n`)
    end
    fs.writeFile(env.GITHUB_OUTPUT, table.concat(lines))
end

return github
