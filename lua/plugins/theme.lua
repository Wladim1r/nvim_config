return {
	"folke/tokyonight.nvim",
	name = "tokyonight",
	priority = 1000,
	config = function()
		require("tokyonight").setup({
			style = "night",
			-- 12.12.2026: без наклонного шрифта в тексте. Наклон у ключевых слов и комментариев
			-- появился, когда заработала подсветка treesitter; в custom/go_theme.lua и custom/sql_theme.lua
			-- italic тоже снят.
			italic = false,
			styles = {
				comments = { italic = false },
				keywords = { italic = false },
			},
			integrations = {
				cmp = true,
			},
		})
		vim.cmd.colorscheme("tokyonight-night")
		require("custom.colors").setup()
	end,
}
