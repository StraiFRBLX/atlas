--!strict

--[[
sets.luau

The module filename and Roblox image title use the short set name.
The weekly check follows each package's latest npm release.
--]]

local sets: { [string]: { fullName: string, package: string, defaultStyle: string } } = {
    tabler = {
        fullName = "Tabler Icons",
        defaultStyle = "outline",
        package = "@tabler/icons",
    },
    iconoven = {
        fullName = "IconOven Icons",
        defaultStyle = "round",
        package = "@iconoven/svg",
    },
    solar = {
        fullName = "Solar Icons",
        defaultStyle = "linear",
        package = "@solar-icons/static",
    },
}

return sets
