local conflict = require('plugins.conflict')
conflict.setup()

local function map(lhs, name, desc)
	vim.keymap.set('n', lhs, conflict.commands[name], { desc = desc })
end

-- ]c / [c は diff と git の hunk 移動で使っているので、競合は x (conflict marker) に割り当てる
map(']x', 'next', 'goto next conflict')
map('[x', 'prev', 'goto prev conflict')

-- c 始まりにすると ct{char} などの組み込みの編集を待たせてしまうため、leader に置く。
-- 続くキーは :Conflict のサブコマンドの頭文字に揃え、both と重なる base だけ大文字にする
vim.keymap.set('n', '<leader>cc', conflict.menu, { desc = 'choose from menu' })
map('<leader>co', 'ours', 'choose ours')
map('<leader>ct', 'theirs', 'choose theirs')
map('<leader>cb', 'both', 'choose both')
map('<leader>cB', 'base', 'choose base')
map('<leader>cn', 'none', 'choose none')
map('<leader>cl', 'list', 'list conflicts in quickfix')
map('<leader>cm', 'merged', 'list merged changes (mergetool)')
