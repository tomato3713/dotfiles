-- git の競合マーカーを色分けし、カーソル位置の競合をどちらかの内容で置き換える。
-- diff 画面を開かなくても、マーカーが残ったファイルを直接編集して解消できるようにする
local M = {}

local ns = vim.api.nvim_create_namespace('conflict')

---@class conflict.Hunk
---@field start integer `<<<<<<<` の行 (1-indexed)
---@field base? integer `|||||||` の行。diff3 / zdiff3 のときだけある
---@field sep integer `=======` の行
---@field finish integer `>>>>>>>` の行

--- マーカーは 7 文字ちょうどで、後ろにラベルが付くか行末で終わる
---@param line string
---@param ch string
---@return boolean
local function is_marker(line, ch)
	local m = ch:rep(7)
	return line == m or vim.startswith(line, m .. ' ')
end

--- 行の並びから競合を取り出す。対応の取れないマーカーは無視する
---@param lines string[]
---@return conflict.Hunk[]
M.parse = function(lines)
	local hunks = {}
	local cur
	for i, line in ipairs(lines) do
		if is_marker(line, '<') then
			cur = { start = i }
		elseif cur and not cur.sep and not cur.base and is_marker(line, '|') then
			cur.base = i
		elseif cur and not cur.sep and line == '=======' then
			cur.sep = i
		elseif cur and cur.sep and is_marker(line, '>') then
			cur.finish = i
			table.insert(hunks, cur)
			cur = nil
		end
	end
	return hunks
end

---@param lines string[]
---@param from integer
---@param to integer
---@return string[]
local function slice(lines, from, to)
	return vim.list_slice(lines, from, to)
end

---@alias conflict.Choice 'ours'|'theirs'|'both'|'base'|'none'

--- 競合を choice で置き換えた後の行を返す
---@param lines string[]
---@param h conflict.Hunk
---@param choice conflict.Choice
---@return string[]?
M.pick = function(lines, h, choice)
	local ours = slice(lines, h.start + 1, (h.base or h.sep) - 1)
	local theirs = slice(lines, h.sep + 1, h.finish - 1)
	if choice == 'ours' then
		return ours
	elseif choice == 'theirs' then
		return theirs
	elseif choice == 'both' then
		return vim.list_extend(ours, theirs)
	elseif choice == 'base' then
		return h.base and slice(lines, h.base + 1, h.sep - 1) or nil
	elseif choice == 'none' then
		return {}
	end
end

---@param bufnr integer
---@return conflict.Hunk[], string[]
local function buf_hunks(bufnr)
	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	return M.parse(lines), lines
end

--- 行 lnum を含む競合
---@param hunks conflict.Hunk[]
---@param lnum integer
---@return conflict.Hunk?
M.find = function(hunks, lnum)
	for _, h in ipairs(hunks) do
		if h.start <= lnum and lnum <= h.finish then
			return h
		end
	end
end

--- カーソル位置の競合を解消する
---@param choice conflict.Choice
M.resolve = function(choice)
	local hunks, lines = buf_hunks(0)
	local h = M.find(hunks, vim.fn.line('.'))
	if not h then
		vim.notify('conflict: カーソル位置に競合がありません', vim.log.levels.WARN)
		return
	end
	local repl = M.pick(lines, h, choice)
	if not repl then
		vim.notify('conflict: base がありません (merge.conflictStyle = zdiff3 で残せます)', vim.log.levels.WARN)
		return
	end
	vim.api.nvim_buf_set_lines(0, h.start - 1, h.finish, false, repl)
	vim.api.nvim_win_set_cursor(0, { math.min(h.start, vim.api.nvim_buf_line_count(0)), 0 })
	if #hunks == 1 then
		vim.notify('conflict: すべての競合を解消しました')
	end
end

--- 次 (前) の競合の先頭へ移動する。端で止まるのは wrapscan を切っている検索と揃えるため
---@param dir 1|-1
M.jump = function(dir)
	local hunks = buf_hunks(0)
	local lnum = vim.fn.line('.')
	local target
	for i = (dir > 0 and 1 or #hunks), (dir > 0 and #hunks or 1), dir do
		local s = hunks[i].start
		if (dir > 0 and s > lnum) or (dir < 0 and s < lnum) then
			target = s
			break
		end
	end
	if not target then
		vim.notify('conflict: これ以上競合はありません', vim.log.levels.INFO)
		return
	end
	vim.cmd("normal! m'")
	vim.api.nvim_win_set_cursor(0, { target, 0 })
end

---@param bufnr integer
---@param from integer 先頭行 (1-indexed)
---@param to integer 末尾行 (1-indexed)
---@param group string
---@param namespace? integer
local function hl_lines(bufnr, from, to, group, namespace)
	if from > to then
		return
	end
	vim.api.nvim_buf_set_extmark(bufnr, namespace or ns, from - 1, 0, {
		end_row = to,
		hl_group = group,
		hl_eol = true,
		priority = 90,
	})
end

---@param bufnr integer
---@param lnum integer
---@param label string
---@param buttons? string[][] ラベルの後ろに並べる virt_text
local function mark_line(bufnr, lnum, label, buttons)
	vim.api.nvim_buf_set_extmark(bufnr, ns, lnum - 1, 0, {
		line_hl_group = 'ConflictMarker',
		virt_text = vim.list_extend({ { ' ' .. label, 'ConflictLabel' } }, buttons or {}),
		virt_text_pos = 'eol',
	})
end

---@param dir string
---@param ... string
---@return string? 失敗したときと出力が空のときは nil
local function git(dir, ...)
	local r = vim.system({ 'git', '-C', dir, ... }, { text = true }):wait()
	local out = vim.trim(r.stdout or '')
	return r.code == 0 and out ~= '' and out or nil
end

---@param path string
---@return string?
local function first_line(path)
	return vim.uv.fs_stat(path) and vim.fn.readfile(path, '', 1)[1] or nil
end

---@class conflict.Names
---@field ours? string
---@field theirs? string

--- マーカーのラベルだけではブランチが分からない側の名前を git から調べる。
--- rebase 中は HEAD がブランチを指さず、ours が rebase 先、theirs が元のブランチになる
---@param dir string
---@return conflict.Names
M.branch_names = function(dir)
	local git_dir = git(dir, 'rev-parse', '--absolute-git-dir')
	if not git_dir then
		return {}
	end
	for _, name in ipairs({ 'rebase-merge', 'rebase-apply' }) do
		local state = vim.fs.joinpath(git_dir, name)
		local onto = first_line(vim.fs.joinpath(state, 'onto'))
		if onto then
			local refs = git(dir, 'for-each-ref', '--points-at', onto, '--format=%(refname:short)', 'refs/heads', 'refs/remotes')
			local head = first_line(vim.fs.joinpath(state, 'head-name')) or ''
			return {
				ours = refs and vim.split(refs, '\n')[1] or onto:sub(1, 7),
				theirs = head:match('^refs/heads/(.+)$'),
			}
		end
	end
	return { ours = git(dir, 'symbolic-ref', '--short', 'HEAD') }
end

---@param side 'ours'|'theirs'
---@param line string マーカーの行
---@param names conflict.Names
---@return string
local function side_label(side, line, names)
	local label = vim.trim(line:sub(8))
	-- stash pop などでは HEAD 以外のラベルが付き、ours は今のブランチの内容とは限らない
	if side == 'theirs' or label == 'HEAD' then
		label = names[side] or label
	end
	return label == '' and ('(%s)'):format(side) or ('(%s: %s)'):format(side, label)
end

--- 競合に対して選べるもの。base は diff3 / zdiff3 のときだけある
---@param h conflict.Hunk
---@return conflict.Choice[]
local function choices_of(h)
	return h.base and { 'ours', 'theirs', 'both', 'base', 'none' } or { 'ours', 'theirs', 'both', 'none' }
end

---@param h conflict.Hunk
---@return string[][]
local function buttons_of(h)
	local chunks = {}
	for _, choice in ipairs(choices_of(h)) do
		table.insert(chunks, { ' ' })
		table.insert(chunks, { '[' .. choice .. ']', 'ConflictButton' })
	end
	return chunks
end

---@param bufnr integer
---@return integer 競合の数
M.highlight = function(bufnr)
	vim.api.nvim_buf_clear_namespace(bufnr, ns, 0, -1)
	local hunks, lines = buf_hunks(bufnr)
	local names = vim.b[bufnr].conflict_names or {}
	for _, h in ipairs(hunks) do
		mark_line(bufnr, h.start, side_label('ours', lines[h.start], names), buttons_of(h))
		hl_lines(bufnr, h.start + 1, (h.base or h.sep) - 1, 'ConflictOurs')
		if h.base then
			mark_line(bufnr, h.base, '(base)')
			hl_lines(bufnr, h.base + 1, h.sep - 1, 'ConflictBase')
		end
		mark_line(bufnr, h.sep, '')
		hl_lines(bufnr, h.sep + 1, h.finish - 1, 'ConflictTheirs')
		mark_line(bufnr, h.finish, side_label('theirs', lines[h.finish], names))
	end
	return #hunks
end

--- マウスの位置にあるボタンの選択肢を返す
---@return conflict.Choice? choice, integer? lnum
local function button_at_mouse()
	local pos = vim.fn.getmousepos()
	if pos.winid ~= vim.api.nvim_get_current_win() or pos.line == 0 then
		return
	end
	local hunks, lines = buf_hunks(0)
	local h = M.find(hunks, pos.line)
	if not h or h.start ~= pos.line then
		return
	end
	local line = lines[h.start]
	local tail = vim.fn.screenpos(pos.winid, h.start, #line)
	if tail.row ~= pos.screenrow then
		return
	end
	-- virt_text は行末の 1 桁を空けて始まる
	local col = tail.endcol + 2
	col = col + vim.fn.strdisplaywidth(' ' .. side_label('ours', line, vim.b.conflict_names or {}))
	for _, choice in ipairs(choices_of(h)) do
		local from = col + 1
		col = from + #choice + 2
		if from <= pos.screencol and pos.screencol < col then
			return choice, h.start
		end
	end
end

--- ボタンの上ならその選択肢で解消し、それ以外は普段のクリックのままにする
---@param bufnr integer
local function map_click(bufnr)
	vim.keymap.set('n', '<LeftMouse>', function()
		local choice, lnum = button_at_mouse()
		if not choice then
			return '<LeftMouse>'
		end
		-- expr の評価中はバッファを変更できない
		vim.schedule(function()
			vim.api.nvim_win_set_cursor(0, { lnum, 0 })
			M.resolve(choice)
		end)
		return '<Ignore>'
	end, { buffer = bufnr, expr = true, desc = 'click conflict button' })
end

local group = vim.api.nvim_create_augroup('conflict', {})

local in_mergetool = false

--- 競合が残っている間は診断を隠す。マーカーが構文エラーになり、本物のエラーと区別できないため。
--- 利用者が自分で切った診断を戻さないよう、ここで隠したバッファだけを元に戻す
---@param bufnr integer
---@param conflicted boolean
local function toggle_diagnostics(bufnr, conflicted)
	local hidden = vim.b[bufnr].conflict_diagnostics_hidden
	if conflicted and not hidden and vim.diagnostic.is_enabled({ bufnr = bufnr }) then
		vim.diagnostic.enable(false, { bufnr = bufnr })
		vim.b[bufnr].conflict_diagnostics_hidden = true
	elseif not conflicted and hidden and not in_mergetool then
		vim.diagnostic.enable(true, { bufnr = bufnr })
		vim.b[bufnr].conflict_diagnostics_hidden = false
	end
end

---@param bufnr integer
---@return integer 競合の数
local function refresh(bufnr)
	local count = M.highlight(bufnr)
	toggle_diagnostics(bufnr, count > 0)
	return count
end

--- 競合のあるバッファだけ、編集のたびに色分けを更新する
---@param bufnr integer
local function attach(bufnr)
	-- 編集のたびに git を呼ばずに済むよう、ブランチ名は読み込み時に調べておく
	local file = vim.api.nvim_buf_get_name(bufnr)
	if file ~= '' and #buf_hunks(bufnr) > 0 then
		vim.b[bufnr].conflict_names = M.branch_names(vim.fs.dirname(file))
	end
	if refresh(bufnr) == 0 or vim.b[bufnr].conflict_attached then
		return
	end
	vim.b[bufnr].conflict_attached = true
	map_click(bufnr)
	vim.api.nvim_create_autocmd({ 'TextChanged', 'TextChangedI' }, {
		group = group,
		buffer = bufnr,
		callback = function()
			refresh(bufnr)
		end,
	})
end

---@param dir string
---@return string? root, string[] files 競合が残っているファイルの絶対パス
local function unmerged_files(dir)
	local root = vim.system({ 'git', '-C', dir, 'rev-parse', '--show-toplevel' }, { text = true }):wait()
	if root.code ~= 0 then
		return nil, {}
	end
	local top = vim.trim(root.stdout)
	local r = vim.system({ 'git', '-C', top, 'diff', '--name-only', '--diff-filter=U' }, { text = true }):wait()
	local files = {}
	for _, f in ipairs(vim.split(r.stdout or '', '\n', { trimempty = true })) do
		table.insert(files, vim.fs.joinpath(top, f))
	end
	return top, files
end

--- リポジトリ中の競合を quickfix に並べる。開いていないファイルはディスクの内容から探す
M.quickfix = function()
	local root, files = unmerged_files(vim.fn.getcwd())
	if not root then
		vim.notify('conflict: git リポジトリではありません', vim.log.levels.WARN)
		return
	end
	local items = {}
	for _, file in ipairs(files) do
		local bufnr = vim.fn.bufnr(file)
		local lines = bufnr ~= -1 and vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
			or (vim.uv.fs_stat(file) and vim.fn.readfile(file) or {})
		for _, h in ipairs(M.parse(lines)) do
			table.insert(items, { filename = file, lnum = h.start, text = lines[h.start] })
		end
	end
	if #items == 0 then
		vim.notify('conflict: 競合はありません')
		return
	end
	vim.fn.setqflist({}, ' ', { title = 'Conflicts', items = items })
	vim.cmd.copen()
end

--- a に b を ratio の割合で混ぜた色
---@param a integer
---@param b integer
---@param ratio number
---@return integer
local function blend(a, b, ratio)
	local c = 0
	for shift = 16, 0, -8 do
		local x, y = bit.band(bit.rshift(a, shift), 0xff), bit.band(bit.rshift(b, shift), 0xff)
		c = bit.bor(c, bit.lshift(math.floor(x + (y - x) * ratio + 0.5), shift))
	end
	return c
end

---@return integer
local function normal_bg()
	local normal = vim.api.nvim_get_hl(0, { name = 'Normal', link = false })
	return normal.bg or (vim.o.background == 'dark' and 0x000000 or 0xffffff)
end

-- 配色の Diff* は背景色を持たないことがあり、3 つを見分けられるとは限らないので、色相を自前で決める
local hues = { ConflictOurs = 0x2ea043, ConflictTheirs = 0x388bfd, ConflictBase = 0xd29922 }

--- ours / theirs / base の背景色を、今の配色の背景に馴染む濃さで作る。
--- リンクを挟むのは、ConflictOurs などを利用者が上書きしても、配色の変更時に消さないため
local function define_sides()
	for name, hue in pairs(hues) do
		vim.api.nvim_set_hl(0, name .. 'Default', { bg = blend(normal_bg(), hue, 0.35) })
		vim.api.nvim_set_hl(0, name, { link = name .. 'Default', default = true })
	end
end

--- mergetool の LOCAL / BASE / REMOTE の画面の背景を、ours / base / theirs の色を薄く混ぜた色にする。
--- そのままの差分色だと全面が塗られて文字や差分が読みにくいため
local function define_tints()
	local base = normal_bg()
	local sources = {
		ConflictLocalNormal = 'ConflictOurs',
		ConflictBaseNormal = 'ConflictBase',
		ConflictRemoteNormal = 'ConflictTheirs',
	}
	for name, from in pairs(sources) do
		local hl = vim.api.nvim_get_hl(0, { name = from, link = false })
		if hl.bg then
			vim.api.nvim_set_hl(0, name, { bg = blend(base, hl.bg, 0.3) })
		else
			vim.api.nvim_set_hl(0, name, { link = 'Normal' })
		end
	end
end

-- git mergetool は <名前>_LOCAL_<pid>.<拡張子> のような名前の一時ファイルを渡してくる
local tints = {
	{ pattern = '_LOCAL_%d+', group = 'ConflictLocalNormal' },
	{ pattern = '_BASE_%d+', group = 'ConflictBaseNormal' },
	{ pattern = '_REMOTE_%d+', group = 'ConflictRemoteNormal' },
}

---@param win integer
local function tint(win)
	local name = vim.fs.basename(vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win)))
	for _, t in ipairs(tints) do
		if name:find(t.pattern) then
			vim.wo[win].winhighlight = ('Normal:%s,NormalNC:%s'):format(t.group, t.group)
			return
		end
	end
end

---@class conflict.Change
---@field lnum integer MERGED の行
---@field last? integer 末尾の行。削除のときは無い
---@field side 'LOCAL'|'REMOTE'|'CONFLICT'
---@field text string

---@param lines string[]
---@return string
local function join(lines)
	return #lines == 0 and '' or table.concat(lines, '\n') .. '\n'
end

--- MERGED の変更を、どちらの側から入ったものかを付けて行順に並べる。
--- LOCAL と違う部分は REMOTE から、REMOTE と違う部分は LOCAL から入ったとみなせる。
--- 競合はどちらとも違うので、マーカーの範囲は CONFLICT としてまとめる
---@param local_lines string[]
---@param remote_lines string[]
---@param merged string[]
---@return conflict.Change[]
M.changes = function(local_lines, remote_lines, merged)
	local hunks = M.parse(merged)
	local items = {}
	for _, h in ipairs(hunks) do
		table.insert(items, { lnum = h.start, last = h.finish, side = 'CONFLICT', text = merged[h.start] })
	end
	for side, other in pairs({ REMOTE = local_lines, LOCAL = remote_lines }) do
		local diffs = vim.diff(join(other), join(merged), { result_type = 'indices' }) --[[@as integer[][] ]]
		for _, d in ipairs(diffs) do
			local _, count_a, start_b, count_b = unpack(d)
			-- 削除だと start_b は消えた位置の直前の行を指すので、その次の行に置く
			local lnum = count_b == 0 and math.min(start_b + 1, math.max(#merged, 1)) or start_b
			local last = lnum + math.max(count_b, 1) - 1
			local in_conflict = vim.iter(hunks):any(function(h)
				return h.start <= last and lnum <= h.finish
			end)
			if not in_conflict then
				local text = count_b == 0 and ('%d 行削除'):format(count_a) or merged[lnum]
				table.insert(items, { lnum = lnum, last = count_b > 0 and last or nil, side = side, text = text })
			end
		end
	end
	table.sort(items, function(a, b)
		return a.lnum < b.lnum or (a.lnum == b.lnum and a.side < b.side)
	end)
	return items
end

--- 今のタブから mergetool の LOCAL / REMOTE / MERGED のウィンドウを探す。
--- MERGED は LOCAL の名前から _LOCAL_<pid> を除いた名前のファイル
---@return { LOCAL: integer, REMOTE: integer, MERGED: integer }?
local function mergetool_wins()
	local wins, names = {}, {}
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		local name = vim.fs.basename(vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win)))
		names[name] = win
		for _, side in ipairs({ 'LOCAL', 'REMOTE' }) do
			if name:find('_' .. side .. '_%d+') then
				wins[side] = win
				wins.merged_name = name:gsub('_' .. side .. '_%d+', '')
			end
		end
	end
	wins.MERGED = wins.merged_name and names[wins.merged_name]
	if wins.LOCAL and wins.REMOTE and wins.MERGED then
		return { LOCAL = wins.LOCAL, REMOTE = wins.REMOTE, MERGED = wins.MERGED }
	end
end

---@param win integer
---@return string[]
local function win_lines(win)
	return vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(win), 0, -1, false)
end

local merged_ns = vim.api.nvim_create_namespace('conflict_merged')

--- MERGED の競合していない行を、入ってきた側の色で塗る。
--- 手で書き換えた行はどちらの内容でもないので塗らない
---@param wins { LOCAL: integer, REMOTE: integer, MERGED: integer }
local function color_merged(wins)
	local bufnr = vim.api.nvim_win_get_buf(wins.MERGED)
	vim.api.nvim_buf_clear_namespace(bufnr, merged_ns, 0, -1)
	local sides = {}
	for _, c in ipairs(M.changes(win_lines(wins.LOCAL), win_lines(wins.REMOTE), win_lines(wins.MERGED))) do
		if c.side ~= 'CONFLICT' and c.last then
			for lnum = c.lnum, c.last do
				sides[lnum] = sides[lnum] and 'EDITED' or c.side
			end
		end
	end
	local groups = { LOCAL = 'ConflictOurs', REMOTE = 'ConflictTheirs' }
	for lnum, side in pairs(sides) do
		if groups[side] then
			hl_lines(bufnr, lnum, lnum, groups[side], merged_ns)
		end
	end
end

--- MERGED をどの側の行かで色分けする
---@param wins { LOCAL: integer, REMOTE: integer, MERGED: integer }
local function setup_merged(wins)
	-- 差分の色は extmark より優先されるので、このウィンドウでだけ消す
	vim.wo[wins.MERGED].winhighlight = vim.iter({ 'DiffAdd', 'DiffChange', 'DiffText', 'DiffTextAdd' })
		:map(function(name) return name .. ':ConflictNoDiff' end)
		:join(',')
	color_merged(wins)
	vim.api.nvim_create_autocmd({ 'TextChanged', 'TextChangedI', 'BufReadPost' }, {
		group = group,
		buffer = vim.api.nvim_win_get_buf(wins.MERGED),
		callback = function()
			local current = mergetool_wins()
			if current then
				color_merged(current)
			end
		end,
	})
end

--- mergetool の MERGED の変更を、MERGED ウィンドウの location list に並べる
---@param opts? { open?: boolean }
M.loclist = function(opts)
	local wins = mergetool_wins()
	if not wins then
		vim.notify('conflict: mergetool の画面ではありません', vim.log.levels.WARN)
		return
	end
	local bufnr = vim.api.nvim_win_get_buf(wins.MERGED)
	local items = vim.tbl_map(function(c)
		return { bufnr = bufnr, lnum = c.lnum, text = ('[%s] %s'):format(c.side, c.text) }
	end, M.changes(win_lines(wins.LOCAL), win_lines(wins.REMOTE), win_lines(wins.MERGED)))
	vim.fn.setloclist(wins.MERGED, {}, ' ', { title = 'Merged changes', items = items })
	if opts and opts.open then
		local cur = vim.api.nvim_get_current_win()
		vim.api.nvim_win_call(wins.MERGED, function()
			vim.cmd.lopen()
		end)
		vim.api.nvim_set_current_win(cur)
	end
end

--- カーソル位置の競合をどう解消するかを、ブランチ名の付いたメニューから選ぶ
M.menu = function()
	local hunks, lines = buf_hunks(0)
	local h = M.find(hunks, vim.fn.line('.'))
	if not h then
		vim.notify('conflict: カーソル位置に競合がありません', vim.log.levels.WARN)
		return
	end
	local names = vim.b.conflict_names or {}
	local labels = {
		ours = side_label('ours', lines[h.start], names):sub(2, -2),
		theirs = side_label('theirs', lines[h.finish], names):sub(2, -2),
		both = 'both: ours, theirs の順に両方残す',
		base = 'base: 変更前に戻す',
		none = 'none: どちらも消す',
	}
	vim.ui.select(choices_of(h), {
		prompt = 'どれを残す?',
		format_item = function(choice)
			return labels[choice]
		end,
	}, function(choice)
		if choice then
			M.resolve(choice)
		end
	end)
end

--- :Conflict のサブコマンド
---@type table<string, fun()>
M.commands = {
	next = function() M.jump(1) end,
	prev = function() M.jump(-1) end,
	list = M.quickfix,
	merged = function() M.loclist({ open = true }) end,
}
for _, choice in ipairs({ 'ours', 'theirs', 'both', 'base', 'none' }) do
	M.commands[choice] = function() M.resolve(choice) end
end

M.setup = function()
	local function link(name, to)
		vim.api.nvim_set_hl(0, name, { link = to, default = true })
	end
	link('ConflictMarker', 'DiffText')
	link('ConflictLabel', 'Comment')
	link('ConflictButton', 'PmenuSel')

	vim.api.nvim_create_autocmd({ 'BufReadPost', 'FileChangedShellPost' }, {
		group = group,
		callback = function(ev)
			attach(ev.buf)
		end,
	})
	local function define_colors()
		define_sides()
		define_tints()
	end
	define_colors()
	vim.api.nvim_create_autocmd('ColorScheme', { group = group, callback = define_colors })
	vim.api.nvim_create_autocmd('BufWinEnter', {
		group = group,
		callback = function()
			tint(vim.api.nvim_get_current_win())
		end,
	})

	-- -c で画面を並べ終えた後に発火するので、MERGED の下に横幅いっぱいで開く
	vim.api.nvim_create_autocmd('VimEnter', {
		group = group,
		callback = function()
			local wins = mergetool_wins()
			if wins then
				-- 上段の LOCAL などは一時ファイルなので、解消後も含めて診断を出さない
				in_mergetool = true
				vim.diagnostic.enable(false)
				setup_merged(wins)
				M.loclist({ open = true })
			end
		end,
	})
	-- 解消が進むと行がずれるので、保存のたびに並べ直す
	vim.api.nvim_create_autocmd('BufWritePost', {
		group = group,
		callback = function()
			if mergetool_wins() then
				M.loclist()
			end
		end,
	})
	-- セッション復元などで setup より前に読み込まれていたバッファも拾う
	for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
		if vim.api.nvim_buf_is_loaded(bufnr) then
			attach(bufnr)
		end
	end

	vim.api.nvim_create_user_command('Conflict', function(opts)
		local run = opts.args == '' and M.menu or M.commands[opts.args]
		if not run then
			vim.notify('conflict: 不明なサブコマンドです: ' .. opts.args, vim.log.levels.ERROR)
			return
		end
		run()
	end, {
		nargs = '?',
		complete = function(lead)
			return vim.tbl_filter(function(name)
				return vim.startswith(name, lead)
			end, vim.fn.sort(vim.tbl_keys(M.commands)))
		end,
		desc = '競合を解消する。引数が無ければメニューを開く',
	})
end

return M
