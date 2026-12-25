local gestures = require("./gestos.luau")
onHover = gestures.forTab("notifications")

barWidget.render(ui.row({
    minWidth = 32,
    minHeight = 28,
    align = "center",
    justify = "center",
    tooltip = "Notificaciones",
    onHover = "onHover",
}, {
    ui.glyph({ name = "bell", size = 17, color = "on_surface" }),
}))
