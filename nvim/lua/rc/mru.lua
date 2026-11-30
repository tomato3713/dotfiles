require('plugins.mru').setup({
	-- vim-mr から移行したときの履歴を引き継ぐ
	import = vim.fn.expand('~/.cache/mr/mru'),
	ignore = function(path)
		return path:find('/doc/.*%.txt$') ~= nil
			or path:find('/doc/.*%.jax$') ~= nil
			or path:find('/%.git/COMMIT_EDITMSG$') ~= nil
	end,
})
