# Neovim Config — CLAUDE.md

## Overview

Personal Neovim config for **Yannick Bohrer**, located at `~/.config/nvim`.
Requires **Neovim 0.12+** (nvim-treesitter `main` branch depends on it).
Used on **both macOS and Linux** (Ubuntu). Keep platform-specific paths conditional.
Plugin manager: **lazy.nvim** (stable branch, auto-bootstrapped in `init.lua`, luarocks disabled).
All plugins live under `lua/plugins/`, each file returns a lazy.nvim plugin spec.
Core settings (non-plugin) live under `lua/core/`.

---

## Directory Structure

```
init.lua                        -- entry point: loads core/env first, then rest of core/, then lazy
lua/
  core/
    env.lua                     -- MUST be first: injects mason/bin (always, even before it exists) + JAVA_HOME into PATH
                                --   respects shell JAVA_HOME; else macOS homebrew openjdk 25→21→latest,
                                --   Linux /usr/lib/jvm/java-{25,21}-openjdk*
    filetypes.lua               -- extra filetype detection (.env, .env.* → dotenv)
    mason_ensure.lua            -- helper: install mason packages not covered by mason-lspconfig/mason-null-ls
    options.lua                 -- vim options (tabs=4, clipboard=unnamedplus, no relative numbers, etc.)
    keymaps.lua                 -- all non-plugin keymaps; leader = <Space>
    terminal.lua                -- floating terminal toggle on <C-t> (50%×50%, bottom-right)
  plugins/
    Alpha.lua                   -- dashboard (goolord/alpha-nvim, startify theme, custom ASCII header)
    Autocompletion.lua          -- nvim-cmp + LuaSnip + friendly-snippets + copilot-cmp source
    Autoformatting.lua          -- none-ls + mason-null-ls; global filtered format-on-save (see below)
    Bufferline.lua              -- akinsho/bufferline.nvim + vim-bbye; <Tab>/<S-Tab> cycle, <leader>x close
    Colortheme.lua              -- kanagawa.nvim (wave, transparent=true, ACTIVE) + vscode.nvim (loaded but inactive)
    Copilot.lua                 -- copilot.lua (suggestion/panel disabled, uses cmp) + CopilotChat (<leader>cc toggle)
    Gitsigns.lua                -- lewis6991/gitsigns, +/~/_ symbols
    Lsp.lua                     -- nvim-lspconfig + mason + mason-lspconfig + fidget + clangd_extensions
    Lualine.lua                 -- statusline; theme switchable via $NVIM_THEME env var (kanagawa|onedark)
    Neotree.lua                 -- neo-tree v3.x, position=right, width=40; <leader>e toggle, \ reveal
    Telescope.lua               -- telescope latest release tag (v0.2.x) + fzf-native + ui-select; <leader>s* keymaps
    Treesitter.lua              -- nvim-treesitter `main` branch (see below)
    vim-tmux-navigator.lua      -- christoomey/vim-tmux-navigator, lazy=false
claude-testing-grounds/         -- one test file per supported language + harness/ (automated test suite)
```

Mason plugins use the `mason-org/` GitHub org (moved from `williamboman/`); mason-null-ls is `jay-babu/mason-null-ls.nvim`.

---

## System Requirements (installed outside nvim)

Linux (Ubuntu): `sudo apt install openjdk-25-jdk golang-go clang shellcheck unzip ripgrep fd-find`
Neovim 0.12 on Ubuntu: official release tarball extracted to `/opt/nvim`, symlinked to `/usr/local/bin/nvim` (apt only ships 0.11).

- Java 21+ → jdtls, ktlint, google-java-format
- Go → mason builds gopls / goimports / gofumpt / golangci-lint-langserver with it
- clang → C/C++ compiler used by clangd `--query-driver`
- shellcheck → picked up automatically by bashls
- ripgrep / fd → Telescope live_grep / file finding
- A C compiler (gcc/clang) → nvim-treesitter compiles parsers (tree-sitter CLI itself comes from mason)

---

## Language Support

Supported: Python · C · C++ · TS · JS · JSX · TSX · Java · Kotlin · Go · HTML · CSS · JSON · XML · YAML · TOML · INI/systemd · conf files · .env · Bash · Lua.
**Do not re-add pruned servers** (`rust_analyzer`, `angularls`, `tailwindcss`, `denols`) unless asked.

### LSP (`lua/plugins/Lsp.lua`)

Uses `vim.lsp.config()` + `vim.lsp.enable()` (native API). `mason-lspconfig` (`automatic_enable = false`) with `ensure_installed = vim.tbl_keys(servers)`.

| Language          | Server(s)                      | Notes |
|-------------------|--------------------------------|-------|
| Python            | `pyright` + `ruff`             | pyright: basic type checking, venv auto-detect; ruff: lint/fixes/imports (hover disabled) |
| C / C++           | `clangd`                       | clang-tidy, iwyu, fallback-style=llvm; `<leader>ch` header/source |
| Java              | `jdtls`                        | per-project workspace `stdpath("data")/jdtls-workspace/<dirname>`; built-in format disabled |
| Kotlin            | `kotlin_lsp`                   | JetBrains' official server. fwcd `kotlin_language_server` is deprecated — don't re-add |
| Go                | `gopls` + `golangci_lint_ls`   | gopls: gofumpt, staticcheck; golangci-lint binary installed via `core.mason_ensure` |
| TS/JS/JSX/TSX     | `ts_ls` + `eslint`             | eslint only attaches in projects with an eslint config |
| HTML / CSS        | `html`, `cssls`                | |
| JSON / YAML       | `jsonls`, `yamlls`             | |
| XML               | `lemminx`                      | also the XML formatter (trimTrailingWhitespace etc. enabled) |
| TOML              | `taplo`                        | also the TOML formatter; root falls back to the file's dir (taplo ignores "detached" files) |
| Bash              | `bashls`                       | uses system shellcheck. Not attached to `.env` (filetype `dotenv`) |
| Lua               | `lua_ls`                       | |

Capabilities: `cmp_nvim_lsp.default_capabilities()` merged into all servers. Position encoding forced to **utf-16** for every client (`offsetEncoding` + `general.positionEncodings`) — otherwise ruff picks utf-8 while pyright/null-ls use utf-16.
Use `client:supports_method()` (colon syntax).

### Formatters (`lua/plugins/Autoformatting.lua`)

none-ls + none-ls-extras + mason-null-ls. **Format-on-save is one global `BufWritePre` autocmd (`FormatOnSave` group)** with exactly one formatter per filetype:
- if none-ls has a formatter for the filetype → only null-ls formats;
- otherwise only whitelisted LSP formatters (`lemminx`, `taplo`) format; trailing whitespace is stripped first (lemminx doesn't);
- if nothing applies the save is silent (no "no matching language servers" warning).
Skip with `<leader>sn` (`noautocmd w`).

| Language                      | Formatter                     |
|-------------------------------|-------------------------------|
| Python                        | `ruff_format` (none-ls-extras) |
| Java                          | `google_java_format`          |
| C / C++                       | `clang_format` (c, cpp, cuda, proto — **not java**) |
| Kotlin                        | `ktlint`                      |
| Go                            | `goimports` then `gofumpt`    |
| JS/TS/JSX/TSX/CSS/SCSS/HTML/JSON/JSONC/YAML/Markdown | `prettier` (mason package is `prettier`, not `prettierd`) |
| Bash / sh                     | `shfmt`                       |
| Lua                           | `stylua`                      |
| XML / TOML                    | `lemminx` / `taplo` (LSP)     |
| INI, conf, tmux.conf, .env    | none (intentionally)          |

Also: `checkmake` (Makefile diagnostics).

### Treesitter (`lua/plugins/Treesitter.lua`) — `main` branch

The `master` branch is archived; `main` is a rewrite with a different API: no `configs.setup`, no `auto_install`, no lazy-loading.
- `ensure_installed` list installed via `require("nvim-treesitter").install()`; parsers are compiled by the **tree-sitter CLI from mason** (`tree-sitter-cli`), so mason is a dependency (must be set up first).
- Highlighting/indent are started per buffer in a `FileType` autocmd (`vim.treesitter.start` + `indentexpr`); a missing-but-supported parser is installed on first use.
- nvim-treesitter's per-step info messages are muted (they caused a `-- More --` prompt on fresh installs); one start/finish `vim.notify` is shown instead. Warnings/errors still show.
- Parser reuse: `bash` for sh/zsh/dotenv, `ini` for dosini/systemd/confini, `ssh_config` for sshconfig, `git_config` for gitconfig.
- There is **no `tmux` parser** on `main`; tmux.conf uses Vim's regex syntax. Generic `.conf` files (filetype `conf`) also use regex syntax.

---

## Completion (`lua/plugins/Autocompletion.lua`)

`nvim-cmp` with sources: copilot → lazydev (group_index=0) → nvim_lsp → luasnip → path.
Key mappings: `<C-n>`/`<C-p>` select, `<C-y>` confirm, `<C-Space>` trigger, `<C-b>`/`<C-f>` scroll docs, `<C-l>`/`<C-h>` snippet jump.

## Copilot (`lua/plugins/Copilot.lua`)

- `copilot.lua`: suggestion/panel disabled — completions flow through nvim-cmp via `copilot-cmp`
- `CopilotChat.nvim`: `<leader>cc` toggle, `<leader>ce` explain selection (visual mode)

## Colorscheme (`lua/plugins/Colortheme.lua`)

Active: **kanagawa** wave, `transparent = true`. Both kanagawa and vscode.nvim are loaded (`lazy=false, priority=1000`) but only kanagawa sets `vim.cmd.colorscheme`.
Lualine theme switches via `$NVIM_THEME` env var (`kanagawa` default, `onedark` alternative).

---

## Testing

Automated suite: **`claude-testing-grounds/harness/run_tests.sh [file ...]`** (~6 s, all files in parallel, on a temp copy).
Per file it checks: filetype, treesitter highlight language, expected LSP clients attach **and answer** a request,
format-on-save cleans injected trailing whitespace (or that nothing formats, for conf-type files), and no errors in `:messages`.
Expectations per file live in `harness/expect.lua` — add an entry there when adding a language.

Test files: `test.py`, `test.c`, `test.cpp`, `Test.java`, `test.kt`, `gotest/main.go` (+ `go.mod`), `test.ts`, `test.tsx`,
`test.js`, `test.jsx`, `test.html`, `test.css`, `test.json`, `test.xml`, `test.yaml`, `test.toml`, `test.ini`, `test.conf`,
`tmux.conf`, `.env`, `test.sh`, `test.lua`.

Headless caveats when writing tests:
- `mason-lspconfig` skips `ensure_installed` in headless mode — use a pty (`script -qec "nvim ..." /dev/null`) or `:MasonInstall`.
- alpha skips the dashboard when nvim is started with `-c`/`+cmd` — use `--cmd` instead.
- Keys from `nvim_feedkeys` are not processed while inside `vim.wait`; drive typing with `vim.defer_fn` timers.
- Use `nvim -n` so killed test runs don't leave swap files that block the next run with a prompt.

---

## Clean Install Guarantee

`rm -rf ~/.local/share/nvim && nvim` produces a fully working install, unattended (verified: ~30 s, no prompts):
- **lazy.nvim** auto-bootstraps and installs all plugins from `lazy-lock.json`
- **mason-lspconfig** / **mason-null-ls** / `core.mason_ensure` install all servers, formatters, golangci-lint and tree-sitter-cli
- **nvim-treesitter** installs all parsers once tree-sitter-cli is present
- **`lua/core/env.lua`** puts mason/bin + Java on PATH before any plugin loads (also in GUI/non-shell launches)

Can be re-verified without touching the real install by pointing `XDG_DATA_HOME`/`XDG_STATE_HOME`/`XDG_CACHE_HOME` at a temp dir.

---

## Known Non-Issues

- jdtls prints harmless JVM warnings on startup (`incubator modules`, `sun.misc.Unsafe`)
- `[LSP][null-ls] timeout` on first Java file open — jdtls JVM cold-start only
- `:checkhealth` warnings for cargo/ruby/php/julia/composer (mason optional providers) and "unknown filetype" lines from lspconfig are expected
- golangci-lint-langserver has no document symbols — only diagnostics
