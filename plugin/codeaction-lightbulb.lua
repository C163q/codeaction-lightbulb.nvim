vim.api.nvim_create_user_command("CodeActionLightBulbToggle", function()
    local bulb = require("codeaction-lightbulb.lightbulb")
    if bulb then
        bulb.toggle_display()
    end
end, { nargs = 0 })
