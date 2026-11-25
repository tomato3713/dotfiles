-- 実装・テスト・stories など、対になるファイルへ移動する (other.nvim 相当)

---@class other.Mapping
---@field pattern string 絶対パスに当てる Lua パターン
---@field target string キャプチャを %1 などで参照できる移動先のパス
---@field context string 候補が複数あるときに見分けるためのラベル

---@class other.Candidate
---@field file string
---@field context string

local M = {}

---@type other.Mapping[]
local mappings = {}

--- path に当てはまる mapping から移動先を作る。存在しないファイルと自分自身は除く
---@param path string
---@param maps other.Mapping[]
---@return other.Candidate[]
function M.candidates(path, maps)
	local result, seen = {}, { [path] = true }
	for _, m in ipairs(maps) do
		if path:match(m.pattern) then
			local file = path:gsub(m.pattern, m.target, 1)
			if not seen[file] and vim.uv.fs_stat(file) then
				seen[file] = true
				result[#result + 1] = { file = file, context = m.context }
			end
		end
	end
	return result
end

--- 今のバッファと対になるファイルを開く。複数あれば選ばせる
function M.open()
	local path = vim.fs.normalize(vim.api.nvim_buf_get_name(0))
	local cands = M.candidates(path, mappings)
	if #cands == 0 then
		vim.notify('other: 対になるファイルが見つからない', vim.log.levels.WARN)
		return
	end
	if #cands == 1 then
		vim.cmd.edit(vim.fn.fnameescape(cands[1].file))
		return
	end
	vim.ui.select(cands, {
		prompt = 'Other',
		format_item = function(c)
			return string.format('%s: %s', c.context, vim.fn.fnamemodify(c.file, ':~:.'))
		end,
	}, function(c)
		if c then
			vim.cmd.edit(vim.fn.fnameescape(c.file))
		end
	end)
end

---@param maps other.Mapping[]
function M.setup(maps)
	mappings = maps
	vim.api.nvim_create_user_command('Other', M.open, { desc = '対になるファイルを開く' })
end

return M
