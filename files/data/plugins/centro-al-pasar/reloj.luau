local gestures = require("./gestos.luau")
onHover = gestures.forTab("calendar")

local lastTime

function update()
    local time = noctalia.formatTime("%H:%M")
    if time == lastTime then
        return
    end
    lastTime = time
    barWidget.render(ui.row({
        minHeight = 28,
        align = "center",
        tooltip = noctalia.formatTime("%A, %d/%m/%Y"),
        onHover = "onHover",
    }, {
        ui.label({ text = time, fontWeight = "bold" }),
    }))
end

noctalia.setUpdateInterval(1000)
update()
