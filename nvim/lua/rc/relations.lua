-- 拡張子違いのファイルは自動で候補になるので、ファイル名の幹が変わる組み合わせだけを書く
require('plugins.relations').setup({
	{ pattern = '(.*)_test%.go$', target = '%1.go', context = 'implementation' },
	{ pattern = '(.*)%.go$', target = '%1_test.go', context = 'test' },
})

vim.keymap.set('n', 'go', require('plugins.relations').open, { silent = true, desc = 'open the paired file' })
