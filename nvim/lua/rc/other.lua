local maps = {
	-- Go
	{ pattern = '(.*)_test%.go$', target = '%1.go', context = 'implementation' },
	{ pattern = '(.*)%.go$', target = '%1_test.go', context = 'test' },
}

-- JS / TS の実装とテスト
for _, ext in ipairs({ 'tsx', 'ts', 'jsx', 'js' }) do
	for _, kind in ipairs({ 'test', 'spec' }) do
		vim.list_extend(maps, {
			{ pattern = '(.*)%.' .. kind .. '%.' .. ext .. '$', target = '%1.' .. ext, context = 'implementation' },
			{ pattern = '(.*)%.' .. ext .. '$', target = '%1.' .. kind .. '.' .. ext, context = kind },
		})
	end
end

-- components/ 配下は実装・stories・CSS Modules を相互に行き来する
local component = {
	{ suffix = '.tsx', context = 'implementation' },
	{ suffix = '.stories.tsx', context = 'storybook' },
	{ suffix = '.module.scss', context = 'css module' },
}
for _, from in ipairs(component) do
	for _, to in ipairs(component) do
		if from ~= to then
			maps[#maps + 1] = {
				pattern = '/components/(.*)/([^/.]+)' .. vim.pesc(from.suffix) .. '$',
				target = '/components/%1/%2' .. to.suffix,
				context = to.context,
			}
		end
	end
end

require('my.other').setup(maps)

vim.keymap.set('n', 'go', require('my.other').open, { silent = true, desc = 'open the paired file' })
