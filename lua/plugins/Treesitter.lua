-- nvim-treesitter `main` branch (the maintained rewrite; requires Nvim 0.12+ and the tree-sitter CLI).
-- Highlighting/indent are started per buffer; missing parsers are installed on first use.
local ensure_installed = {
	-- languages
	"python", "c", "cpp", "javascript", "typescript", "tsx", "java", "kotlin", "go", "gomod", "gosum",
	"html", "css", "json", "xml", "yaml", "bash", "lua", "luadoc",
	-- config formats
	"toml", "ini", "ssh_config", "git_config", "gitignore", "nginx",
	-- editor / misc
	"markdown", "markdown_inline", "vim", "vimdoc", "query", "diff", "regex", "comment",
	"make", "cmake", "dockerfile",
}

return {
	"nvim-treesitter/nvim-treesitter",
	branch = "main",
	lazy = false, -- the main branch does not support lazy-loading
	dependencies = { "mason-org/mason.nvim" }, -- set up mason first: it provides the tree-sitter CLI
	build = ":TSUpdate",
	config = function()
		local ts = require("nvim-treesitter")
		ts.setup({})

		-- Filetypes without a parser of their own, highlighted with a related grammar
		vim.treesitter.language.register("bash", { "sh", "zsh", "dotenv" })
		vim.treesitter.language.register("ini", { "dosini", "systemd", "confini" })
		vim.treesitter.language.register("ssh_config", { "sshconfig" })
		vim.treesitter.language.register("git_config", { "gitconfig" })

		-- nvim-treesitter echoes several lines per parser, which floods the screen with a
		-- "-- More --" prompt on a fresh install. Mute its info lines (warnings/errors still show)
		-- and report a single start/finish message instead.
		local Logger = require("nvim-treesitter.log").Logger
		Logger.info = function() end

		local function quiet_install(langs, on_done)
			vim.notify(("[treesitter] installing %d parser(s): %s"):format(#langs, table.concat(langs, ", ")))
			ts.install(langs):await(function(err, ok)
				vim.schedule(function()
					if err or not ok then
						vim.notify("[treesitter] some parsers failed to install, see :checkhealth nvim-treesitter", vim.log.levels.WARN)
					else
						vim.notify(("[treesitter] installed %d parser(s)"):format(#langs))
					end
					if on_done then
						on_done()
					end
				end)
			end)
		end

		local function install_missing()
			local installed = ts.get_installed()
			local missing = vim.tbl_filter(function(lang)
				return not vim.list_contains(installed, lang)
			end, ensure_installed)
			if #missing > 0 then
				quiet_install(missing)
			end
		end

		-- Parsers are compiled by the tree-sitter CLI; make sure mason has it first.
		if vim.fn.executable("tree-sitter") == 1 then
			install_missing()
		else
			require("core.mason_ensure").ensure({ "tree-sitter-cli" }, function()
				if vim.fn.executable("tree-sitter") == 1 then
					install_missing()
				else
					vim.notify("[treesitter] tree-sitter CLI unavailable; run :MasonInstall tree-sitter-cli", vim.log.levels.ERROR)
				end
			end)
		end

		local available = nil -- lazily computed set of parsers nvim-treesitter knows about
		local function start(buf, lang)
			if not pcall(vim.treesitter.start, buf, lang) then
				return false
			end
			vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
			return true
		end

		vim.api.nvim_create_autocmd("FileType", {
			group = vim.api.nvim_create_augroup("TreesitterStart", { clear = true }),
			callback = function(args)
				local lang = vim.treesitter.language.get_lang(args.match)
				if not lang or start(args.buf, lang) then
					return
				end
				-- auto-install: parser not present yet but supported → install, then start
				available = available or ts.get_available()
				if vim.list_contains(available, lang) and vim.fn.executable("tree-sitter") == 1 then
					quiet_install({ lang }, function()
						if vim.api.nvim_buf_is_valid(args.buf) then
							start(args.buf, lang)
						end
					end)
				end
			end,
		})
	end,
}
