local child = MiniTest.new_child_neovim()
local eq = MiniTest.expect.equality

local T = MiniTest.new_set({
	hooks = {
		pre_case = function()
			child.restart({ '--noplugin', '-u', 'tests/minimal_init.lua' })
			child.lua([[
				_G.di = require('plugins.devicons')
			]])
		end,
		post_once = child.stop,
	},
})

T['get_icon'] = MiniTest.new_set()

T['get_icon']['拡張子からアイコンを返す'] = function()
	child.lua([[
		_G.icon, _G.hl = di.get_icon('test.lua')
	]])
	eq(child.lua_get([[_G.icon]]), '')
	eq(child.lua_get([[_G.hl]]), 'DevIconLua')
end

T['get_icon']['大文字拡張子も認識する'] = function()
	child.lua([[
		_G.icon, _G.hl = di.get_icon('test.LUA')
	]])
	eq(child.lua_get([[_G.icon]]), '')
	eq(child.lua_get([[_G.hl]]), 'DevIconLua')
end

T['get_icon']['ファイル名完全一致を優先する'] = function()
	child.lua([[
		_G.icon, _G.hl = di.get_icon('README.md')
	]])
	eq(child.lua_get([[_G.icon]]), '')
	eq(child.lua_get([[_G.hl]]), 'DevIconReadme')
end

T['get_icon']['未知の拡張子はデフォルトアイコン'] = function()
	child.lua([[
		_G.icon, _G.hl = di.get_icon('test.unknown')
	]])
	eq(child.lua_get([[_G.icon]]), '')
	eq(child.lua_get([[_G.hl]]), 'DevIconDefault')
end

T['get_icon_by_filetype'] = MiniTest.new_set()

T['get_icon_by_filetype']['ファイルタイプからアイコンを返す'] = function()
	child.lua([[
		_G.icon, _G.hl = di.get_icon_by_filetype('lua')
	]])
	eq(child.lua_get([[_G.icon]]), '')
	eq(child.lua_get([[_G.hl]]), 'DevIconLua')
end

T['setup_highlights'] = MiniTest.new_set()

T['setup_highlights']['ハイライトグループが定義されている'] = function()
	child.lua([[
		di.setup_highlights()
		_G.hl = vim.api.nvim_get_hl(0, { name = 'DevIconLua' })
	]])
	eq(child.lua_get([[_G.hl.fg]]), tonumber('51a0cf', 16))
end

return T
