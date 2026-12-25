local gestures = require("./gestos.luau")
onHover, onClick = gestures.forTab("home")

barWidget.render(ui.row({
    minWidth = 32,
    minHeight = 28,
    align = "center",
    justify = "center",
    onHover = "onHover",
    onClick = "onClick",
}, {
    ui.glyph({ name = "chevron-down", size = 17, color = "on_surface" }),
}))
