local child = MiniTest.new_child_neovim()
local eq = MiniTest.expect.equality

local T = MiniTest.new_set({
	hooks = {
		pre_case = function()
			child.restart({ '--noplugin', '-u', 'tests/minimal_init.lua' })
			child.lua([[
				_G.wk = require('plugins.which_key')
				vim.keymap.set('n', '<leader>fa', ':echo a<CR>', { desc = 'find a' })
				vim.keymap.set('n', '<leader>fb', ':echo b<CR>', { desc = 'find b' })
				vim.keymap.set('n', '<leader>gc', ':echo c<CR>', { desc = 'git c' })
				vim.keymap.set('n', '<leader>gd', ':echo d<CR>', { desc = 'git d' })
				vim.keymap.set('n', '<leader>h', ':echo help<CR>', { desc = 'help' })
				vim.keymap.set('n', 'gx', ':echo x<CR>', { desc = 'open x' })
			]])
		end,
		post_once = child.stop,
	},
})

T['collect'] = MiniTest.new_set()

T['collect']['desc 付きのマッピングを収集する'] = function()
	child.lua([[
		local maps = wk.collect()
		_G.lhs_list = {}
		for _, map in ipairs(maps) do
			if map.lhs:find('<leader>') or map.lhs == 'gx' then
				table.insert(_G.lhs_list, map.lhs)
			end
		end
		table.sort(_G.lhs_list)
	]])
	eq(child.lua_get([[_G.lhs_list]]), { '<leader>fa', '<leader>fb', '<leader>gc', '<leader>gd', '<leader>h', 'gx' })
end

T['find'] = MiniTest.new_set()

T['find']['プレフィックスで絞り込む'] = function()
	child.lua([[
		_G.mappings = wk.collect()
		_G.found = wk.find('<leader>g')
	]])
	eq(child.lua_get([[#_G.found]]), 2)
	eq(child.lua_get([[_G.found[1].lhs]]), '<leader>gc')
	eq(child.lua_get([[_G.found[2].lhs]]), '<leader>gd')
end

T['show'] = MiniTest.new_set()

T['show']['フローティングウィンドウを開く'] = function()
	child.lua([[
		_G.before = #vim.api.nvim_list_wins()
		wk.show('<leader>')
		_G.after = #vim.api.nvim_list_wins()
	]])
	eq(child.lua_get([[_G.after]]), child.lua_get([[_G.before]]) + 1)
end

T['show']['グループ名を表示する'] = function()
	child.lua([[
		wk.register_group('<leader>f', 'Find')
		wk.register_group('<leader>g', 'Git')
		wk.show('<leader>')
		local wins = vim.api.nvim_list_wins()
		local buf = vim.api.nvim_win_get_buf(wins[#wins])
		_G.lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	]])
	local lines = child.lua_get([[_G.lines]])
	local has_find, has_git = false, false
	for _, line in ipairs(lines) do
		if line:find('Find') then has_find = true end
		if line:find('Git') then has_git = true end
	end
	eq(has_find, true)
	eq(has_git, true)
end

T['setup'] = MiniTest.new_set()

T['setup']['auto_detect でプレフィックスが自動登録される'] = function()
	child.lua([[
		wk.setup({ auto_detect = true, delay = 100 })
		_G.prefixes = wk.get_auto_prefixes()
	]])
	local prefixes = child.lua_get([[_G.prefixes]])
	eq(vim.tbl_contains(prefixes, 'g'), true)
end

T['setup']['ignore_prefixes で除外できる'] = function()
	child.lua([[
		wk.setup({ auto_detect = true, delay = 100, ignore_prefixes = { 'g' } })
		_G.prefixes = wk.get_auto_prefixes()
	]])
	local prefixes = child.lua_get([[_G.prefixes]])
	eq(vim.tbl_contains(prefixes, 'g'), false)
end

T['detect_prefixes'] = MiniTest.new_set()

T['detect_prefixes']['非 leader プレフィックスを検出する'] = function()
	child.lua([[
		_G.prefixes = wk.detect_prefixes()
	]])
	local prefixes = child.lua_get([[_G.prefixes]])
	eq(vim.tbl_contains(prefixes, 'g'), true)
	eq(vim.tbl_contains(prefixes, '<leader>'), false)
end

T['detect_prefixes']['単体でマッピングがあるキーは除外する'] = function()
	child.lua([[
		vim.keymap.set('n', 'h', ':echo h<CR>', { desc = 'h only' })
		_G.prefixes = wk.detect_prefixes()
	]])
	local prefixes = child.lua_get([[_G.prefixes]])
	eq(vim.tbl_contains(prefixes, 'h'), false)
end

return T
