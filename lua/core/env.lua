-- Ensure critical paths are available regardless of how nvim is launched
-- (terminal with zshrc, GUI app, tmux, etc.)

local function prepend_path(dir, even_if_missing)
	if not even_if_missing and vim.fn.isdirectory(dir) ~= 1 then return end
	local path = vim.env.PATH or ""
	if not path:find(dir, 1, true) then
		vim.env.PATH = dir .. (path ~= "" and (":" .. path) or "")
	end
end

-- Mason-installed binaries (LSPs, formatters, linters, tree-sitter CLI).
-- Added even if the dir doesn't exist yet: on a fresh install mason creates it during the first launch.
prepend_path(vim.fn.stdpath("data") .. "/mason/bin", true)

-- Java: prefer the version already set by the shell; otherwise look for a JDK in
-- descending version order (jdtls requires 21+). Works on macOS (homebrew) and Linux.
local function find_java_home()
	if vim.fn.has("mac") == 1 then
		for _, v in ipairs({ "openjdk@25", "openjdk@21", "openjdk" }) do
			local dir = "/opt/homebrew/opt/" .. v .. "/libexec/openjdk.jdk/Contents/Home"
			if vim.fn.isdirectory(dir) == 1 then
				return dir
			end
		end
		return nil
	end
	-- Linux: distro JDKs live in /usr/lib/jvm/java-<ver>-openjdk-<arch>
	for _, ver in ipairs({ 25, 21 }) do
		local matches = vim.fn.glob("/usr/lib/jvm/java-" .. ver .. "-openjdk*", false, true)
		for _, dir in ipairs(matches) do
			if vim.fn.executable(dir .. "/bin/java") == 1 then
				return dir
			end
		end
	end
	return nil
end

if not vim.env.JAVA_HOME or vim.fn.isdirectory(vim.env.JAVA_HOME) ~= 1 then
	vim.env.JAVA_HOME = find_java_home()
end
if vim.env.JAVA_HOME then
	prepend_path(vim.env.JAVA_HOME .. "/bin")
end
