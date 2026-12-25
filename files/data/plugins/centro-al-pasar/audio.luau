local gestures = require("./gestos.luau")
onHover, onClick = gestures.forTab("audio")

local lastStatus
local updating = false
local refreshPending = false

local function render(glyph, color, tooltip)
    barWidget.render(ui.row({
        minWidth = 32,
        minHeight = 28,
        align = "center",
        justify = "center",
        tooltip = tooltip,
        onHover = "onHover",
        onClick = "onClick",
    }, {
        ui.glyph({ name = glyph, size = 17, color = color }),
    }))
end

local function refresh()
    if updating then
        refreshPending = true
        return
    end
    updating = true
    local launched = noctalia.runAsync({ "wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@" }, function(result)
        updating = false
        if result.exitCode == 0 and result.stdout ~= lastStatus then
            local level = tonumber(result.stdout:match("Volume:%s*([%d%.]+)"))
            if level then
                lastStatus = result.stdout
                local muted = level == 0 or result.stdout:find("[MUTED]", 1, true) ~= nil
                local glyph = muted and "volume-off" or (level < 0.5 and "volume-2" or "volume")
                local tooltip = muted and "Silenciado" or string.format("Volumen: %d%%", math.floor(level * 100 + 0.5))
                render(glyph, muted and "error" or "tertiary", tooltip)
            end
        end
        if refreshPending then
            refreshPending = false
            refresh()
        end
    end)
    if not launched then
        updating = false
    end
end

render("volume", "tertiary", "Audio")
refresh()
noctalia.runStream("LC_ALL=C pactl subscribe", function(line)
    if line:find(" on sink ", 1, true) or line:find(" on server ", 1, true) then
        refresh()
    end
end)
