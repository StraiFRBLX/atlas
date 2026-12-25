--!strict

--[[
sets.luau

The module filename and Roblox image title use the short set name.
The daily check follows each package's latest npm release.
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
    lucide = {
        fullName = "Lucide Icons",
        defaultStyle = "outline",
        package = "lucide-static",
    },
    phosphor = {
        fullName = "Phosphor Icons",
        defaultStyle = "regular",
        package = "@phosphor-icons/core",
    },
    fluent = {
        fullName = "Fluent UI System Icons",
        defaultStyle = "regular",
        package = "@fluentui/svg-icons",
    },
    mingcute = {
        fullName = "MingCute Icons",
        defaultStyle = "regular",
        package = "@mingcute/svg",
    },
    hugeicons = {
        fullName = "Hugeicons Core Free Icons",
        defaultStyle = "stroke-rounded",
        package = "@hugeicons/core-free-icons",
    },
    solar = {
        fullName = "Solar Icons",
        defaultStyle = "linear",
        package = "@solar-icons/static",
    },
}

return sets
