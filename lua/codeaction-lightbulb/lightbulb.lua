local M = {}
local uv = vim.uv
local config = require("codeaction-lightbulb").config
local init = require("codeaction-lightbulb")

if not config then
	vim.notify("Please call setup first.", vim.log.levels.WARN, { title = init.PluginName })
	return M
end

local state = {
	namespace = vim.api.nvim_create_namespace("codeaction_lightbulb"),
	highlight_name = init.PluginName .. "Highlight",
	display = config.display_by_default,
	timer = nil,
	interval = config.update_minimal_interval,
	inrender_id = 0,
	inrender_buf = nil,
}

if not config.enable or (state.interval and state.interval == 0) then
	state.interval = nil
end

if state.interval then
	state.timer = uv.new_timer()
	if state.timer == nil then
		vim.notify(
			"Failed to create timer.\
            CodeActionLightBulb disabled.\
            Try to install libuv or set `update_minimal_interval` to 0",
			vim.log.levels.WARN,
			{ title = init.PluginName }
		)
	end
end

vim.api.nvim_set_hl(state.namespace, state.highlight_name, {
	fg = config.color,
})

local function severity_vim_to_lsp(severity)
	if type(severity) == "string" then
		severity = vim.diagnostic.severity[severity]
	end
	return severity
end

--- @param diagnostic vim.Diagnostic
--- @return lsp.DiagnosticTag[]?
local function tags_vim_to_lsp(diagnostic)
	if not diagnostic._tags then
		return
	end

	local tags = {} --- @type lsp.DiagnosticTag[]
	if diagnostic._tags.unnecessary then
		tags[#tags + 1] = vim.lsp.protocol.DiagnosticTag.Unnecessary
	end
	if diagnostic._tags.deprecated then
		tags[#tags + 1] = vim.lsp.protocol.DiagnosticTag.Deprecated
	end
	return tags
end

local function diagnostic_vim_to_lsp(diagnostics)
	---@param diagnostic vim.Diagnostic
	---@return lsp.Diagnostic
	return vim.tbl_map(function(diagnostic)
		local user_data = diagnostic.user_data or {}
		if user_data.lsp and not vim.tbl_isempty(user_data.lsp) and user_data.lsp.range then
			return user_data.lsp
		end
		return {
			range = {
				start = {
					line = diagnostic.lnum + 1,
					character = diagnostic.col,
				},
				["end"] = {
					line = diagnostic.end_lnum + 1,
					character = diagnostic.end_col,
				},
			},
			severity = severity_vim_to_lsp(diagnostic.severity),
			message = diagnostic.message,
			source = diagnostic.source,
			code = diagnostic.code,
			tags = tags_vim_to_lsp(diagnostic),
		}
	end, diagnostics)
end

local function update_lightbulb(bufnr, row)
	if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
		return
	end

	pcall(vim.api.nvim_buf_del_extmark, bufnr, state.namespace, state.inrender_id)

	if not row then
		return
	end

	local id = vim.api.nvim_buf_set_extmark(bufnr, state.namespace, row, -1, {
		virt_text = { { config.text, state.highlight_name } },
		virt_text_pos = "overlay",
		hl_mode = "combine",
	})

	state.inrender_id = id
	state.inrender_buf = bufnr
end

local function render_lightbulb()
	local row = vim.api.nvim_win_get_cursor(0)[1] - 1
	local bufnr = vim.api.nvim_get_current_buf()
	local lsp = vim.lsp
	local params = lsp.util.make_range_params(0, "utf-8")
	---@diagnostic disable-next-line: inject-field
	params.context = {
		diagnostics = diagnostic_vim_to_lsp(vim.diagnostic.get(bufnr, { lnum = row })),
	}

	---@diagnostic disable-next-line: unused-local
	lsp.buf_request_all(bufnr, vim.lsp.protocol.Methods.textDocument_codeAction, params, function(results, ctx, cfg)
		if vim.api.nvim_get_current_buf() ~= bufnr then
			return
		end

		local result = results and results[ctx.client_id] and results[ctx.client_id].result

		if result and #result > 0 then
			update_lightbulb(bufnr, row)
		end
	end)
end

function M.create_autocmd()
	if not config or not config.enable then
		return
	end
	vim.api.nvim_create_autocmd("LspAttach", {
		group = vim.api.nvim_create_augroup("CodeActionLightBulbLspAttach", { clear = true }),
		callback = function(event)
			local client = vim.lsp.get_client_by_id(event.data.client_id)
			if client and client:supports_method(vim.lsp.protocol.Methods.textDocument_codeAction) then
				local group_name = "CodeActionLightBulb_" .. event.buf
				local ok = pcall(vim.api.nvim_get_autocmds, { group = group_name })

				if ok then
					return
				end

				local group = vim.api.nvim_create_augroup(group_name, { clear = true })

				vim.api.nvim_create_autocmd("CursorMoved", {
					group = group,
					buffer = event.buf,
					callback = function(args)
						if state.display == false then
							return
						end
						local buf = args.buf
						if state.interval then
							if state.timer == nil then
								return
							end
							state.timer:stop()
							update_lightbulb(state.inrender_buf, nil)
							state.timer:start(
								state.interval,
								0,
								vim.schedule_wrap(function()
									state.timer:stop()
									if vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_get_current_buf() == buf then
										render_lightbulb()
									end
								end)
							)
						else
							update_lightbulb(state.inrender_buf, nil)
							if vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_get_current_buf() == buf then
								render_lightbulb()
							end
						end
					end,
				})

				vim.api.nvim_create_autocmd("BufLeave", {
					group = group,
					buffer = event.buf,
					callback = function(args)
						if state.display == false then
							return
						end
						update_lightbulb(args.buf, nil)
					end,
				})

				vim.api.nvim_create_autocmd("LspDetach", {
					buffer = event.buf,
					group = group,
					---@diagnostic disable-next-line: unused-local
					callback = function(detach_event)
						pcall(vim.api.nvim_del_augroup_by_name, group_name)
					end,
				})
			end
		end,
	})
end

function M.toggle_display()
	if not config or not config.enable then
		vim.notify(init.PluginName .. " is disabled.", vim.log.levels.WARN, { title = init.PluginName })
		return
	end
	if state.display == false then
		state.display = true
		vim.notify("Code Action Lightbulb On", vim.log.levels.INFO, { title = init.PluginName })
	else
		state.display = false
		update_lightbulb(state.inrender_buf, nil)
		vim.notify("Code Action Lightbulb Off", vim.log.levels.INFO, { title = init.PluginName })
	end
end

return M
