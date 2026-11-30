local child = MiniTest.new_child_neovim()
local eq = MiniTest.expect.equality
local mru = require('plugins.mru')

local T = MiniTest.new_set({
	hooks = {
		pre_case = function()
			child.restart({ '--noplugin', '-u', 'tests/minimal_init.lua' })
			child.lua([[
				-- macOS の一時ディレクトリはシンボリックリンク越しなので、開いたバッファ名と揃うよう実パスにする
				local dir = vim.fn.tempname()
				vim.fn.mkdir(dir, 'p')
				_G.dir = vim.uv.fs_realpath(dir)
				_G.mru = require('plugins.mru')
			]])
		end,
		post_once = child.stop,
	},
})

T['merge'] = MiniTest.new_set()

T['merge']['新しい方を優先して重複を除く'] = function()
	eq(mru.merge({ 'b', 'a' }, { 'a', 'c', 'b' }, 10), { 'b', 'a', 'c' })
end

T['merge']['上限を超えた古いものを捨てる'] = function()
	eq(mru.merge({ 'a' }, { 'b', 'c' }, 2), { 'a', 'b' })
end

T['add'] = MiniTest.new_set()

T['add']['開き直したファイルを先頭に移す'] = function()
	child.lua([[
		mru.setup({ file = _G.dir .. '/mru' })
		mru.add('/x/a')
		mru.add('/x/b')
		mru.add('/x/a')
	]])
	eq(child.lua_get([[mru.list()]]), { '/x/a', '/x/b' })
end

T['add']['ignore に当てはまるパスは記録しない'] = function()
	child.lua([[
		mru.setup({
			file = _G.dir .. '/mru',
			ignore = function(path) return path:find('/doc/') ~= nil end,
		})
		mru.add('/x/doc/a.txt')
		mru.add('/x/b')
	]])
	eq(child.lua_get([[mru.list()]]), { '/x/b' })
end

T['add']['通常のバッファに入ると記録し、特殊なバッファは記録しない'] = function()
	child.lua([[
		mru.setup({ file = _G.dir .. '/mru' })
		vim.cmd.edit(_G.dir .. '/a.txt')
		vim.cmd('enew | setlocal buftype=nofile')
		vim.api.nvim_buf_set_name(0, _G.dir .. '/scratch')
		vim.cmd.edit(_G.dir .. '/scratch')
	]])
	eq(child.lua_get([[mru.list()]]), { child.lua_get([[_G.dir .. '/a.txt']]) })
end

T['save'] = MiniTest.new_set()

T['save']['別のインスタンスが保存した履歴を消さずにマージする'] = function()
	child.lua([[
		vim.fn.writefile({ '/x/other', '/x/a' }, _G.dir .. '/mru')
		mru.setup({ file = _G.dir .. '/mru' })
		mru.add('/x/a')
		mru.save()
	]])
	eq(child.lua_get([[vim.fn.readfile(_G.dir .. '/mru')]]), { '/x/a', '/x/other' })
end

T['setup'] = MiniTest.new_set()

T['setup']['保存先が無ければ import の履歴を取り込む'] = function()
	child.lua([[
		vim.fn.writefile({ '/x/old' }, _G.dir .. '/old')
		mru.setup({ file = _G.dir .. '/new/mru', import = _G.dir .. '/old' })
	]])
	eq(child.lua_get([[mru.list()]]), { '/x/old' })
end

T['setup']['保存先があれば import を無視する'] = function()
	child.lua([[
		vim.fn.writefile({ '/x/old' }, _G.dir .. '/old')
		vim.fn.writefile({ '/x/current' }, _G.dir .. '/mru')
		mru.setup({ file = _G.dir .. '/mru', import = _G.dir .. '/old' })
	]])
	eq(child.lua_get([[mru.list()]]), { '/x/current' })
end

return T
