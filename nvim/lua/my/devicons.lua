-- nvim-web-devicons の代替自前実装
-- 拡張子やファイル名から Nerd Font アイコンを返す

local M = {}

---@type table<string, string>
local icons = {
	-- 設定・メタファイル
	['.gitattributes'] = '',
	['.gitconfig'] = '',
	['.gitignore'] = '',
	['.gitlab-ci.yml'] = '',
	['.editorconfig'] = '',
	['.env'] = '',
	['.envrc'] = '',
	['.dockerignore'] = '',
	['docker-compose.yml'] = '',
	['docker-compose.yaml'] = '',
	['Dockerfile'] = '',
	['Makefile'] = '',
	['README.md'] = '',
	['README'] = '',
	['LICENSE'] = '',
	['package.json'] = '',
	['package-lock.json'] = '',
	['yarn.lock'] = '',
	['pnpm-lock.yaml'] = '',
	['tsconfig.json'] = '',
	['jsconfig.json'] = '',
	['.eslintrc'] = '',
	['.prettierrc'] = '',

	-- プログラミング言語
	c = '',
	h = '',
	cpp = '',
	hpp = '',
	cs = '󰌛',
	css = '',
	scss = '',
	sass = '',
	dart = '',
	elm = '',
	erl = '',
	go = '',
	hs = '',
	html = '',
	java = '',
	js = '',
	jsx = '',
	ts = '',
	tsx = '',
	kotlin = '',
	kt = '',
	lua = '',
	md = '',
	markdown = '',
	ml = '',
	php = '',
	pl = '',
	pm = '',
	py = '',
	rb = '',
	rs = '',
	scala = '',
	sh = '',
	bash = '',
	zsh = '',
	fish = '',
	swift = '',
	vim = '',

	-- データ・設定形式
	csv = '',
	yaml = '',
	yml = '',
	toml = '',
	json = '',
	xml = '󰗀',
	sql = '',

	-- ドキュメント
	txt = '',
	rtf = '',
	pdf = '',
	doc = '',
	docx = '',
	xls = '',
	xlsx = '',
	ppt = '',
	pptx = '',

	-- 画像
	bmp = '',
	gif = '',
	ico = '',
	jpg = '',
	jpeg = '',
	png = '',
	psd = '',
	svg = '󰜡',
	webp = '',

	-- アーカイブ
	['7z'] = '',
	bz2 = '',
	gz = '',
	rar = '',
	tar = '',
	txz = '',
	xz = '',
	zip = '',
}

--- ファイル名からアイコンを取得する
---@param name string
---@param ext? string
---@param opts? table
---@return string icon
---@return nil hl
function M.get_icon(name, ext, opts)
	local icon = icons[name]
	if icon then
		return icon, nil
	end
	ext = ext or name:match('%.([^.]+)$') or ''
	return icons[ext:lower()] or '', nil
end

--- ファイルタイプからアイコンを取得する
---@param ft string
---@param opts? table
---@return string icon
---@return nil hl
function M.get_icon_by_filetype(ft, opts)
	return icons[ft] or '', nil
end

--- 設定済みアイコンテーブルを返す（テスト用）
---@return table<string, string>
function M.get_icons()
	return vim.deepcopy(icons)
end

return M
