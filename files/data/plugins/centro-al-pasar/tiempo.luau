local gestures = require("./gestos.luau")
onHover = gestures.forTab("weather")
local lastLabel

function update()
    local raw = noctalia.readFile("~/.cache/noctalia/weather.json")
    local ok, data = pcall(noctalia.json.decode, raw or "")
    local current = ok and data and data.snapshot and data.snapshot.current
    local temperature = current and current.temperature_c
    local label = temperature and string.format("%.0f°C", temperature) or "Tiempo"
    if label == lastLabel then return end
    lastLabel = label
    barWidget.render(ui.row({
        minHeight = 28,
        align = "center",
        tooltip = label,
        onHover = "onHover",
    }, {
        ui.glyph({ name = "cloud", size = 17, color = "tertiary" }),
        ui.label({ text = label, color = "tertiary" }),
    }))
end

noctalia.setUpdateInterval(30000)
update()
