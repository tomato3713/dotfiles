local M = {}

M.my_group = vim.api.nvim_create_augroup('vimrcEx', {})

--- create autocmd in vimrcEx group
---@param event any
-- ---@param opts? vim.api.keyset.create_autocmd_opts
-- @return number
M.nvim_create_autocmd = function(event, opts)
	opts.group = M.my_group
	vim.api.nvim_create_autocmd(event, opts)
end

M.clear_vimrc_autocmd = function()
	vim.api.nvim_clear_autocmds({
		group = M.my_group,
	})
end

--- url のファイルを path にダウンロードする。is_override が false なら既存のファイルは残す
---@param url string
---@param path string
---@param is_override boolean
M.download_file = function(url, path, is_override)
	path = vim.fn.expand(path)
	if vim.uv.fs_stat(path) and not is_override then
		return
	end
	vim.fn.mkdir(vim.fs.dirname(path), 'p')
	-- os.execute はシェル経由で path をクォートしないため、引数を配列で渡す vim.system を使う
	vim.system({ 'curl', '-fsSL', '-o', path, url }):wait()
end

--- node で動くツールを、プロジェクトの .node-version ではなく nodenv の global 版で起動するための環境変数。
--- 未インストールの版が指定されたプロジェクトでは nodenv が起動を拒むし、
--- Homebrew の node (system) は新しすぎて動かないツールがある
---@return table<string, string>?
M.node_env = function()
	local root = vim.env.NODENV_ROOT or vim.fs.joinpath(vim.env.HOME, '.nodenv')
	local f = io.open(vim.fs.joinpath(root, 'version'))
	if not f then
		return nil
	end
	local version = vim.trim(f:read('*a'))
	f:close()
	return { NODENV_VERSION = version }
end

return M
