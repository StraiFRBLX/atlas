--!strict

--[[
blacklist.luau

Each blacklist applies to one iconset. An entry excludes every style of that
icon but leaves icons with the same name in other sets alone.
--]]

local fs = require("@lune/fs")
local serde = require("@lune/serde")

-- Lune reports the script path without its extension. Each list sits beside its script.
return function(scriptPath: string): { [string]: boolean }
    local names = serde.decode("json", fs.readFile(`{scriptPath}_blacklist.json`))
    local excluded = {}
    for _, name in names do
        excluded[name] = true
    end
    return excluded
end
