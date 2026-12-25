local gestures = require("./gestos.luau")
onHover, onClick = gestures.forTab("media", { "media", "toggle" })
local previousStatus = false

function update()
    local player = noctalia.mediaPlayer()
    local status = player and player.status
    if status == previousStatus then
        return
    end
    previousStatus = status
    barWidget.setVisible(player ~= nil)
    if player then
        local playing = status == "Playing"
        barWidget.render(ui.button({
            glyph = playing and "player-pause" or "player-play",
            glyphSize = 14,
            variant = "ghost",
            height = 28,
            tooltip = playing and "Pausar" or "Reproducir",
            onHover = "onHover",
            onClick = "onClick",
        }))
    end
end

noctalia.setUpdateInterval(500)
update()
