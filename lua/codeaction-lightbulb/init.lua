local M = {}

---@class CodeActionLightBulb.Config
---@field enable? boolean
---@field display_by_default? boolean
---@field text? string
---@field color? string
---@field update_minimal_interval? number

---@type CodeActionLightBulb.Config
local default_config = {
    enable = true,
    display_by_default = true,
    text = "💡",
    color = "#FFFFAD",
    update_minimal_interval = 150,
}

M.plugin_name = "codeaction-lightbulb"
M.PluginName = "CodeActionLightBulb"

--- @param opts CodeActionLightBulb.Config
function M.setup(opts)
    opts = opts or {}
    M.config = vim.tbl_deep_extend("force", default_config, opts)

    require("codeaction-lightbulb.lightbulb").create_autocmd()
end

return M
