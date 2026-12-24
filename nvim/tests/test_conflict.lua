local eq = MiniTest.expect.equality
local conflict = require('plugins.conflict')

local merge = {
	'a',
	'<<<<<<< HEAD',
	'ours',
	'=======',
	'theirs',
	'>>>>>>> topic',
	'b',
}

local zdiff3 = {
	'<<<<<<< HEAD',
	'ours',
	'||||||| base',
	'base',
	'=======',
	'theirs',
	'>>>>>>> topic',
}

---@param lines string[]
---@param lnum integer
local function buffer(lines, lnum)
	vim.cmd.enew({ bang = true })
	vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
	vim.api.nvim_win_set_cursor(0, { lnum, 0 })
end

local T = MiniTest.new_set()

T['parse'] = MiniTest.new_set()

T['parse']['マーカーの行番号を返す'] = function()
	eq(conflict.parse(merge), { { start = 2, sep = 4, finish = 6 } })
end

T['parse']['zdiff3 の base の位置も返す'] = function()
	eq(conflict.parse(zdiff3), { { start = 1, base = 3, sep = 5, finish = 7 } })
end

T['parse']['終わりのマーカーが無い競合は無視する'] = function()
	eq(conflict.parse({ '<<<<<<< HEAD', 'ours', '=======' }), {})
end

T['parse']['7 文字ちょうどでない行はマーカーとみなさない'] = function()
	eq(conflict.parse({ '<<<<<<<< x', 'ours', '=======', 'theirs', '>>>>>>>' }), {})
end

T['pick'] = MiniTest.new_set({
	parametrize = {
		{ 'ours', { 'ours' } },
		{ 'theirs', { 'theirs' } },
		{ 'both', { 'ours', 'theirs' } },
		{ 'base', { 'base' } },
		{ 'none', {} },
	},
})

T['pick']['選んだ側の行を返す'] = function(choice, expected)
	eq(conflict.pick(zdiff3, conflict.parse(zdiff3)[1], choice), expected)
end

T['pick base なし'] = MiniTest.new_set()

T['pick base なし']['base の無い競合で base を選ぶと nil を返す'] = function()
	eq(conflict.pick(merge, conflict.parse(merge)[1], 'base'), nil)
end

T['resolve'] = MiniTest.new_set()

T['resolve']['カーソル位置の競合をマーカーごと置き換える'] = function()
	buffer(merge, 3)
	conflict.resolve('theirs')
	eq(vim.api.nvim_buf_get_lines(0, 0, -1, false), { 'a', 'theirs', 'b' })
end

T['resolve']['競合の外では何も変えない'] = function()
	buffer(merge, 1)
	conflict.resolve('ours')
	eq(vim.api.nvim_buf_get_lines(0, 0, -1, false), merge)
end

T['jump'] = MiniTest.new_set()

T['jump']['前後の競合の先頭へ移動する'] = function()
	local lines = vim.list_extend(vim.deepcopy(merge), merge)
	buffer(lines, 1)
	conflict.jump(1)
	eq(vim.fn.line('.'), 2)
	conflict.jump(1)
	eq(vim.fn.line('.'), 9)
	conflict.jump(-1)
	eq(vim.fn.line('.'), 2)
end

T['jump']['先に競合が無ければ動かない'] = function()
	buffer(merge, 7)
	conflict.jump(1)
	eq(vim.fn.line('.'), 7)
end

T['label'] = MiniTest.new_set()

--- main と topic が同じ行を変えたリポジトリで args を実行し、競合したファイルに付くラベルを返す
---@param branch string
---@param args string[]
---@return string[]
local function labels(branch, args)
	local dir = vim.fn.tempname()
	vim.fn.mkdir(dir, 'p')
	local file = vim.fs.joinpath(dir, 'f.txt')
	local function git(...)
		local cmd = { 'git', '-C', dir, '-c', 'user.name=t', '-c', 'user.email=t@example.com', '-c', 'commit.gpgsign=false', ... }
		return vim.system(cmd, { text = true }):wait()
	end
	local function commit(text)
		vim.fn.writefile({ text }, file)
		git('add', '.')
		eq(git('commit', '-m', text).code, 0)
	end
	git('init', '-b', 'main')
	commit('base')
	git('switch', '-c', 'topic')
	commit('topic change')
	git('switch', 'main')
	commit('main change')
	git('switch', branch)
	git(unpack(args))

	conflict.setup()
	vim.cmd.edit({ file, bang = true })
	local ns = vim.api.nvim_get_namespaces().conflict
	local found = {}
	for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true })) do
		local text = m[4].virt_text and vim.trim(m[4].virt_text[1][1]) or ''
		if text:find('ours') or text:find('theirs') then
			table.insert(found, text)
		end
	end
	vim.cmd.bwipeout({ bang = true })
	vim.fn.delete(dir, 'rf')
	return found
end

T['label']['merge の競合では両側のブランチ名が分かる'] = function()
	eq(labels('main', { 'merge', 'topic' }), { '(ours: main)', '(theirs: topic)' })
end

T['label']['rebase の競合でも両側のブランチ名が分かる'] = function()
	eq(labels('topic', { 'rebase', 'main' }), { '(ours: main)', '(theirs: topic)' })
end

T['command'] = MiniTest.new_set()

T['command']['サブコマンドで選んだ側が残る'] = function()
	conflict.setup()
	buffer(merge, 3)
	vim.cmd('Conflict theirs')
	eq(vim.api.nvim_buf_get_lines(0, 0, -1, false), { 'a', 'theirs', 'b' })
end

T['command']['引数が無ければメニューで選んだ側が残る'] = function()
	conflict.setup()
	buffer(merge, 3)
	local original = vim.ui.select
	local shown
	vim.ui.select = function(items, opts, on_choice)
		shown = vim.tbl_map(opts.format_item, items)
		on_choice(items[2])
	end
	local ok = pcall(vim.cmd, 'Conflict')
	vim.ui.select = original
	eq(ok, true)
	eq({ shown[1], shown[2], #shown }, { 'ours: HEAD', 'theirs: topic', 4 })
	eq(vim.api.nvim_buf_get_lines(0, 0, -1, false), { 'a', 'theirs', 'b' })
end

T['command']['サブコマンドを補完できる'] = function()
	conflict.setup()
	eq(vim.fn.getcompletion('Conflict b', 'cmdline'), { 'base', 'both' })
end

local child = MiniTest.new_child_neovim()

T['click'] = MiniTest.new_set({
	hooks = {
		pre_case = function()
			child.restart({ '-u', 'tests/minimal_init.lua' })
			child.o.lines, child.o.columns = 20, 120
			child.o.mouse = 'a'
			child.lua([[
				local file = vim.fn.tempname()
				vim.fn.writefile(..., file)
				require('plugins.conflict').setup()
				vim.cmd.edit(file)
			]], { zdiff3 })
		end,
		post_once = child.stop,
	},
	parametrize = {
		{ '[ours]', { 'ours' } },
		{ '[theirs]', { 'theirs' } },
		{ '[both]', { 'ours', 'theirs' } },
		{ '[base]', { 'base' } },
		{ '[none]', { '' } },
		{ 'HEAD', zdiff3 },
	},
})

--- 画面の 1 行目に見えている text の、先頭から offset 桁目をクリックする
---@param text string
---@param offset integer
local function click(text, offset)
	child.cmd('redraw')
	local row = child.lua_get([[vim.iter(vim.fn.range(1, 120)):map(function(c) return vim.fn.screenstring(1, c) end):join('')]])
	local col = assert(row:find(text, 1, true), row)
	child.api.nvim_input_mouse('left', 'press', '', 0, 0, col - 1 + offset)
	child.lua('vim.wait(50)')
end

T['click']['ボタンの左端を押すとその側が残り、ボタンの外では何も変わらない'] = function(text, expected)
	click(text, 0)
	eq(child.api.nvim_buf_get_lines(0, 0, -1, false), expected)
end

T['click']['ボタンの右端を押すとその側が残り、ボタンの外では何も変わらない'] = function(text, expected)
	click(text, #text - 1)
	eq(child.api.nvim_buf_get_lines(0, 0, -1, false), expected)
end

T['color'] = MiniTest.new_set({ parametrize = { { 'dark' }, { 'light' } } })

T['color']['配色を変えても ours / theirs / base の背景色を見分けられる'] = function(background)
	child.restart({ '-u', 'tests/minimal_init.lua' })
	child.lua("require('plugins.conflict').setup()")
	child.o.background = background
	child.cmd('colorscheme habamax')
	local seen = {}
	for _, name in ipairs({ 'Normal', 'ConflictOurs', 'ConflictTheirs', 'ConflictBase' }) do
		local bg = child.api.nvim_get_hl(0, { name = name, link = false }).bg
		eq(type(bg), 'number')
		eq(seen[bg], nil)
		seen[bg] = name
	end
	child.stop()
end

T['diagnostics'] = MiniTest.new_set({
	hooks = {
		pre_case = function()
			child.restart({ '-u', 'tests/minimal_init.lua' })
			child.lua([[
				local file = vim.fn.tempname()
				vim.fn.writefile(..., file)
				require('plugins.conflict').setup()
				vim.cmd.edit(file)
			]], { merge })
		end,
		post_once = child.stop,
	},
})

---@return boolean
local function diagnostics_enabled()
	return child.lua_get('vim.diagnostic.is_enabled({ bufnr = 0 })')
end

T['diagnostics']['競合が残っている間だけ診断が隠れる'] = function()
	eq(diagnostics_enabled(), false)
	child.cmd('2')
	child.type_keys(':Conflict ours<CR>')
	eq(diagnostics_enabled(), true)
	child.type_keys('u')
	eq(diagnostics_enabled(), false)
end

T['diagnostics']['競合の無いファイルの診断は隠れない'] = function()
	child.cmd('enew')
	eq(diagnostics_enabled(), true)
end

T['changes'] = MiniTest.new_set()

T['changes']['LOCAL と違う行は REMOTE、REMOTE と違う行は LOCAL から入った変更とする'] = function()
	local base_local = { 'a', 'L', 'c', 'd' }
	local base_remote = { 'a', 'b', 'c', 'R' }
	local merged = { 'a', 'L', 'c', 'R' }
	eq(conflict.changes(base_local, base_remote, merged), {
		{ lnum = 2, last = 2, side = 'LOCAL', text = 'L' },
		{ lnum = 4, last = 4, side = 'REMOTE', text = 'R' },
	})
end

T['changes']['削除は消えた位置の次の行に置く'] = function()
	eq(conflict.changes({ 'a', 'b', 'c' }, { 'a', 'c' }, { 'a', 'c' }), {
		{ lnum = 2, side = 'REMOTE', text = '1 行削除' },
	})
end

T['changes']['競合の範囲は CONFLICT の 1 件にまとめる'] = function()
	eq(conflict.changes({ 'a', 'x', 'b' }, { 'a', 'y', 'b' }, merge), {
		{ lnum = 2, last = 6, side = 'CONFLICT', text = '<<<<<<< HEAD' },
	})
end

return T
