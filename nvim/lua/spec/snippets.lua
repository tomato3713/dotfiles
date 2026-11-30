return {
	-- --- Snippets
	{
		'https://github.com/hrsh7th/vim-vsnip',
		lazy = { event = 'InsertEnter' },
		depends = 'friendly-snippets',
		add = function()
			-- 補完メニューにはスニペットを出さないため、prefix を入力してから明示的に展開する
			vim.keymap.set({ 'i', 's' }, '<C-l>', function()
				return vim.fn['vsnip#available'](1) == 1 and '<Plug>(vsnip-expand-or-jump)' or '<C-l>'
			end, { expr = true, noremap = false })
			vim.keymap.set({ 'i', 's' }, '<C-f>', function()
				return vim.fn['vsnip#jumpable'](1) == 1 and '<Plug>(vsnip-jump-next)' or '<C-f>'
			end, { expr = true, noremap = false })
			vim.keymap.set({ 'i', 's' }, '<C-b>', function()
				return vim.fn['vsnip#jumpable'](-1) == 1 and '<Plug>(vsnip-jump-prev)' or '<C-b>'
			end, { expr = true, noremap = false })

			-- vim.g.vsnip_filetypes = {}
			-- stdpath('config') を使うのは Windows でも同じ設定で動くように
			vim.g.vsnip_snippet_dir = vim.fn.stdpath('config') .. '/snippets'
		end,
	},

	-- snippets collections
	{
		'https://github.com/rafamadriz/friendly-snippets',
		lazy = { source = 'vim-vsnip' },
	},
}
