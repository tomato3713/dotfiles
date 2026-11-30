return {
	{
		'https://github.com/vim-denops/denops.vim',
		add = function()
			-- g:useShared を立てたときだけ denops-shared-server に接続する
			if vim.g.useShared then
				vim.g.denops_server_addr = '127.0.0.1:32123'
			end

			vim.api.nvim_create_user_command('DenopsCacheUpdate', function()
				vim.fn['denops#cache#update']({ reload = true })
			end, {})
			vim.api.nvim_create_user_command('DenopsRestart', function()
				vim.fn['denops#server#restart']()
			end, {})

			-- noremap + inoremap + cnoremap 相当
			vim.keymap.set({ 'n', 'v', 'o', 'i', 'c' }, '<C-c>', '<Cmd>call denops#interrupt()<CR><C-c>', { silent = true })
		end,
	},

	{
		'https://github.com/vim-denops/denops-shared-server.vim',
		lazy = { source = 'denops.vim' },
		add = function()
			vim.api.nvim_create_user_command('DenopsSharedServer', function(o)
				vim.fn['denops_shared_server#' .. o.args]()
			end, {
				nargs = 1,
				complete = function()
					return { 'install', 'uninstall', 'restart' }
				end,
			})
		end,
	},

	{
		'https://github.com/vim-denops/denops-startup-recorder.vim',
		-- :DenopsStartupRecorderDisplayEvents
	},

	-- --- Denops plugins ---
	{
		'https://github.com/lambdalisue/vim-kensaku',
		depends = 'denops.vim',
	},

	{
		'https://github.com/lambdalisue/vim-kensaku-search',
		depends = 'vim-kensaku',
		add = function()
			vim.keymap.set('c', '<CR>', function()
				return vim.fn.getcmdtype() == '/' and '<Plug>(kensaku-search-replace)<CR>' or '<CR>'
			end, { expr = true })
		end,
	},

	-- --- SKK ---
	{
		'https://github.com/vim-skk/skkeleton',
		depends = 'denops.vim',
		add = function()
			vim.keymap.set({ 'i', 'c', 't' }, '<C-j>', '<Plug>(skkeleton-toggle)')
		end,
		conf = function()
			require('rc.skkeleton')
		end,
	},

	{
		'https://github.com/delphinus/skkeleton_indicator.nvim',
		depends = 'skkeleton',
		conf = function()
			require('skkeleton_indicator').setup({
				alwaysShown = false,
			})
		end,
	},
}
