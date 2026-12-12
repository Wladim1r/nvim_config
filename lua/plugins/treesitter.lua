return {
	"nvim-treesitter/nvim-treesitter",
	lazy = false, -- плагин не поддерживает отложенную загрузку
	build = ":TSUpdate",
	config = function()
		local ts = require("nvim-treesitter")

		-- Плагин собирает каждый парсер командой `tree-sitter`. Она ставится через Mason
		-- (tree-sitter-cli в списке mason-tool-installer), поэтому добавляем её каталог в PATH.
		local mason_bin = vim.fn.stdpath("data") .. "/mason/bin"
		if vim.fn.isdirectory(mason_bin) == 1 and not (vim.env.PATH or ""):find(mason_bin, 1, true) then
			vim.env.PATH = mason_bin .. ":" .. vim.env.PATH
		end

		-- 12.12.2026: плагин обновился до версии 2.0. Теперь он только ставит парсеры и файлы
		-- подсветки, а включает подсветку сам Neovim — автокомандой FileType ниже (:h treesitter-highlight).
		-- Старый вызов require("nvim-treesitter.configs").setup(...) больше не существует.
		-- Уже установленное заново не скачивается.
		local languages = {
			"lua",
			"go",
			"sql",
			"make",
			"dockerfile",
			"markdown",
			"markdown_inline",
			"bash",
			"yaml",
			"proto",
			"cpp",
			"html",
			"css",
			"scss",
			"json",
			"query",
			-- стояли раньше как зависимости; в новой версии плагина их нужно указывать прямо
			"python",
			"vim",
			"desktop",
			"ssh_config",
		}
		if vim.fn.executable("tree-sitter") == 1 then
			ts.install(languages)
		else
			vim.notify("nvim-treesitter: нет команды tree-sitter — выполните :MasonInstall tree-sitter-cli", vim.log.levels.WARN)
		end

		-- Включаем подсветку только там, где парсер действительно установлен
		-- (для yaml.docker-compose, jsonc и подобных Neovim сам подбирает язык).
		vim.api.nvim_create_autocmd("FileType", {
			callback = function(args)
				local lang = vim.treesitter.language.get_lang(args.match)
				if not lang or not vim.list_contains(ts.get_installed(), lang) then
					return
				end
				vim.treesitter.start()
			end,
		})
	end,
}
