require('mason').setup()
-- mason でインストール済みのサーバーだけを vim.lsp.enable() する (automatic_enable はデフォルト有効)。
-- get_available_servers() はレジストリ上の全サーバーを返すため、未インストールのものまで enable されてしまう
require('mason-lspconfig').setup()

-- node で動くサーバーはプロジェクトの node に依存しないので、どのプロジェクトでも同じ node で起動する
vim.lsp.config('*', {
	cmd_env = require('utils').node_env(),
})

-- cmd を関数にすると cmd_env などは自動で渡らないため、自分で rpc.start() に渡す
---@param cmd string[]
local function start_rpc(cmd, dispatchers, config)
	return vim.lsp.rpc.start(cmd, dispatchers, {
		cwd = config.cmd_cwd,
		env = config.cmd_env,
		detached = config.detached,
	})
end

-- ts_ls はプロジェクトの node_modules/.bin を優先するが、案件で壊れたローカル
-- サーバーがあるとファイルを開いた瞬間に落ちる (Client ts_ls quit with exit code 1)。
-- mason のグローバル版を優先し、プロジェクトのものはフォールバックにする
local tls_candidates = function(config)
	local candidates = {}
	local mason_cmd = vim.fs.joinpath(vim.fn.stdpath('data'), 'mason', 'bin', 'typescript-language-server')
	if vim.fn.executable(mason_cmd) == 1 then
		table.insert(candidates, mason_cmd)
	end
	if config and config.root_dir then
		local local_cmd = vim.fs.joinpath(config.root_dir, 'node_modules', '.bin', 'typescript-language-server')
		if vim.fn.executable(local_cmd) == 1 and not vim.list_contains(candidates, local_cmd) then
			table.insert(candidates, local_cmd)
		end
	end
	table.insert(candidates, 'typescript-language-server')
	return candidates
end

vim.lsp.config('ts_ls', {
	cmd = function(dispatchers, config)
		local candidates = tls_candidates(config)
		return start_rpc({ candidates[1], '--stdio' }, dispatchers, config)
	end,
})

-- nvim-lspconfig の yamlls も cmd が関数で cmd_env を渡さないため、ts_ls と同じく上書きする
vim.lsp.config('yamlls', {
	cmd = function(dispatchers, config)
		return start_rpc({ 'yaml-language-server', '--stdio' }, dispatchers, config)
	end,
})

require('rc.lsp.keymap')()

vim.lsp.log.set_level('OFF')

-- 補完は nvim-cmp を使わず Neovim 標準の LSP 補完に一本化している
vim.api.nvim_create_autocmd('LspAttach', {
	callback = function(ev)
		local client = vim.lsp.get_client_by_id(ev.data.client_id)
		if client and client:supports_method('textDocument/completion') then
			vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
		end
	end,
})

-- LSP の進捗は本体では表示されないため、progress メッセージにして ui2 のメッセージ欄に出す。
-- id をトークンごとに固定し、同じ進捗は 1 つのメッセージを更新していく
vim.api.nvim_create_autocmd('LspProgress', {
	callback = function(ev)
		local value = ev.data.params.value
		local client = vim.lsp.get_client_by_id(ev.data.client_id)
		vim.api.nvim_echo({ { value.message or 'done' } }, false, {
			id = 'lsp.' .. ev.data.client_id .. '.' .. ev.data.params.token,
			kind = 'progress',
			source = client and client.name or 'vim.lsp',
			title = value.title,
			status = value.kind ~= 'end' and 'running' or 'success',
			percent = value.percentage,
		})
	end,
	desc = 'show LSP progress',
})

vim.diagnostic.config({
	float = {
		severity_sort = true,
	},
	virtual_text = {
		format = function(diagnostic)
			-- code を返さないサーバーもあるため、存在するときだけ付与する
			if diagnostic.code then
				return string.format('%s (%s: %s)', diagnostic.message, diagnostic.source, diagnostic.code)
			end
			return string.format('%s (%s)', diagnostic.message, diagnostic.source)
		end,
	},
})
