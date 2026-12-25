--[[
npm.luau

Each iconset reader gets a temporary copy of the requested npm release.
The catalog records the resolved version, tarball URL and integrity hash even
when the caller requests latest.
--]]

local datetime = require("@lune/datetime")
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")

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

return function(packageName: string, requested: string, readIcons: (string) -> any, fallbackLicense: string?)
    -- npm only includes publication dates in the full package metadata.
    local response = net.request(`https://registry.npmjs.org/{packageName}`)
    assert(response.ok, `npm registry: HTTP {response.statusCode} {response.statusMessage}`)

    local registry = serde.decode("json", response.body)

    local version = if requested == "latest" then registry["dist-tags"].latest else requested
    local release = registry.versions[version]
    assert(release, `Unknown {packageName} release: {version}`)

    local temp = process.env.TMPDIR or process.env.TEMP or "/tmp"
    local timestamp = datetime.now().unixTimestampMillis
    local dir = `{temp}/atlas-icons-{timestamp}-{math.random(1, 1000000000)}`
    fs.writeDir(dir)

    -- Keep cleanup outside the protected call so a failed install or SVG read leaves no files behind.
    local ok, catalog = pcall(function()
        -- Bun uses this manifest instead of the project's package.json.
        fs.writeFile(`{dir}/package.json`, '{"private":true}')

        local install = process.exec("bun", {
            "add",
            "--ignore-scripts",
            "--no-save",
            "--registry=https://registry.npmjs.org",
            `{packageName}@{version}`,
        }, { cwd = dir })
        assert(install.ok, install.stderr)

        local folder = `{dir}/node_modules/{packageName}`
        local license = `{folder}/LICENSE`
        if not fs.isFile(license) and fs.isFile(`{folder}/LICENSE.md`) then
            license = `{folder}/LICENSE.md`
        end
        local notice = `{folder}/LICENSE-THIRD-PARTY`

        return {
            version = version,
            publishedAt = datetime.fromIsoDate(registry.time[version]).unixTimestamp,

            source = {
                url = release.dist.tarball,
                integrity = release.dist.integrity,
            },

            license = {
                spdx = release.license,
                text = if fallbackLicense and not fs.isFile(license) then fallbackLicense else fs.readFile(license),
                notice = if fs.isFile(notice) then fs.readFile(notice) else nil,
            },

            icons = readIcons(folder),
        }
    end)

    removeTree(dir)
    if not ok then
        error(catalog, 0)
    end

    return catalog
end
