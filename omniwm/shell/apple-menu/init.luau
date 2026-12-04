-- Ondara: Ondara logo
-- Ondara's mark (a dot inside a ring, the same as ondara-gnome's top bar logo)
-- in place of the Apple logo in OmniWM's menu bar. omniwm/install.sh puts this
-- in ~/.config/omniwm/shell/widgets/apple-menu, where OmniWM uses it over its
-- own apple-menu widget, and omniwm/uninstall.sh takes it away again. Clicking
-- it still opens the Apple menu. The mark is drawn on a 16 by 16 grid.

local LOGO = "M8 0.5a7.5 7.5 0 1 1 0 15a7.5 7.5 0 0 1 0-15zm0 1.75a5.75 5.75 0 1 0 0 11.5a5.75 5.75 0 0 0 0-11.5z"
    .. "M8 6.25a1.75 1.75 0 1 1 0 3.5a1.75 1.75 0 1 1 0-3.5z"
-- Room between the screen's left edge and the logo, in points.
local GAP = 6

function render(ctx: Context)
    local style = ctx.data.bar.style
    -- Like OmniWM's own, only when its bar stands in for the macOS menu bar.
    if not style.hidesMenuBar then
        return ui.box{ w = 0, h = 0 }
    end
    local size = math.max(16, style.height - 4)
    local logo = math.min(16, math.max(12, size - 8))
    local capsule = style.transparent and style.backgrounds
    return ui.row{ ui.box{ w = GAP, h = size },
        ui.stack{ w = size, h = size, onClick = "menu apple", help = omniwm.l10n("Apple Menu"),
            radius = if capsule then size / 2 else 4, hover = if style.solidBlack then "#FFFFFF1F" else "foreground/0.12",
            ui.path{ w = logo, h = logo, viewBox = { 0, 0, 16, 16 }, d = LOGO, evenOdd = true,
                fill = if style.solidBlack then "#FFFFFF" else "foreground" } } }
end
