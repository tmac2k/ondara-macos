-- Ondara: White Blinds
local button = require("@self/ondara-image-button")
local ICON = omniwm.asset("@self/ondara-white-blinds.png")

function render(ctx: Context)
    return button.render(ctx, ICON)
end
