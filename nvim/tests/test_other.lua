local child = MiniTest.new_child_neovim()
local eq = MiniTest.expect.equality
local other = require('my.other')

--- 一時ディレクトリに空ファイルを作り、そのディレクトリを返す
---@param files string[]
---@return string
local function fixture(files)
	local dir = vim.fn.tempname()
	vim.fn.mkdir(dir, 'p')
	-- macOS の一時ディレクトリはシンボリックリンク越しなので、開いたバッファ名と揃うよう実パスにする
	dir = vim.uv.fs_realpath(dir)
	for _, f in ipairs(files) do
		local full = dir .. '/' .. f
		vim.fn.mkdir(vim.fs.dirname(full), 'p')
		vim.fn.writefile({}, full)
	end
	return dir
end

local go = {
	{ pattern = '(.*)_test%.go$', target = '%1.go', context = 'implementation' },
	{ pattern = '(.*)%.go$', target = '%1_test.go', context = 'test' },
}

local T = MiniTest.new_set()

T['candidates'] = MiniTest.new_set()

T['candidates']['存在するファイルだけを候補にする'] = function()
	local dir = fixture({ 'a.go', 'a_test.go', 'b.go' })
	eq(other.candidates(dir .. '/a.go', go), { { file = dir .. '/a_test.go', context = 'test' } })
	eq(other.candidates(dir .. '/b.go', go), {})
end

T['candidates']['自分自身は候補にしない'] = function()
	local dir = fixture({ 'a.go', 'a_test.go' })
	-- a_test.go は (.*)%.go$ にも当てはまり、a_test_test.go を指すが存在しないので除かれる
	eq(other.candidates(dir .. '/a_test.go', go), { { file = dir .. '/a.go', context = 'implementation' } })
end

T['candidates']['複数の mapping が同じファイルを指しても 1 つにまとめる'] = function()
	local dir = fixture({ 'a.go', 'a_test.go' })
	local maps = vim.list_extend({ { pattern = '(.*)%.go$', target = '%1_test.go', context = 'dup' } }, go)
	eq(other.candidates(dir .. '/a.go', maps), { { file = dir .. '/a_test.go', context = 'dup' } })
end

T['open'] = MiniTest.new_set({
	hooks = {
		pre_case = function()
			child.restart({ '-u', 'tests/minimal_init.lua' })
		end,
		post_once = child.stop,
	},
})

T['open']['候補が 1 つならそのまま開く'] = function()
	local dir = fixture({ 'a.go', 'a_test.go' })
	child.lua([[require('my.other').setup(...)]], { go })
	child.cmd('edit ' .. dir .. '/a.go')
	child.cmd('Other')
	eq(child.lua_get([[vim.fs.normalize(vim.api.nvim_buf_get_name(0))]]), dir .. '/a_test.go')
end

T['open']['候補が複数なら vim.ui.select で選ばせる'] = function()
	local dir = fixture({ 'a.tsx', 'a.test.tsx', 'a.spec.tsx' })
	child.lua([[
		require('my.other').setup({
			{ pattern = '(.*)%.tsx$', target = '%1.test.tsx', context = 'test' },
			{ pattern = '(.*)%.tsx$', target = '%1.spec.tsx', context = 'spec' },
		})
		vim.ui.select = function(items, opts, on_choice)
			_G.labels = vim.tbl_map(opts.format_item, items)
			on_choice(items[2], 2)
		end
	]])
	child.cmd('cd ' .. dir)
	child.cmd('edit a.tsx')
	child.cmd('Other')
	eq(child.lua_get([[_G.labels]]), { 'test: a.test.tsx', 'spec: a.spec.tsx' })
	eq(child.lua_get([[vim.fs.normalize(vim.api.nvim_buf_get_name(0))]]), dir .. '/a.spec.tsx')
end

return T
