--[[ The two values of the page GAMEPLAY, kept in settings.ini in the mod
folder. The file appears with the first change. ]]

return function(o)
    local log, path = o.log, o.path
    local settings = {
        -- digits: decimals of the slider, 1 = steps of 0.1
        list = {
            { key = "ping_seconds", least = 1, most = 5, value = 3, digits = 1,
                en = "Ping duration (seconds)", de = "Anzeigedauer (Sekunden)" },
            { key = "kill_minutes", least = 1, most = 10, value = 5, digits = 0,
                en = "Time limit after the kill (minutes)", de = "Zeitlimit nach dem Kill (Minuten)" },
        },
    }
    local byKey = {}
    for _, option in ipairs(settings.list) do byKey[option.key] = option end

    -- a value the slider can show
    function settings.round(option, value)
        local factor = 10 ^ option.digits
        value = math.floor(value * factor + 0.5) / factor
        return math.max(option.least, math.min(option.most, value))
    end

    function settings.get(key) return byKey[key].value end

    local file = io.open(path, "rb")
    if file then
        for line in file:lines() do
            local key, text = line:match("^%s*([%w_]+)%s*=%s*([%d%.]+)%s*$")
            local value = tonumber(text)
            if byKey[key] and value then byKey[key].value = settings.round(byKey[key], value) end
        end
        file:close()
    end

    function settings.save()
        local lines = {}
        for i, option in ipairs(settings.list) do
            lines[i] = string.format("%s=%." .. option.digits .. "f\n", option.key, option.value)
        end
        local out, problem = io.open(path, "wb")
        if out then
            local ok, failed = out:write(table.concat(lines))
            local closed, late = out:close()
            if ok and closed then return end
            problem = failed or late
        end
        log("Settings not saved: " .. tostring(problem))
    end

    return settings
end
