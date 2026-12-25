function onIpc(event)
    if event ~= "toggle" and event ~= "close" then return end
    if event == "close" or noctalia.state.get("visible") == true then
        noctalia.state.set("visible", false)
        noctalia.layer.hide("carrusel")
        noctalia.runAsync({ "hyprctl", "dispatch", 'hl.dsp.submap("reset")' })
    else
        noctalia.state.set("visible", true)
        noctalia.layer.show("carrusel")
        noctalia.runAsync({ "hyprctl", "dispatch", 'hl.dsp.submap("noctalia-themes")' })
    end
end
