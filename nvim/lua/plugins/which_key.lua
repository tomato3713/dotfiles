-- which-key.nvim の自前実装
-- 登録済み keymap の desc を収集し、プレフィックスに続くキー一覧を float window で表示する
-- <leader> 以外のプレフィックス（g, [, ] など）も自動検出してポップアップできる

---@class which_key.Map
---@field mode string
---@field lhs string
---@field rhs string
---@field desc string
---@field noremap boolean
---@field silent boolean

---@class which_key.Opts
---@field win? table フローティングウィンドウのオプション
---@field auto_detect? boolean リーダー以外のプレフィックスも自動検出する
---@field delay? integer ポップアップを表示するまでの遅延（ms）。nil のとき vim.o.timeoutlen を使う
---@field ignore_prefixes? string[] 自動検出から除外するプレフィックス
--- win.position: "center" | "bottom"

local M = {}

---@type which_key.Opts
local config = {
	win = {
		border = 'single',
		title_pos = 'center',
		position = 'bottom',
	},
	auto_detect = true,
	delay = 200,
	ignore_prefixes = {},
}

---@type table<string, string> プレフィックスごとのグループ名
local groups = {}

---@type which_key.Map[] キャッシュした keymap
local mappings = {}

---@type string|nil キャッシュしたマッピングのモード
local cached_mode = nil

---@type string[] 自動検出したプレフィックス
local auto_prefixes = {}

---@type userdata|nil ポップアップ表示用タイマー
local popup_timer = nil

---@class which_key.State
---@field buf integer|nil
---@field win integer|nil
local state = {
	buf = nil,
	win = nil,
}

--- リーダーキーを lhs 表記で返す
---@return string
local function leader_lhs()
	local leader = vim.g.mapleader or '\\'
	if leader == ' ' then
		return '<Space>'
	end
	return leader
end

--- 実際のリーダー表記を <leader> に正規化する
---@param prefix string
---@return string
local function normalize_prefix(prefix)
	local leader = leader_lhs()
	if leader ~= '' and vim.startswith(prefix, leader) then
		return '<leader>' .. prefix:sub(#leader + 1)
	end
	return prefix
end

--- lhs を見やすい表記に整える
---@param lhs string
---@return string
local function format_lhs(lhs)
	return lhs:gsub('\\', '<Bslash>'):gsub('^ ', '<Space>'):gsub(' $', '<Space>')
end

--- ポップアップタイマーを停止する
local function cancel_popup_timer()
	if popup_timer then
		popup_timer:stop()
		popup_timer:close()
		popup_timer = nil
	end
end

--- 指定プレフィックスのポップアップを遅延表示する
---@param prefix string
local function schedule_popup(prefix)
	cancel_popup_timer()
	local delay = config.delay or vim.o.timeoutlen
	if delay <= 0 then
		return
	end
	popup_timer = (vim.uv or vim.loop).new_timer()
	popup_timer:start(delay, 0, vim.schedule_wrap(function()
		popup_timer = nil
		M.show(prefix)
	end))
end

--- 現在のモードに応じたマッピングを収集する
---@return which_key.Map[]
function M.collect()
	local mode = vim.api.nvim_get_mode().mode
	local short_mode = mode:sub(1, 1)
	local result = {}
	for _, map in ipairs(vim.api.nvim_get_keymap(short_mode)) do
		if map.desc and map.desc ~= '' and map.lhs ~= '' then
			result[#result + 1] = {
				mode = short_mode,
				lhs = normalize_prefix(map.lhs),
				rhs = map.rhs or '',
				desc = map.desc,
				noremap = map.noremap == 1,
				silent = map.silent == 1,
			}
		end
	end
	return result
end

--- 自動検出すべきプレフィックス候補を返す
--- 単体で既存マッピングがあるキーは上書きしないよう除外する
---@return string[]
function M.detect_prefixes()
	local mode = vim.api.nvim_get_mode().mode:sub(1, 1)
	local maps = vim.api.nvim_get_keymap(mode)

	local direct = {}
	for _, map in ipairs(maps) do
		if map.lhs and map.lhs ~= '' then
			direct[normalize_prefix(map.lhs)] = true
		end
	end

	local seen = {}
	local result = {}
	for _, map in ipairs(maps) do
		if map.desc and map.desc ~= '' and map.lhs and #map.lhs > 1 then
			local lhs = normalize_prefix(map.lhs)
			local prefix = lhs:match('^<[^>]+>') or vim.fn.strcharpart(lhs, 0, 1)
			if
				prefix
				and prefix ~= ''
				and prefix ~= '<leader>'
				and not vim.tbl_contains(config.ignore_prefixes or {}, prefix)
				and not direct[prefix]
				and not seen[prefix]
			then
				seen[prefix] = true
				result[#result + 1] = prefix
			end
		end
	end
	table.sort(result)
	return result
end

--- プレフィックスに続くマッピングを返す
---@param prefix string
---@return which_key.Map[]
function M.find(prefix)
	prefix = normalize_prefix(prefix or '')
	local mode = vim.api.nvim_get_mode().mode:sub(1, 1)
	if #mappings == 0 or cached_mode ~= mode then
		mappings = M.collect()
		cached_mode = mode
	end
	local result = {}
	for _, map in ipairs(mappings) do
		if vim.startswith(map.lhs, prefix) then
			result[#result + 1] = map
		end
	end
	table.sort(result, function(a, b)
		return a.lhs < b.lhs
	end)
	return result
end

--- 次の階層のキーと説明のペアを作る
---@param prefix string
---@param maps which_key.Map[]
---@return {key:string, text:string, is_group:boolean}[]
local function build_rows(prefix, maps)
	local seen = {}
	local rows = {}

	for _, map in ipairs(maps) do
		local rest = map.lhs:sub(#prefix + 1)
		-- 連続する特殊キーを 1 単語として扱う
		local key = rest:match('^<[^>]+>') or vim.fn.strcharpart(rest, 0, 1)
		if key == '' then
			key = map.lhs
		end
		local full = normalize_prefix(prefix .. key)
		local suffix = rest:sub(#key + 1)
		local group_name = groups[full]
		local id = key .. (suffix ~= '' and '+group' or '')
		if seen[id] then
			goto continue
		end
		seen[id] = true

		if suffix ~= '' and group_name then
			rows[#rows + 1] = { key = key, text = group_name, is_group = true }
		elseif suffix == '' then
			rows[#rows + 1] = { key = key, text = map.desc, is_group = false }
		else
			-- グループ名が未登録でも子を持てば + で示す
			rows[#rows + 1] = { key = key, text = group_name or '+prefix', is_group = true }
		end
		::continue::
	end

	table.sort(rows, function(a, b)
		return a.key < b.key
	end)
	return rows
end

--- ポップアップを閉じる
function M.close()
	cancel_popup_timer()
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		vim.api.nvim_win_close(state.win, true)
	end
	state.win = nil
	state.buf = nil
end

--- ポップアップを開く
---@param prefix string|nil
function M.show(prefix)
	prefix = normalize_prefix(prefix or '')
	local maps = M.find(prefix)
	if #maps == 0 then
		M.close()
		return
	end

	local rows = build_rows(prefix, maps)
	if #rows == 0 then
		M.close()
		return
	end

	local max_key = 0
	local max_text = 0
	for _, row in ipairs(rows) do
		max_key = math.max(max_key, vim.fn.strdisplaywidth(format_lhs(row.key)))
		max_text = math.max(max_text, vim.fn.strdisplaywidth(row.text))
	end

	local title = groups[prefix] or (prefix == '' and 'Keymaps' or format_lhs(prefix))
	local lines = {}
	lines[#lines + 1] = title

	local width
	if config.win.position == 'bottom' then
		-- 画面下にフル幅、複数列で配置する
		width = vim.o.columns - 2
		local col_padding = 4
		local col_width = max_key + 3 + max_text + col_padding
		local num_cols = math.max(1, math.floor(width / col_width))
		local rows_per_col = math.ceil(#rows / num_cols)

		lines[#lines + 1] = string.rep('─', width)
		for r = 1, rows_per_col do
			local cols = {}
			for c = 0, num_cols - 1 do
				local idx = c * rows_per_col + r
				if idx <= #rows then
					local row = rows[idx]
					local icon = row.is_group and '+' or '→'
					local key = format_lhs(row.key)
					local cell = string.format(
						'%-' .. max_key .. 's %s %-' .. max_text .. 's',
						key,
						icon,
						row.text
					)
					cols[#cols + 1] = cell
				end
			end
			lines[#lines + 1] = table.concat(cols, string.rep(' ', col_padding))
		end
	else
		-- 中央に単列で表示する
		width = max_key + 3 + 20
		lines[#lines + 1] = string.rep('─', width)
		for _, row in ipairs(rows) do
			local icon = row.is_group and '+' or '→'
			local key = format_lhs(row.key)
			lines[#lines + 1] = string.format('%-' .. max_key .. 's %s %s', key, icon, row.text)
		end
	end

	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.bo[buf].modifiable = false
	vim.bo[buf].bufhidden = 'wipe'

	local height = #lines
	local opts = {
		relative = 'editor',
		width = width,
		height = height,
		style = 'minimal',
		border = config.win.border,
		title = ' ' .. title .. ' ',
		title_pos = config.win.title_pos,
	}
	if config.win.position == 'bottom' then
		opts.row = vim.o.lines - height - 2
		opts.col = 0
	else
		opts.row = math.floor((vim.o.lines - height) / 2)
		opts.col = math.floor((vim.o.columns - width) / 2)
	end

	M.close()
	state.buf = buf
	state.win = vim.api.nvim_open_win(buf, false, opts)
	vim.wo[state.win].winhighlight = 'Normal:NormalFloat,FloatBorder:FloatBorder,FloatTitle:Title'
	vim.wo[state.win].wrap = false
end

--- 指定プレフィックスに続く一覧を表示する
---@param prefix string
function M.show_prefix(prefix)
	mappings = M.collect()
	cached_mode = vim.api.nvim_get_mode().mode:sub(1, 1)
	M.show(prefix)
end

--- グループ名を登録する
---@param prefix string
---@param name string
function M.register_group(prefix, name)
	groups[normalize_prefix(prefix)] = name
end

--- 自動検出状態を更新する
function M.refresh()
	mappings = {}
	cached_mode = nil
	if config.auto_detect then
		auto_prefixes = M.detect_prefixes()
	else
		auto_prefixes = {}
	end
end

--- テスト用: 自動検出したプレフィックス一覧を返す
---@return string[]
function M.get_auto_prefixes()
	return vim.deepcopy(auto_prefixes)
end

---@param opts? which_key.Opts
function M.setup(opts)
	config = vim.tbl_extend('force', config, opts or {})

	M.refresh()

	vim.api.nvim_create_user_command('WhichKey', function(cmd_opts)
		M.show_prefix(cmd_opts.args)
	end, { nargs = '?', desc = 'which-key 風キー一覧を表示する' })

	-- リーダー単体の入力で全一覧を表示
	vim.keymap.set({ 'n', 'x' }, '<leader>', function()
		M.show_prefix('<leader>')
	end, { noremap = true, desc = 'Show which-key popup' })

	-- モード変更時・バッファ切り替え時にキャッシュと自動検出状態を更新
	vim.api.nvim_create_autocmd({ 'ModeChanged', 'BufEnter' }, {
		pattern = '*',
		callback = function()
			cancel_popup_timer()
			M.refresh()
		end,
	})

	-- 別のキーを入力したらポップアップを閉じる。
	-- 自動検出が有効ならプレフィックス入力後にタイマーでポップアップを表示する。
	vim.on_key(function(key)
		if state.win then
			M.close()
		else
			cancel_popup_timer()
		end

		if not config.auto_detect or #auto_prefixes == 0 then
			return
		end

		local normalized = vim.fn.keytrans(key)
		if vim.tbl_contains(auto_prefixes, normalized) then
			schedule_popup(normalized)
		end
	end)
end

return M
