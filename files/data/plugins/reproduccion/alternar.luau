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
        barWidget.setGlyph(playing and "player-pause" or "player-play")
        barWidget.setTooltip(playing and "Pausar" or "Reproducir")
    end
end

noctalia.setUpdateInterval(500)
update()
