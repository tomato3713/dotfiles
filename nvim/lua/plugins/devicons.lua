-- nvim-web-devicons の代替自前実装
-- 拡張子やファイル名からカラー付き Nerd Font アイコンを返す

local M = {}

---@class my.devicons.Entry
---@field icon string
---@field hl string

---@type table<string, my.devicons.Entry>
local icons = {
	-- 設定・メタファイル
	['.gitattributes'] = { icon = '', hl = 'DevIconGit' },
	['.gitconfig'] = { icon = '', hl = 'DevIconGit' },
	['.gitignore'] = { icon = '', hl = 'DevIconGit' },
	['.gitlab-ci.yml'] = { icon = '', hl = 'DevIconGitlab' },
	['.editorconfig'] = { icon = '', hl = 'DevIconConf' },
	['.env'] = { icon = '', hl = 'DevIconEnv' },
	['.envrc'] = { icon = '', hl = 'DevIconEnv' },
	['.dockerignore'] = { icon = '', hl = 'DevIconDocker' },
	['docker-compose.yml'] = { icon = '', hl = 'DevIconDocker' },
	['docker-compose.yaml'] = { icon = '', hl = 'DevIconDocker' },
	['Dockerfile'] = { icon = '', hl = 'DevIconDocker' },
	['Makefile'] = { icon = '', hl = 'DevIconMakefile' },
	['README.md'] = { icon = '', hl = 'DevIconReadme' },
	['README'] = { icon = '', hl = 'DevIconReadme' },
	['LICENSE'] = { icon = '', hl = 'DevIconLicense' },
	['package.json'] = { icon = '', hl = 'DevIconNpm' },
	['package-lock.json'] = { icon = '', hl = 'DevIconNpm' },
	['yarn.lock'] = { icon = '', hl = 'DevIconNpm' },
	['pnpm-lock.yaml'] = { icon = '', hl = 'DevIconNpm' },
	['tsconfig.json'] = { icon = '', hl = 'DevIconTs' },
	['jsconfig.json'] = { icon = '', hl = 'DevIconJs' },
	['.eslintrc'] = { icon = '', hl = 'DevIconEslint' },
	['.prettierrc'] = { icon = '', hl = 'DevIconPrettier' },

	-- プログラミング言語
	c = { icon = '', hl = 'DevIconC' },
	h = { icon = '', hl = 'DevIconH' },
	cpp = { icon = '', hl = 'DevIconCpp' },
	hpp = { icon = '', hl = 'DevIconCpp' },
	cs = { icon = '󰌛', hl = 'DevIconCs' },
	css = { icon = '', hl = 'DevIconCss' },
	scss = { icon = '', hl = 'DevIconScss' },
	sass = { icon = '', hl = 'DevIconScss' },
	dart = { icon = '', hl = 'DevIconDart' },
	elm = { icon = '', hl = 'DevIconElm' },
	erl = { icon = '', hl = 'DevIconErlang' },
	go = { icon = '', hl = 'DevIconGo' },
	hs = { icon = '', hl = 'DevIconHaskell' },
	html = { icon = '', hl = 'DevIconHtml' },
	java = { icon = '', hl = 'DevIconJava' },
	js = { icon = '', hl = 'DevIconJs' },
	jsx = { icon = '', hl = 'DevIconJsx' },
	ts = { icon = '', hl = 'DevIconTs' },
	tsx = { icon = '', hl = 'DevIconTsx' },
	kotlin = { icon = '', hl = 'DevIconKotlin' },
	kt = { icon = '', hl = 'DevIconKotlin' },
	lua = { icon = '', hl = 'DevIconLua' },
	md = { icon = '', hl = 'DevIconMd' },
	markdown = { icon = '', hl = 'DevIconMd' },
	ml = { icon = '', hl = 'DevIconMl' },
	php = { icon = '', hl = 'DevIconPhp' },
	pl = { icon = '', hl = 'DevIconPerl' },
	pm = { icon = '', hl = 'DevIconPerl' },
	py = { icon = '', hl = 'DevIconPython' },
	rb = { icon = '', hl = 'DevIconRuby' },
	rs = { icon = '', hl = 'DevIconRust' },
	scala = { icon = '', hl = 'DevIconScala' },
	sh = { icon = '', hl = 'DevIconShell' },
	bash = { icon = '', hl = 'DevIconShell' },
	zsh = { icon = '', hl = 'DevIconShell' },
	fish = { icon = '', hl = 'DevIconShell' },
	swift = { icon = '', hl = 'DevIconSwift' },
	vim = { icon = '', hl = 'DevIconVim' },

	-- データ・設定形式
	csv = { icon = '', hl = 'DevIconCsv' },
	yaml = { icon = '', hl = 'DevIconYaml' },
	yml = { icon = '', hl = 'DevIconYaml' },
	toml = { icon = '', hl = 'DevIconToml' },
	json = { icon = '', hl = 'DevIconJson' },
	xml = { icon = '󰗀', hl = 'DevIconXml' },
	sql = { icon = '', hl = 'DevIconSql' },

	-- ドキュメント
	txt = { icon = '', hl = 'DevIconTxt' },
	rtf = { icon = '', hl = 'DevIconTxt' },
	pdf = { icon = '', hl = 'DevIconPdf' },
	doc = { icon = '', hl = 'DevIconDoc' },
	docx = { icon = '', hl = 'DevIconDoc' },
	xls = { icon = '', hl = 'DevIconXls' },
	xlsx = { icon = '', hl = 'DevIconXls' },
	ppt = { icon = '', hl = 'DevIconPpt' },
	pptx = { icon = '', hl = 'DevIconPpt' },

	-- 画像
	bmp = { icon = '', hl = 'DevIconImage' },
	gif = { icon = '', hl = 'DevIconImage' },
	ico = { icon = '', hl = 'DevIconImage' },
	jpg = { icon = '', hl = 'DevIconImage' },
	jpeg = { icon = '', hl = 'DevIconImage' },
	png = { icon = '', hl = 'DevIconImage' },
	psd = { icon = '', hl = 'DevIconImage' },
	svg = { icon = '󰜡', hl = 'DevIconSvg' },
	webp = { icon = '', hl = 'DevIconImage' },

	-- アーカイブ
	['7z'] = { icon = '', hl = 'DevIconArchive' },
	bz2 = { icon = '', hl = 'DevIconArchive' },
	gz = { icon = '', hl = 'DevIconArchive' },
	rar = { icon = '', hl = 'DevIconArchive' },
	tar = { icon = '', hl = 'DevIconArchive' },
	txz = { icon = '', hl = 'DevIconArchive' },
	xz = { icon = '', hl = 'DevIconArchive' },
	zip = { icon = '', hl = 'DevIconArchive' },
}

---@type table<string, vim.api.keyset.highlight>
local colors = {
	DevIconDefault = { fg = '#6d8086' },
	DevIconGit = { fg = '#f54d27' },
	DevIconGitlab = { fg = '#fc6d26' },
	DevIconConf = { fg = '#6d8086' },
	DevIconEnv = { fg = '#faf743' },
	DevIconDocker = { fg = '#2496ed' },
	DevIconMakefile = { fg = '#6d8086' },
	DevIconReadme = { fg = '#42a5f5' },
	DevIconLicense = { fg = '#d0bf41' },
	DevIconNpm = { fg = '#e8274b' },
	DevIconEslint = { fg = '#4b32c3' },
	DevIconPrettier = { fg = '#ea5e5e' },
	DevIconC = { fg = '#599eff' },
	DevIconH = { fg = '#a074c4' },
	DevIconCpp = { fg = '#f34b7d' },
	DevIconCs = { fg = '#596706' },
	DevIconCss = { fg = '#42a5f5' },
	DevIconScss = { fg = '#f55385' },
	DevIconDart = { fg = '#03589c' },
	DevIconElm = { fg = '#1293d8' },
	DevIconErlang = { fg = '#b83998' },
	DevIconGo = { fg = '#00add8' },
	DevIconHaskell = { fg = '#a074c4' },
	DevIconHtml = { fg = '#e44d26' },
	DevIconJava = { fg = '#cc3e44' },
	DevIconJs = { fg = '#f1f005' },
	DevIconJsx = { fg = '#20c2e3' },
	DevIconTs = { fg = '#519aba' },
	DevIconTsx = { fg = '#1354bf' },
	DevIconKotlin = { fg = '#7f52ff' },
	DevIconLua = { fg = '#51a0cf' },
	DevIconMd = { fg = '#ffffff' },
	DevIconMl = { fg = '#e37933' },
	DevIconPhp = { fg = '#8892bf' },
	DevIconPerl = { fg = '#0298c3' },
	DevIconPython = { fg = '#ffbc03' },
	DevIconRuby = { fg = '#701516' },
	DevIconRust = { fg = '#dea584' },
	DevIconScala = { fg = '#cc3e44' },
	DevIconShell = { fg = '#89e051' },
	DevIconSwift = { fg = '#f05138' },
	DevIconVim = { fg = '#019833' },
	DevIconCsv = { fg = '#89e051' },
	DevIconYaml = { fg = '#6d8086' },
	DevIconToml = { fg = '#9c4221' },
	DevIconJson = { fg = '#cbcb41' },
	DevIconXml = { fg = '#e37933' },
	DevIconSql = { fg = '#dad8d8' },
	DevIconTxt = { fg = '#89e051' },
	DevIconPdf = { fg = '#b30b00' },
	DevIconDoc = { fg = '#185abd' },
	DevIconXls = { fg = '#207245' },
	DevIconPpt = { fg = '#cb4a32' },
	DevIconImage = { fg = '#a074c4' },
	DevIconSvg = { fg = '#ffb13b' },
	DevIconArchive = { fg = '#eca517' },
}

--- ハイライトグループを定義する
function M.setup_highlights()
	for hl, opts in pairs(colors) do
		vim.api.nvim_set_hl(0, hl, opts)
	end
end

--- ファイル名からアイコンを取得する
---@param name string
---@param ext? string
---@param opts? table
---@return string icon
---@return string|nil hl
function M.get_icon(name, ext, opts)
	local entry = icons[name]
	if entry then
		return entry.icon, entry.hl
	end
	ext = ext or name:match('%.([^.]+)$') or ''
	entry = icons[ext:lower()]
	if entry then
		return entry.icon, entry.hl
	end
	return '', 'DevIconDefault'
end

--- ファイルタイプからアイコンを取得する
---@param ft string
---@param opts? table
---@return string icon
---@return string|nil hl
function M.get_icon_by_filetype(ft, opts)
	local entry = icons[ft]
	if entry then
		return entry.icon, entry.hl
	end
	return '', 'DevIconDefault'
end

--- 設定済みアイコンテーブルを返す（テスト用）
---@return table<string, my.devicons.Entry>
function M.get_icons()
	return vim.deepcopy(icons)
end

-- 初回ロード時とカラースキーム変更時にハイライトを設定
M.setup_highlights()
vim.api.nvim_create_autocmd('ColorScheme', {
	callback = function()
		M.setup_highlights()
	end,
})

return M
