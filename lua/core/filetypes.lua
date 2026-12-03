-- Extra filetype detection
vim.filetype.add({
	filename = {
		[".env"] = "dotenv",
	},
	pattern = {
		-- .env.local, .env.production, … (but not .envrc, which is a real shell script)
		["%.env%.[%w_.-]+"] = "dotenv",
	},
})
