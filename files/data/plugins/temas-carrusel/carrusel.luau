local raw = noctalia.readFile("themes.json")
local catalog = raw and noctalia.json.decode(raw) or {}
local themes = {}
for _, theme in ipairs(catalog) do
    if noctalia.fileExists(theme.image) then
        table.insert(themes, theme)
    end
end

local selected = 1
local mode = "idle"
local elapsed = 0
local direction = 0
local queuedSteps = 0
local applyAfterNavigation = false
local errorMessage = nil
local lastRenderAt = 0
local CARD_WIDTH = 270
local CARD_HEIGHT = 430
local CARD_STEP = 290
local NAVIGATION_DURATION = 240
local NAVIGATION_FRAME_INTERVAL = 1000 / 60
local nextNavigationFrameAt = NAVIGATION_FRAME_INTERVAL

local function ease(t)
    t = math.clamp(t, 0, 1)
    return 1 - (1 - t) ^ 3
end

local function close()
    if mode == "applying" or mode == "apply_intro" then return end
    noctalia.state.set("visible", false)
    noctalia.layer.hide("carrusel")
    noctalia.runAsync({ "hyprctl", "dispatch", 'hl.dsp.submap("reset")' })
end

local function render()
    if #themes == 0 then
        layer.render(ui.column({ fill = "#00000000", align = "center", justify = "center", flexGrow = 1 }, {
            ui.button({ text = "No hay fondos disponibles · Cerrar", onClick = close }),
        }))
        return
    end

    local navigating = mode == "navigate"
    local navigationProgress = 0
    if navigating then
        local t = math.clamp(elapsed / NAVIGATION_DURATION, 0, 1)
        navigationProgress = (1 - math.cos(math.pi * t)) / 2
    end
    local applying = mode == "apply_intro" or mode == "applying"
    local apply = mode == "apply_intro" and ease(elapsed / 230) or (applying and 1 or 0)
    local finishing = mode == "apply_outro"
    local finish = finishing and ease(elapsed / 180) or 0
    local cards = {}

    for offset = -3, 3 do
        local position = (selected + offset - 1) % #themes + 1
        local theme = themes[position]
        local distance = math.abs(offset - direction * navigationProgress)
        -- The row swaps its outer card when it recenters. Keep that swap invisible.
        local edgeFade = math.clamp(3 - distance, 0, 1)
        local cardScale = 1 - 0.24 * math.clamp(distance / 2.5, 0, 1)
        local isSelected = offset == 0 and not navigating
        table.insert(cards, ui.image({
            key = theme.image,
            path = theme.preview or theme.image,
            width = CARD_WIDTH,
            height = CARD_HEIGHT,
            fit = "cover",
            radius = 9,
            scale = cardScale,
            opacity = edgeFade * (isSelected and 1 or (1 - 0.82 * apply)),
            border = isSelected and noctalia.getColor("primary") or nil,
            borderWidth = isSelected and 2 or 0,
            tooltip = isSelected and ("Aplicar " .. theme.name) or ("Seleccionar " .. theme.name),
            onClick = function()
                if isSelected then applySelected() else selectTo(position) end
            end,
        }))
    end

    layer.render(ui.column({
        key = "canvas", fill = "#00000000", align = "center", justify = "center",
        flexGrow = 1, opacity = 1 - finish,
    }, {
        ui.row({ gap = 10, align = "center", justify = "center" }, {
            ui.box({ width = 36, height = 36, fill = "#00000000" }),
            ui.row({ key = "tarjetas", gap = 20, align = "center", justify = "center",
                translateX = navigating and (-direction * CARD_STEP * navigationProgress) or 0 }, cards),
            ui.button({
                glyph = "x", tooltip = "Cerrar", variant = "ghost", width = 36, height = 36,
                enabled = mode ~= "applying" and mode ~= "apply_intro", onClick = close,
            }),
        }),
    }))
end

function selectTo(position)
    if (mode ~= "idle" and mode ~= "navigate") or #themes == 0 then return end
    local base = mode == "navigate" and ((selected + direction - 1) % #themes + 1) or selected
    local step = position - base
    if step > #themes / 2 then step = step - #themes end
    if step < -#themes / 2 then step = step + #themes end
    if step == 0 then return end
    if mode ~= "idle" then
        queuedSteps = math.clamp(step, -5, 5)
        return
    end
    direction = step > 0 and 1 or -1
    queuedSteps = math.clamp(step - direction, -5, 5)
    elapsed = 0
    nextNavigationFrameAt = NAVIGATION_FRAME_INTERVAL
    mode = "navigate"
    errorMessage = nil
    layer.setNeedsFrameTick(true)
    render()
end

function select(step)
    if #themes == 0 then return end
    if mode == "navigate" then
        queuedSteps = math.clamp(queuedSteps + step, -5, 5)
    else
        selectTo((selected + step - 1) % #themes + 1)
    end
end

local function startApply()
    mode = "applying"
    layer.setNeedsFrameTick(false)
    render()
    local launched = noctalia.runAsync({
        noctalia.expandPath("~/.local/bin/noctalia-themes"), "--apply", tostring(selected),
    }, function(result)
        if result.exitCode == 0 then
            mode = "apply_outro"
            elapsed = 0
            lastRenderAt = 0
            layer.setNeedsFrameTick(true)
        else
            mode = "idle"
            errorMessage = (result.stderr or ""):match("([^\n]+)") or "No se pudo aplicar el tema"
            noctalia.notifyError("No se pudo aplicar el tema", errorMessage)
        end
        render()
    end, 45000)
    if not launched then
        mode = "idle"
        errorMessage = "No se pudo iniciar el cambio de tema"
        noctalia.notifyError("No se pudo aplicar el tema", errorMessage)
        render()
    end
end

function applySelected()
    if #themes == 0 then return end
    if mode == "navigate" then
        applyAfterNavigation = true
        return
    end
    if mode ~= "idle" then return end
    mode = "apply_intro"
    elapsed = 0
    lastRenderAt = 0
    errorMessage = nil
    layer.setNeedsFrameTick(true)
    render()
end

function onFrameTick(deltaMs)
    elapsed = elapsed + (tonumber(deltaMs) or 16)
    if mode == "navigate" then
        if elapsed >= NAVIGATION_DURATION then
            selected = (selected + direction - 1) % #themes + 1
            elapsed = 0
            nextNavigationFrameAt = NAVIGATION_FRAME_INTERVAL
            if queuedSteps ~= 0 then
                direction = queuedSteps > 0 and 1 or -1
                queuedSteps = queuedSteps - direction
            else
                mode = "idle"
                layer.setNeedsFrameTick(false)
                if applyAfterNavigation then
                    applyAfterNavigation = false
                    applySelected()
                    return
                end
            end
            render()
        elseif elapsed >= nextNavigationFrameAt then
            nextNavigationFrameAt = (math.floor(elapsed / NAVIGATION_FRAME_INTERVAL) + 1) * NAVIGATION_FRAME_INTERVAL
            render()
        end
    elseif mode == "apply_intro" then
        if elapsed >= 230 then
            startApply()
        elseif elapsed - lastRenderAt >= 16 then
            lastRenderAt = elapsed
            render()
        end
    elseif mode == "apply_outro" then
        if elapsed >= 180 then
            close()
        elseif elapsed - lastRenderAt >= 16 then
            lastRenderAt = elapsed
            render()
        end
    end
end

function onIpc(event)
    if event == "previous" then select(-1)
    elseif event == "next" then select(1)
    elseif event == "apply" then applySelected()
    elseif event == "close" then close()
    end
end

local active = noctalia.wallpaperPath(layer.outputName() or "DP-1")
for index, theme in ipairs(themes) do
    if theme.image == active then selected = index; break end
end
noctalia.state.set("visible", true)
render()

function onExit()
    if noctalia.state.get("visible") == true then
        noctalia.state.set("visible", false)
        noctalia.runAsync({ "hyprctl", "dispatch", 'hl.dsp.submap("reset")' })
    end
end
