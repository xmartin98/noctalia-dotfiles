local gestures = {}

function gestures.forTab(tab, clickCommand)
    local generation = 0
    local command = clickCommand or { "panel-toggle", "control-center", tab }

    local function onHover(state)
        generation = generation + 1
        if state ~= "true" then
            return
        end

        local pending = generation
        noctalia.runAsync({ "/usr/bin/sleep", "0.10" }, function(result)
            if result.exitCode == 0 and pending == generation then
                noctalia.runStream(
                    'exec python3 "${NOCTALIA_DATA_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}}/noctalia/plugins/centro-al-pasar/seguir-panel.py" ' .. tab,
                    function() end
                )
            end
        end)
    end

    local function onClick()
        generation = generation + 1
        noctalia.runAsync({ "noctalia", "msg", table.unpack(command) })
    end

    return onHover, onClick
end

return gestures
