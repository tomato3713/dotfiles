return {
	-- --- Framework && Library ---
	{ 'https://github.com/nvim-lua/plenary.nvim' },
	{ 'https://github.com/uga-rosa/utf8.nvim' },

	{
		'https://github.com/0xAdk/full_visual_line.nvim',
		lazy = { event = 'ModeChanged' },
		conf = function()
			require('full_visual_line').setup({})
		end,
	},

	{
		'https://github.com/shellRaining/hlchunk.nvim',
		lazy = { event = { 'BufReadPre', 'BufNewFile' } },
		conf = function()
			require('rc.hlchunk')
		end,
	},

	-- --- General Rich Text Editing ---
	{ 'https://github.com/simeji/winresizer' },

	{
		'https://github.com/monaqa/general-converter.nvim',
		conf = function()
			require('rc.general_converter')
		end,
	},

	{
		'https://github.com/karb94/neoscroll.nvim',
		conf = function()
			require('neoscroll').setup()
		end,
	},

	{
		'https://github.com/catgoose/nvim-colorizer.lua',
		conf = function()
			require('colorizer').setup()
		end,
	},

	{
		'https://github.com/folke/todo-comments.nvim',
		depends = 'plenary.nvim',
		conf = function()
			require('todo-comments').setup({
				keywords = {
					FIX = {
						icon = 'F', -- icon used for the sign, and in search results
						color = 'error', -- can be a hex color, or a named color (see below)
						alt = { 'FIXME', 'BUG', 'FIXIT', 'ISSUE' }, -- a set of other keywords that all map to this FIX keywords
					},
					TODO = { icon = 'T', color = 'info' },
					HACK = { icon = 'H', color = 'warning' },
					WARN = { icon = 'W', color = 'warning', alt = { 'WARNING', 'XXX' } },
					PERF = { icon = 'P', alt = { 'OPTIM', 'PERFORMANCE', 'OPTIMIZE' } },
					NOTE = { icon = 'N', color = 'hint', alt = { 'INFO' } },
				},
				highlight = {
					pattern = [[.*<(KEYWORDS)]],
					after = [[.?[\(.+)]?]],
				},
			})
		end,
	},

	-- --- Rich Code Editing ---
	{ 'https://github.com/thinca/vim-quickrun' },

	{ 'https://github.com/tpope/vim-surround' },

	{ 'https://github.com/tpope/vim-repeat' },

	{ 'https://github.com/wellle/targets.vim' },

	{
		'https://github.com/stevearc/quicker.nvim',
		conf = function()
			require('quicker').setup()
		end,
	},

	{
		'https://github.com/junegunn/vim-easy-align',
		add = function()
			-- Start interactive EasyAlign in visual mode (e.g. vipga)
			vim.keymap.set('x', 'ga', '<Plug>(EasyAlign)')
			-- Start interactive EasyAlign for a motion/text object (e.g. gaip)
			vim.keymap.set('n', 'ga', '<Plug>(EasyAlign)')
		end,
	},

	{
		'https://github.com/tyru/capture.vim',
		lazy = { cmd = 'Capture' },
	},

	{
		'https://github.com/stevearc/conform.nvim',
		conf = function()
			require('rc.conform')
		end,
	},

	{
		'https://github.com/danymat/neogen',
		depends = 'nvim-treesitter',
		add = function()
			vim.keymap.set('n', '<Leader>nf', function()
				require('neogen').generate()
			end, { silent = true })
		end,
		conf = function()
			require('neogen').setup()
		end,
	},

	{
		'https://github.com/cameron-wags/rainbow_csv.nvim',
		lazy = { ft = { 'csv', 'tsv', 'csv_semicolon', 'csv_whitespace', 'csv_pipe', 'rfc_csv', 'rfc_semicolon' } },
		conf = function()
			require('rainbow_csv').setup()
		end,
	},

	-- highlighting other uses of the word under the cursor
	{ 'https://github.com/RRethy/vim-illuminate' },

	{
		'https://github.com/nvim-mini/mini.nvim',
		depends = 'nvim-ts-context-commentstring',
		conf = function()
			require('rc.mini')
		end,
	},

	{
		'https://github.com/JoosepAlviste/nvim-ts-context-commentstring',
		depends = 'nvim-treesitter',
		conf = function()
			require('ts_context_commentstring').setup({
				enable_autocmd = false,
			})
		end,
	},

	{ 'https://github.com/mattn/vim-godoc' },

	{
		-- use treesitter to autoclose and autorename html tag
		'https://github.com/windwp/nvim-ts-autotag',
		depends = 'nvim-treesitter',
		conf = function()
			require('nvim-ts-autotag').setup()
		end,
	},

	{
		'https://github.com/nvim-treesitter/nvim-treesitter',
		rev = 'main',
		build = 'TSUpdate',
		conf = function()
			require('rc.treesitter')
		end,
	},

	{
		'https://github.com/nvim-treesitter/nvim-treesitter-textobjects',
		rev = 'main',
		depends = 'nvim-treesitter',
		conf = function()
			require('nvim-treesitter-textobjects').setup({ select = { lookahead = true } })
			local select = require('nvim-treesitter-textobjects.select')
			local keymaps = {
				ab = { '@block.outer', 'Select outer part of a block region' },
				ib = { '@block.inner', 'Select inner part of a block region' },
				ai = { '@conditional.outer', 'Select outer part of a conditional' },
				ii = { '@conditional.inner', 'Select inner part of a conditional' },
				al = { '@loop.outer', 'Select outer part of a loop' },
				il = { '@loop.inner', 'Select inner part of a loop' },
				af = { '@function.outer', 'Select outer part of a method/function definition' },
				['if'] = { '@function.inner', 'Select inner part of a method/function definition' },
			}
			for key, v in pairs(keymaps) do
				vim.keymap.set({ 'x', 'o' }, key, function()
					select.select_textobject(v[1], 'textobjects')
				end, { desc = v[2] })
			end
		end,
	},

	-- --- Git ---
	{
		'https://github.com/lewis6991/gitsigns.nvim',
		conf = function()
			require('rc.gitsigns')
		end,
	},

	-- --- File Exploer ---
	{
		'https://github.com/obaland/vfiler.vim',
		add = function()
			-- Disable embedded plugins.
			vim.g.loaded_netrw = 1
			vim.g.loaded_netrwPlugin = 1

			--- open filer in window
			vim.keymap.set('n', '<Leader>E', '<Cmd>VFiler -layout=none<CR>', { silent = true })
			--- open filer in side tab
			vim.keymap.set('n', '<Leader>e', '<Cmd>VFiler -layout=left<CR>', { silent = true })
		end,
		conf = function()
			--- Support operation two buffers file explorer
			local action = require('vfiler/action')
			require('vfiler/config').setup({
				options = {
					auto_resize = true,
					keep = true,
					name = 'explorer',
					columns = 'indent,icon,name,git',
					iconstring = '-',
					git = { enabled = true, untracked = true, ignored = true },
					width = 34,
					listed = false,
				},
				mappings = {
					['<C-l>'] = action.reload,
					['<C-s>'] = action.toggle_sort,
					['N'] = action.new_file,
					['K'] = action.new_directory,
					['s'] = action.open_by_split,
					['v'] = action.open_by_vsplit,
				},
			})
		end,
	},

	-- Neovim plugin for a code outline window
	{
		'https://github.com/stevearc/aerial.nvim',
		conf = function()
			require('rc.aerial')
		end,
	},
}
