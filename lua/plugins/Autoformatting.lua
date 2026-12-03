return {
	"nvimtools/none-ls.nvim",
	event = { "BufReadPre", "BufNewFile" },
	dependencies = {
		"nvimtools/none-ls-extras.nvim",
		"jay-babu/mason-null-ls.nvim",
		"mason-org/mason.nvim",
	},
	config = function()
		local null_ls = require("null-ls")
		local formatting = null_ls.builtins.formatting
		local diagnostics = null_ls.builtins.diagnostics

		require("mason-null-ls").setup({
			ensure_installed = {
				"checkmake",
				"prettier",
				"stylua",
				"shfmt",
				"clang-format",
				"ktlint",
				"google-java-format",
				"ruff",
				"goimports",
				"gofumpt",
			},
			automatic_installation = false,
		})

		local sources = {
			diagnostics.checkmake,
			formatting.prettier.with({
				filetypes = {
					"javascript",
					"javascriptreact",
					"typescript",
					"typescriptreact",
					"css",
					"scss",
					"html",
					"json",
					"jsonc",
					"yaml",
					"markdown",
				},
			}),
			formatting.stylua,
			formatting.shfmt.with({ filetypes = { "sh", "bash" } }),
			formatting.clang_format.with({ filetypes = { "c", "cpp", "cuda", "proto" } }), -- not java: google-java-format owns it
			formatting.ktlint,
			formatting.google_java_format,
			formatting.goimports, -- organise imports first …
			formatting.gofumpt, -- … then stricter gofmt
			require("none-ls.formatting.ruff_format"),
		}

		null_ls.setup({ sources = sources })

		-- Format on save. Exactly one formatter per filetype:
		--   * none-ls if it has a formatter for the filetype
		--   * otherwise only the LSP servers whitelisted here (e.g. XML via lemminx, TOML via taplo)
		-- Skip with <leader>sn (noautocmd w).
		local lsp_formatters = { lemminx = true, taplo = true }
		local sources_api = require("null-ls.sources")

		vim.api.nvim_create_autocmd("BufWritePre", {
			group = vim.api.nvim_create_augroup("FormatOnSave", { clear = true }),
			callback = function(args)
				local ft = vim.bo[args.buf].filetype
				local use_null_ls = #sources_api.get_available(ft, null_ls.methods.FORMATTING) > 0
				local function filter(client)
					if use_null_ls then
						return client.name == "null-ls"
					end
					return lsp_formatters[client.name] == true
				end
				local clients = vim.tbl_filter(
					filter,
					vim.lsp.get_clients({ bufnr = args.buf, method = "textDocument/formatting" })
				)
				if #clients == 0 then
					return -- nothing formats this filetype; stay silent
				end
				if not use_null_ls then
					-- LSP formatters (lemminx in particular) leave trailing whitespace outside elements
					local view = vim.fn.winsaveview()
					vim.cmd([[silent keepjumps keeppatterns %s/\s\+$//e]])
					vim.fn.winrestview(view)
				end
				vim.lsp.buf.format({ bufnr = args.buf, async = false, timeout_ms = 5000, filter = filter })
			end,
		})
	end,
}
