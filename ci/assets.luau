--!strict

--[[
assets.luau

Roblox assigns an operation ID before it creates an image. Save both IDs
as they arrive so a failed run can resume without submitting the PNG again.
--]]

local fs = require("@lune/fs")
local net = require("@lune/net")
local serde = require("@lune/serde")
local task = require("@lune/task")

local names = {
    tabler = "Tabler Icons",
    iconoven = "IconOven Icons",
    solar = "Solar Icons",
}

local function request(key: string, path: string, body: string?, boundary: string?)
    local headers = { ["x-api-key"] = key }
    if boundary then
        headers["content-type"] = `multipart/form-data; boundary={boundary}`
    end
    local response = net.request({
        url = `https://apis.roblox.com/assets/v1/{path}`,
        method = if body then "POST" else "GET",
        headers = headers,
        body = body,
    })
    assert(response.ok, `Roblox {path}: HTTP {response.statusCode} {response.statusMessage}`)
    return serde.decode("json", response.body)
end

local function submit(key: string, png: string, metadata: any, hash: string): string
    -- Roblox expects the JSON request and the PNG as separate multipart fields.
    local boundary = `Atlas{hash}`
    local body = table.concat({
        `--{boundary}`,
        'Content-Disposition: form-data; name="request"',
        "Content-Type: application/json",
        "",
        serde.encode("json", metadata),
        `--{boundary}`,
        'Content-Disposition: form-data; name="fileContent"; filename="sheet.png"',
        "Content-Type: image/png",
        "",
        png,
        `--{boundary}--`,
        "",
    }, "\r\n")
    return request(key, "assets", body, boundary).path
end

local function imageId(key: string, operation: string): string
    for _ = 1, 60 do
        task.wait(2)
        local result = request(key, operation)
        if result.done then
            assert(result.response, `Roblox failed to create the image: {operation}`)
            return assert(result.response.assetId, `No image ID for {operation}`)
        end
    end
    error(`Upload timed out: {operation}`)
end

local assets = {}

function assets.submit(key: string, user: string, set: string, number: number, sheet: any, png: string)
    local fullName = assert(names[set], `Missing iconset name for {set}`)
    local title = `{set}_{number}`
    local description = `From {fullName}, licensed under {sheet.spdx}`
    local receipt = `progress/{title}.json`
    local record
    if fs.isFile(receipt) then
        record = serde.decode("json", fs.readFile(receipt))
        assert(record.hash == sheet.hash and record.user == user and record.description == description,
            `Receipt for {title} belongs to a different upload`)
    else
        local metadata = {
            assetType = "Image",
            displayName = title,
            description = description,
            creationContext = { creator = { userId = user } },
        }
        fs.writeDir("progress")
        local operation = submit(key, png, metadata, sheet.hash)
        record = { hash = sheet.hash, user = user, description = description, operation = operation }
        fs.writeFile(receipt, serde.encode("json", record))
    end
    if not record.id then
        record.id = imageId(key, record.operation)
        fs.writeFile(receipt, serde.encode("json", record))
    end
    sheet.id = record.id
    print(`{title}: {sheet.id}`)
end

function assets.awaitApproval(key: string, id: string)
    task.wait(1)
    for _ = 1, 60 do
        local asset = request(key, `assets/{id}`)
        local state = asset.moderationResult.moderationState
        if state == "Approved" then
            return
        end
        assert(state ~= "Rejected", `Roblox rejected image {id}`)
        task.wait(10)
    end
    error(`Image {id} is still awaiting moderation`)
end

return assets
