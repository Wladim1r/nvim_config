-- Подсветка YAML в цветах SQL из custom/sql_theme.lua: ключи — как ключевое слово CREATE,
-- значения — как OR. Раньше ключи и значения были оба зелёными и сливались.
-- Группы с суффиксом .yaml действуют только в YAML-файлах (и в ```yaml-блоках внутри Markdown).
local colors = {
	key = "#c2affa", -- apiVersion, name, labels... — как CREATE в SQL
	value = "#89ddff", -- значения — как OR в SQL
}

vim.api.nvim_set_hl(0, "@property.yaml", { fg = colors.key })
-- Значения в YAML размечаются разными группами: строки, числа, true/false и null. Красим все одним цветом.
vim.api.nvim_set_hl(0, "@string.yaml", { fg = colors.value })
vim.api.nvim_set_hl(0, "@number.yaml", { fg = colors.value })
vim.api.nvim_set_hl(0, "@boolean.yaml", { fg = colors.value })
vim.api.nvim_set_hl(0, "@constant.builtin.yaml", { fg = colors.value }) -- null и ~
