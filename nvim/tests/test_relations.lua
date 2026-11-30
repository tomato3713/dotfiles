local child = MiniTest.new_child_neovim()
local eq = MiniTest.expect.equality
local relations = require('plugins.relations')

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
	eq(relations.candidates(dir .. '/a.go', go), { { file = dir .. '/a_test.go', context = 'test' } })
	eq(relations.candidates(dir .. '/b.go', go), {})
end

T['candidates']['自分自身は候補にしない'] = function()
	local dir = fixture({ 'a.go', 'a_test.go' })
	-- a_test.go は (.*)%.go$ にも当てはまり、a_test_test.go を指すが存在しないので除かれる
	eq(relations.candidates(dir .. '/a_test.go', go), { { file = dir .. '/a.go', context = 'implementation' } })
end

T['candidates']['複数の mapping が同じファイルを指しても 1 つにまとめる'] = function()
	local dir = fixture({ 'a.go', 'a_test.go' })
	local maps = vim.list_extend({ { pattern = '(.*)%.go$', target = '%1_test.go', context = 'dup' } }, go)
	eq(relations.candidates(dir .. '/a.go', maps), { { file = dir .. '/a_test.go', context = 'dup' } })
end

T['split_name'] = MiniTest.new_set({
	parametrize = {
		{ 'Foo.tsx', 'Foo', 'tsx' },
		{ 'Foo.stories.tsx', 'Foo', 'stories.tsx' },
		{ 'Makefile', 'Makefile', '' },
		{ '.eslintrc.js', '.eslintrc', 'js' },
		{ '.gitignore', '.gitignore', '' },
	},
})

T['split_name']['最初の . で幹と拡張子に分ける'] = function(name, stem, ext)
	eq({ relations.split_name(name) }, { stem, ext })
end

T['candidates']['同じディレクトリの拡張子違いのファイルを候補にする'] = function()
	local dir = fixture({ 'Foo.tsx', 'Foo.stories.tsx', 'Foo.module.scss', 'FooBar.tsx', 'sub/Foo.ts' })
	eq(relations.candidates(dir .. '/Foo.stories.tsx', {}), {
		{ file = dir .. '/Foo.module.scss', context = 'module.scss' },
		{ file = dir .. '/Foo.tsx', context = 'tsx' },
	})
end

T['candidates']['mapping の候補を拡張子違いより先に並べる'] = function()
	local dir = fixture({ 'a.go', 'a.s', 'a_test.go' })
	eq(relations.candidates(dir .. '/a.go', go), {
		{ file = dir .. '/a_test.go', context = 'test' },
		{ file = dir .. '/a.s', context = 's' },
	})
end

T['reference_pattern'] = MiniTest.new_set()

--- rg で pattern が line に当たるか
---@param pattern string
---@param line string
---@return boolean
local function hits(pattern, line)
	return vim.system({ 'rg', '--quiet', '--', pattern }, { stdin = line }):wait().code == 0
end

local function skip_without_rg()
	if vim.fn.executable('rg') == 0 then
		MiniTest.skip('rg がインストールされていない')
	end
end

T['reference_pattern']['Perl はパッケージ名で参照を探す'] = function()
	skip_without_rg()
	local p = relations.reference_pattern('/repo/lib/Foo/Bar.pm')
	eq(hits(p, 'use Foo::Bar;'), true)
	eq(hits(p, 'Foo::Bar->new'), true)
	eq(hits(p, 'use Foo::Bar::Baz;'), false)
	eq(hits(p, 'use Hoge::Foo::Bar;'), false)
end

T['reference_pattern']['JS/TS は拡張子を省いた import も探す'] = function()
	skip_without_rg()
	local p = relations.reference_pattern('/repo/src/components/Foo.stories.tsx')
	eq(hits(p, "import x from './Foo.stories'"), true)
	eq(hits(p, 'import x from "@/components/Foo.stories.tsx"'), true)
	eq(hits(p, "import x from './FooXstories'"), false)
	eq(hits(p, "import x from './Foo'"), false)
end

T['reference_pattern']['JS/TS はコメントに書かれたパスも探す'] = function()
	skip_without_rg()
	local p = relations.reference_pattern('/repo/src/Foo.ts')
	eq(hits(p, '// ../path/to/Foo.ts を参照'), true)
	eq(hits(p, '// see ../path/to/Foo.ts.'), true)
	eq(hits(p, '// see ../path/to/Foo'), true)
	eq(hits(p, '// see ../path/to/Foo.stories.ts'), false)
	eq(hits(p, '// see ../path/to/FooBar.ts'), false)
	eq(hits(p, '// see ../path/to/Foo-bar.ts'), false)
end

T['reference_pattern']['index はディレクトリ名で参照を探す'] = function()
	skip_without_rg()
	local p = relations.reference_pattern('/repo/src/Foo/index.ts')
	eq(hits(p, "import x from '../Foo'"), true)
	eq(hits(p, "import x from '../Foo/index'"), true)
	eq(hits(p, "import x from '../Foo/Bar'"), false)
end

T['reference_pattern']['その他はファイル名で探す'] = function()
	skip_without_rg()
	local p = relations.reference_pattern('/repo/config/app.yml')
	eq(hits(p, 'load("config/app.yml")'), true)
	eq(hits(p, 'load("config/appXyml")'), false)
end

T['open'] = MiniTest.new_set({
	hooks = {
		pre_case = function()
			child.restart({ '--noplugin', '-u', 'tests/minimal_init.lua' })
		end,
		post_once = child.stop,
	},
})

T['open']['候補が 1 つならそのまま開く'] = function()
	local dir = fixture({ 'a.go', 'a_test.go' })
	child.lua([[require('plugins.relations').setup(...)]], { go })
	child.cmd('edit ' .. dir .. '/a.go')
	child.cmd('Relations')
	eq(child.lua_get([[vim.fs.normalize(vim.api.nvim_buf_get_name(0))]]), dir .. '/a_test.go')
end

T['open']['候補が複数なら vim.ui.select で選ばせる'] = function()
	local dir = fixture({ 'a.tsx', 'a.test.tsx', 'a.spec.tsx' })
	child.lua([[
		require('plugins.relations').setup({})
		vim.ui.select = function(items, opts, on_choice)
			_G.labels = vim.tbl_map(opts.format_item, items)
			on_choice(items[2], 2)
		end
	]])
	child.cmd('cd ' .. dir)
	child.cmd('edit a.tsx')
	child.cmd('Relations')
	eq(child.lua_get([[_G.labels]]), { 'spec.tsx: a.spec.tsx', 'test.tsx: a.test.tsx' })
	eq(child.lua_get([[vim.fs.normalize(vim.api.nvim_buf_get_name(0))]]), dir .. '/a.test.tsx')
end

return T
