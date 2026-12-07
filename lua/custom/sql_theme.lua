-- Подсветка SQL поверх tokyonight: ключевые слова светлее стандартного #9d7cd8.
-- Группы с суффиксом .sql действуют только в SQL-файлах.
local colors = {
	keyword = "#c2affa", -- CREATE, SELECT, FROM, EXECUTE, INSERT...
	conditional = "#c2affa", -- CASE, WHEN
}

vim.api.nvim_set_hl(0, "@keyword.sql", { fg = colors.keyword, italic = true })
vim.api.nvim_set_hl(0, "@keyword.conditional.sql", { fg = colors.conditional, italic = true })
