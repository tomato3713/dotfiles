-- 最近使ったファイルの履歴 (vim-mr の mru 相当)
-- 記録はメモリ上だけで行い、保存時にファイルの内容とマージする。
-- 複数の Neovim を同時に開いていても、互いの履歴を上書きで消さないため。

---@class mru.Opts
---@field file? string 履歴の保存先
---@field max? integer 保存する件数の上限
---@field ignore? fun(path: string): boolean true を返したパスは記録しない
---@field import? string 保存先がまだ無いときに取り込む履歴ファイル

local M = {}

---@type mru.Opts
local config = {
	file = vim.fs.joinpath(vim.fn.stdpath('state'), 'my', 'mru'),
	max = 1000,
	ignore = function()
		return false
	end,
}

---@type string[] 新しいものが先頭
local recent = {}

--- 新しい順に並んだ 2 つの履歴を、前者を優先して重複なく max 件までにまとめる
---@param newer string[]
---@param older string[]
---@param max integer
---@return string[]
function M.merge(newer, older, max)
	local result, seen = {}, {}
	for _, list in ipairs({ newer, older }) do
		for _, path in ipairs(list) do
			if #result >= max then
				return result
			end
			if not seen[path] then
				seen[path] = true
				result[#result + 1] = path
			end
		end
	end
	return result
end

---@param file string
---@return string[]
local function read(file)
	if vim.fn.filereadable(file) == 0 then
		return {}
	end
	return vim.tbl_filter(function(line)
		return line ~= ''
	end, vim.fn.readfile(file))
end

---@param path string
function M.add(path)
	if path == '' then
		return
	end
	path = vim.fs.normalize(vim.fn.fnamemodify(path, ':p'))
	if config.ignore(path) then
		return
	end
	recent = M.merge({ path }, recent, config.max)
end

--- 履歴を新しい順に返す。他の Neovim が保存した分も含める
---@return string[]
function M.list()
	return M.merge(recent, read(config.file), config.max)
end

function M.save()
	vim.fn.mkdir(vim.fs.dirname(config.file), 'p')
	vim.fn.writefile(M.list(), config.file)
end

---@param opts? mru.Opts
function M.setup(opts)
	config = vim.tbl_extend('force', config, opts or {})
	recent = {}

	if config.import and vim.fn.filereadable(config.file) == 0 then
		local imported = read(config.import)
		if #imported > 0 then
			vim.fn.mkdir(vim.fs.dirname(config.file), 'p')
			vim.fn.writefile(M.merge(imported, {}, config.max), config.file)
		end
	end

	local group = vim.api.nvim_create_augroup('my.mru', {})
	vim.api.nvim_create_autocmd({ 'BufEnter', 'BufWritePost' }, {
		group = group,
		callback = function(ev)
			-- ヘルプや quickfix、ファイラーなどはファイルとして開き直すものではない
			if vim.bo[ev.buf].buftype == '' then
				M.add(vim.api.nvim_buf_get_name(ev.buf))
			end
		end,
	})
	-- 別の Neovim に切り替えたときにも履歴が見えるよう、終了時だけでなくフォーカスを外したときにも保存する
	vim.api.nvim_create_autocmd({ 'VimLeavePre', 'FocusLost' }, {
		group = group,
		callback = M.save,
	})
end

return M
