return {
	-- --- Language Server Protocol ---
	{ 'https://github.com/mason-org/mason.nvim' },

	{ 'https://github.com/mason-org/mason-lspconfig.nvim' },

	{
		'https://github.com/neovim/nvim-lspconfig',
		depends = { 'mason.nvim', 'mason-lspconfig.nvim' },
		conf = function()
			require('rc.lsp')
		end,
	},

	-- ---- Additional LS support ----
	-- -------- LuaLS --------
	{
		'https://github.com/folke/lazydev.nvim',
		lazy = { ft = 'lua' },
		conf = function()
			require('lazydev').setup()
		end,
	},
}
