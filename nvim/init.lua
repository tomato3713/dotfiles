local utils = require('utils')

utils.clear_vimrc_autocmd()

-- g? でコマンドを選択する
_G.favoriteList = {}
table.insert(_G.favoriteList, 'HakoStatus')
table.insert(_G.favoriteList, 'TodoQuickFix')
table.insert(_G.favoriteList, 'TodoLocList')

vim.keymap.set({ 'n', 'x' }, 'g?', function() require('plugins.selector')(_G.favoriteList, vim.fn.execute) end)

require('rc.cmd').setup()

-- set keymap
require('rc.keymap').global_mapping()
require('rc.keymap').filetype_mapping()

vim.g.loaded_vimball = 1
vim.g.loaded_vimballPlugin = 1

-- encoding setting
vim.o.fileencoding = 'utf-8'                         -- 書き込み時UTF-8出力
vim.opt.fileencodings = { 'utf-8', 'cp932', 'sjis' } -- 読み込み時UTF-8, CP932, Shift_JISの順で自動判別
vim.opt.fileformats = { 'unix', 'dos', 'mac' }

-- view
vim.opt.cmdheight = 0
-- cmdheight=0 でも "Press ENTER" で止まらないよう、本体の新しいメッセージ・コマンドライン UI を使う。
-- メッセージはコマンドラインではなく右下に一定時間出す。:ls や :map などの一覧は右下に収まらないため pager で開く
require('vim._core.ui2').enable({
	msg = {
		target = 'msg',
		targets = { list_cmd = 'pager' },
	},
})
vim.opt.number = true
vim.o.pumblend = 10
vim.o.pumborder = 'rounded'
-- hover や diagnostic などの float の枠線を個別に指定せず、ここでまとめて決める
vim.o.winborder = 'single'
vim.o.termguicolors = true
vim.o.showmode = false
vim.o.signcolumn = 'yes'
vim.o.laststatus = 3
vim.opt.cursorline = true
vim.opt.completeopt = { 'menu', 'menuone', 'noselect', 'fuzzy', 'popup' }
vim.o.list = true
vim.opt.listchars = {
	tab = '| ',
	trail = '·',
	eol = '↲',
	extends = '»',
	precedes = '←',
	nbsp = '␣',
}
vim.go.tabline = [[%!v:lua.require('plugins.tab').tabLineUpdate()]]
utils.nvim_create_autocmd({ 'ColorScheme' }, {
	callback = function()
		vim.api.nvim_set_hl(0, "TabLineSel", { fg = 'White', bg = 'Green' })
	end,
	desc = 'set selected tab highlight',
})

-- editor setting
vim.o.smartindent = true -- スマートインデントを行う

vim.o.mousemoveevent = true

-- temporary file setting
vim.opt.undofile = true
vim.opt.undodir = vim.fn.stdpath('cache') .. '/undo'
vim.opt.swapfile = false
vim.opt.backup = false

-- search
vim.o.ignorecase = true
vim.opt.wrapscan = false -- no loop when search word

-- cmdline 補完は nvim-cmp を使わず標準の wildmenu を入力に合わせて自動表示する
vim.o.wildmenu = true
vim.o.wildmode = 'noselect:lastused,full'
vim.o.wildoptions = 'pum,fuzzy'
vim.api.nvim_create_autocmd('CmdlineChanged', {
	pattern = { ':', '/', '?' },
	callback = function()
		vim.fn.wildtrigger()
	end,
	desc = 'cmdline autocompletion',
})
vim.opt.wildignore = {
	'*.o',
	'*.obj',
	'*.class',
	'*.exe',
	'*.jpg',
	'*.png',
	'*.jar',
	'*.apk',
	'*.pdf',
	'*.aux',
	'*.xlsx',
	'*.pptx',
	'*.docs',
}

-- terminal mode
local sysname = vim.uv.os_uname().sysname
if sysname == 'Windows_NT' then
	vim.o.shell = 'nyagos'
	vim.o.shcf = '-c'
elseif sysname == 'Darwin' then
	vim.o.shell = 'zsh'
end

utils.nvim_create_autocmd({ 'BufEnter' }, {
	callback = require('fn').none_ft_set_txt,
	desc = 'set default filetype as plain text',
})

-- マクロ記録中だと一目で分かるよう colorscheme を変え、終わったら記録前のものに戻す
-- 起動後に一度も colorscheme を設定していないと colors_name は nil なので、
-- 記録終了後に戻せるよう default とみなす
local colors_before_recording
vim.api.nvim_create_autocmd("RecordingEnter", {
	callback = function()
		colors_before_recording = vim.g.colors_name or "default"
		vim.cmd.colorscheme("evening")
	end,
})

vim.api.nvim_create_autocmd("RecordingLeave", {
	callback = function()
		if colors_before_recording then
			vim.cmd.colorscheme(colors_before_recording)
			colors_before_recording = nil
		end
	end,
})

-- 自作プラグインマネージャー hako.nvim を自己管理する。
-- 無ければ先にクローンしてから rtp に載せる (dein と同じブートストラップ)。
-- 管理対象への登録は lua/spec/hako.lua
local hako_dir = vim.fs.joinpath(vim.fn.stdpath('data'), 'hako', 'github.com', 'tomato3713', 'hako.nvim')
if not vim.uv.fs_stat(hako_dir) then
	vim.fn.mkdir(vim.fs.dirname(hako_dir), 'p')
	local res = vim.system({ 'git', 'clone', '--filter=blob:none', 'https://github.com/tomato3713/hako.nvim', hako_dir }):wait()
	if res.code ~= 0 then
		vim.notify('hako.nvim のブートストラップに失敗: ' .. (res.stderr or ''), vim.log.levels.ERROR)
	end
end
vim.opt.rtp:prepend(hako_dir)
require('hako').setup()

-- 設定系は rc/ に集約する。実装本体 plugins.* は各 rc/ から require される
for _, _mod in ipairs({ 'rc.finder', 'rc.dial', 'rc.gitlink', 'rc.mru', 'rc.relations', 'rc.conflict' }) do
  require(_mod)
end

require('plugins.which_key').setup()
require('plugins.which_key').register_group('<leader>g', 'Git')
require('plugins.which_key').register_group('<leader>c', 'Conflict')
