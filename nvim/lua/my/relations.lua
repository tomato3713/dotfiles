-- 実装・テスト・stories など、対になるファイルへ移動する (other.nvim 相当)
-- 同じディレクトリで拡張子だけが違うファイルを対とみなし、それで拾えない組み合わせだけを mapping で補う

---@class relations.Mapping
---@field pattern string 絶対パスに当てる Lua パターン
---@field target string キャプチャを %1 などで参照できる移動先のパス
---@field context string 候補が複数あるときに見分けるためのラベル

---@class relations.Candidate
---@field file string
---@field context string

local M = {}

---@type relations.Mapping[]
local mappings = {}

--- ファイル名を最初の . で幹と拡張子に分ける
--- 最後の . で分けると Foo.tsx と Foo.stories.tsx の幹が食い違い、対にならないため
---@param name string
---@return string stem, string ext
function M.split_name(name)
	-- .eslintrc.js のような隠しファイルは、先頭の . を幹に含めて扱う
	local dot, rest = name:match('^(%.?)(.*)$')
	local stem, ext = rest:match('^([^.]+)%.(.+)$')
	if not stem then
		return name, ''
	end
	return dot .. stem, ext
end

--- 同じディレクトリにある、幹が同じで拡張子だけが違うファイル
---@param path string
---@return relations.Candidate[]
local function siblings(path)
	local dir = vim.fs.dirname(path)
	local stem = M.split_name(vim.fs.basename(path))
	local result = {}
	for name, type in vim.fs.dir(dir) do
		local s, ext = M.split_name(name)
		if s == stem and (type == 'file' or type == 'link') then
			result[#result + 1] = { file = vim.fs.joinpath(dir, name), context = ext ~= '' and ext or name }
		end
	end
	table.sort(result, function(a, b)
		return a.file < b.file
	end)
	return result
end

--- mapping で求めた移動先と、拡張子違いのファイルを合わせた候補。存在しないファイルと自分自身は除く
---@param path string
---@param maps relations.Mapping[]
---@return relations.Candidate[]
function M.candidates(path, maps)
	if path == '' then
		return {}
	end
	local result, seen = {}, { [path] = true }
	local function add(c)
		if not seen[c.file] and vim.uv.fs_stat(c.file) then
			seen[c.file] = true
			result[#result + 1] = c
		end
	end
	-- 拡張子では対にならない組み合わせ (Go の _test.go など) を補うのが mapping なので、明示した方を先に並べる
	for _, m in ipairs(maps) do
		if path:match(m.pattern) then
			add({ file = (path:gsub(m.pattern, m.target, 1)), context = m.context })
		end
	end
	for _, c in ipairs(siblings(path)) do
		add(c)
	end
	return result
end

---@param s string
---@return string
local function rg_escape(s)
	return (s:gsub('[\\.+*?()|%[%]{}^$#&~-]', '\\%0'))
end

local js_exts = { ts = true, tsx = true, js = true, jsx = true, mjs = true, cjs = true }

--- path を参照している箇所を探す rg の正規表現。言語ごとに、参照するときの書き方に合わせる
---@param path string
---@return string
function M.reference_pattern(path)
	-- Perl は lib/ からのパスをパッケージ名にして参照する。Foo::Bar で Foo::Bar::Baz や X::Foo::Bar を拾わないよう前後を区切る
	local module = path:match('.*/lib/(.+)%.pm$')
	if module then
		return '(?:^|[^:\\w])' .. rg_escape((module:gsub('/', '::'))) .. '(?:[^:\\w]|$)'
	end

	local name = vim.fs.basename(path)
	local base, ext = name:match('^(.+)%.([^.]+)$')
	if base and js_exts[ext] then
		-- import では拡張子を省くことが多い。index はディレクトリ名で参照される
		local targets = { rg_escape(base) }
		if base == 'index' then
			local dir = rg_escape(vim.fs.basename(vim.fs.dirname(path)))
			targets = { dir, dir .. '/index' }
		end
		-- コメント中の ../path/to/Foo.ts も拾うため、引用符ではなく前後の区切りで判定する。
		-- 末尾に . を 1 つ許すのは文末の句点のため。続けて英字が来れば Foo.stories のような別ファイルとみなす
		return '/(?:' .. table.concat(targets, '|') .. [=[)(?:\.(?:tsx?|jsx?|mjs|cjs))?\.?(?:[^\w./-]|$)]=]
	end

	return rg_escape(name)
end

--- 今のバッファと対になるファイルを開く。複数あれば選ばせる
function M.open()
	local path = vim.fs.normalize(vim.api.nvim_buf_get_name(0))
	local cands = M.candidates(path, mappings)
	if #cands == 0 then
		vim.notify('relations: 対になるファイルが見つからない', vim.log.levels.WARN)
		return
	end
	if #cands == 1 then
		vim.cmd.edit(vim.fn.fnameescape(cands[1].file))
		return
	end
	vim.ui.select(cands, {
		prompt = 'Relations',
		format_item = function(c)
			return string.format('%s: %s', c.context, vim.fn.fnamemodify(c.file, ':~:.'))
		end,
	}, function(c)
		if c then
			vim.cmd.edit(vim.fn.fnameescape(c.file))
		end
	end)
end

---@param maps? relations.Mapping[]
function M.setup(maps)
	mappings = maps or {}
	vim.api.nvim_create_user_command('Relations', M.open, { desc = '対になるファイルを開く' })
end

return M
