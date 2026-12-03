-- Install mason packages that aren't covered by mason-lspconfig / mason-null-ls
-- (e.g. tree-sitter-cli, golangci-lint). Safe to call repeatedly.
local M = {}

---@param names string[]
---@param on_done? fun() called once every package is installed
function M.ensure(names, on_done)
	local ok, registry = pcall(require, "mason-registry")
	if not ok then
		return
	end
	registry.refresh(function()
		local pending = 0
		local function finish()
			pending = pending - 1
			if pending == 0 and on_done then
				vim.schedule(on_done)
			end
		end
		for _, name in ipairs(names) do
			local found, pkg = pcall(registry.get_package, name)
			if found and not pkg:is_installed() and not pkg:is_installing() then
				pending = pending + 1
				pkg:install({}, function()
					finish()
				end)
			end
		end
		if pending == 0 and on_done then
			vim.schedule(on_done)
		end
	end)
end

return M
