-- Ondara: Black Blinds
local button = require("@self/ondara-image-button")
local ICON = omniwm.asset("@self/ondara-black-blinds.png")

function render(ctx: Context)
    return button.render(ctx, ICON)
end
