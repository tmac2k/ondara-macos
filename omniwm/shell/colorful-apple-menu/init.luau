-- Ondara: Colorful Apple logo
local button = require("@self/ondara-image-button")
local ICON = omniwm.asset("@self/ondara-colorful-apple.png")

function render(ctx: Context)
    return button.render(ctx, ICON)
end
