--!strict

export type Icon<S> = { read set: S, read name: string, read defaultStyle: string }

-- Reading a name creates one reusable reference without loading the catalog.
return function<S>(set: S, defaultStyle: string): { [string]: Icon<S> }
    local cache: { [string]: Icon<S> } = {}
    return table.freeze(setmetatable({}, {
        __index = function(_, name: string)
            if not cache[name] then
                cache[name] = table.freeze({ set = set, name = name, defaultStyle = defaultStyle })
            end
            return cache[name]
        end,
    })) :: { [string]: Icon<S> }
end
