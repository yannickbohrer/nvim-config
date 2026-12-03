-- Usage: nvim --headless <file> -c "lua EXPECT={...}" -c "luafile lang_test.lua"
-- EXPECT = { clients = {...}, lang = "python", format = true, ft = "python", timeout = 60000 }
local E = dofile(vim.env.HARNESS_DIR .. "/expect.lua")[vim.fn.expand("%:t")]
local buf = vim.api.nvim_get_current_buf()
local file = vim.api.nvim_buf_get_name(buf)
local out = {}
local ok_all = true
local function check(cond, msg)
	table.insert(out, (cond and "  PASS " or "  FAIL ") .. msg)
	if not cond then
		ok_all = false
	end
end

local function names()
	return vim.tbl_map(function(c)
		return c.name
	end, vim.lsp.get_clients({ bufnr = buf }))
end

-- filetype
check(vim.bo[buf].filetype == E.ft, "filetype = " .. vim.bo[buf].filetype .. " (want " .. E.ft .. ")")

-- treesitter highlighting (wait for possible auto-install)
vim.wait(E.lang == "none" and 1500 or 60000, function()
	return vim.treesitter.highlighter.active[buf] ~= nil
end, 200)
local hl = vim.treesitter.highlighter.active[buf]
local tslang = hl and hl.tree:lang() or "none"
check(tslang == E.lang, "treesitter highlight lang = " .. tslang .. " (want " .. tostring(E.lang) .. ")")

-- LSP attach
vim.wait(E.timeout or 60000, function()
	local n = names()
	for _, want in ipairs(E.clients) do
		if not vim.list_contains(n, want) then
			return false
		end
	end
	return true
end, 250)
local attached = names()
for _, want in ipairs(E.clients) do
	check(vim.list_contains(attached, want), "LSP attached: " .. want)
end
if E.forbid then
	for _, bad in ipairs(E.forbid) do
		check(not vim.list_contains(attached, bad), "LSP NOT attached: " .. bad)
	end
end

-- LSP actually answers (documentSymbol or hover), for real language servers
for _, c in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
	if vim.list_contains(E.clients, c.name) and c.name ~= "null-ls" and not (E.no_query or {})[c.name] then
		local method = c:supports_method("textDocument/documentSymbol") and "textDocument/documentSymbol"
			or (c:supports_method("textDocument/diagnostic") and "textDocument/diagnostic")
			or nil
		if method then
			local resp
			for _ = 1, 20 do -- servers may still be indexing
				resp = c:request_sync(method, { textDocument = vim.lsp.util.make_text_document_params(buf) }, 15000, buf)
				if resp and resp.err == nil and resp.result ~= nil and (type(resp.result) ~= "table" or not vim.tbl_isempty(resp.result)) then
					break
				end
				vim.wait(3000)
			end
			local good = resp and resp.err == nil and resp.result ~= nil
			check(good, c.name .. " answers " .. method .. (good and "" or (" err=" .. vim.inspect(resp and resp.err))))
		else
			check(true, c.name .. " (no symbol/diagnostic method to query)")
		end
	end
end

-- format on save: write once to canonicalise, then add trailing whitespace and save again
if E.format ~= nil then
	vim.cmd("silent write")
	local canonical = vim.fn.readfile(file)
	local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	for i, l in ipairs(lines) do
		if l ~= "" then
			lines[i] = l .. "    "
		end
	end
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.cmd("silent write")
	local after = vim.fn.readfile(file)
	local trailing = false
	for _, l in ipairs(after) do
		if l:match("%s$") then
			trailing = true
		end
	end
	if E.format then
		check(not trailing and vim.deep_equal(after, canonical), "format-on-save cleans the file")
	else
		check(trailing, "no formatter runs on save (file left as-is)")
	end
end

-- errors in :messages
local msgs = vim.fn.execute("messages")
local bad = {}
for line in msgs:gmatch("[^\n]+") do
	if line:match("[Ee]rror") or line:match("E%d%d%d+:") or line:match("failed") then
		table.insert(bad, line)
	end
end
check(#bad == 0, "no errors in :messages" .. (#bad > 0 and (": " .. table.concat(bad, " | ")) or ""))

print(("%s %s  [clients: %s]\n%s"):format(ok_all and "OK  " or "FAIL", vim.fn.fnamemodify(file, ":t"), table.concat(attached, ","), table.concat(out, "\n")))
vim.cmd("qa!")
