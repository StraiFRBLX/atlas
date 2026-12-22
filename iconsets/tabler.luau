--!strict

--[[//
tabler.luau

Handles preparation and handover to the rest of the CI process.
Iconset: https://github.com/tabler/tabler-icons

Certain icons are excluded in order to align with the
Roblox Terms of Service & Community Standards.

Usage:
    lune run iconsets/tabler.luau <"version"|latest> > tabler.json
    -> Outputs the result to a `tabler.json` file in the root directory of the project.
--//]]

local datetime = require("@lune/datetime")
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")

local function removeTree(dir: string)
    for _, entry in fs.readDir(dir) do
        local path = `{dir}/{entry}`

        if fs.isDir(path) then
            removeTree(path)
        else
            fs.removeFile(path)
        end
    end

    fs.removeDir(dir)
end

--// Only the full npm catalog includes publication dates.
local response = net.request("https://registry.npmjs.org/@tabler%2ficons")
assert(response.ok, `Tabler registry: HTTP {response.statusCode} {response.statusMessage}`)

local registry = serde.decode("json", response.body)
local version = process.args[1]

if version == "latest" then
    version = registry["dist-tags"].latest
end

local release = registry.versions[version]
assert(release, `Unknown Tabler release: {version}`)

local temp = process.env.TMPDIR or process.env.TEMP or "/tmp"
local timestamp = datetime.now().unixTimestampMillis
local dir = `{temp}/atlas-tabler-{timestamp}-{math.random(1, 1000000000)}`
fs.writeDir(dir)

local ok, packageData = pcall(function()
    -- Bun uses this manifest instead of the project's package.json.
    fs.writeFile(`{dir}/package.json`, '{"private":true}')

    local install = process.exec("bun", {
        "add",
        "--ignore-scripts",
        "--no-save",
        "--registry=https://registry.npmjs.org",
        `@tabler/icons@{version}`,
    }, { cwd = dir })
    assert(install.ok, install.stderr)

    local folder = `{dir}/node_modules/@tabler/icons`
    local records = serde.decode("json", fs.readFile(`{folder}/icons.json`))

    local blacklist = fs.readFile(debug.info(1, "s") .. "_blacklist.json")
    for _, name in serde.decode("json", blacklist) do
        records[name] = nil
    end

    local icons = {}
    for name, record in records do
        if record.category == "Brand" then
            continue
        end

        local styles = {}

        for style in record.styles do
            styles[style] = fs.readFile(`{folder}/icons/{style}/{name}.svg`)
        end

        icons[name] = {
            category = if record.category ~= "" then record.category else nil,
            tags = if record.tags and #record.tags > 0 then record.tags else nil,
            styles = styles,
        }
    end

    return {
        icons = icons,
        license = fs.readFile(`{folder}/LICENSE`),
    }
end)

removeTree(dir)

assert(ok, tostring(packageData))

local catalog = {
    set = "tabler",
    version = version,
    publishedAt = datetime.fromIsoDate(registry.time[version]).unixTimestamp,

    author = {
        name = "Paweł Kuna",
        username = "codecalm",
    },

    source = {
        url = release.dist.tarball,
        integrity = release.dist.integrity,
    },
    license = {
        spdx = release.license,
        name = packageData.license:match("^%s*([^\r\n]+)"),
        text = packageData.license,
    },

    icons = packageData.icons,
}

stdio.write(serde.encode("json", catalog) .. "\n")
