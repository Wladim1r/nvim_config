return {
	"mason-org/mason.nvim",
	dependencies = {
		"williamboman/mason-lspconfig.nvim",
		"WhoIsSethDaniel/mason-tool-installer.nvim",
	},

	config = function()
		local mason_lspconfig = require("mason-lspconfig")
		local mason_tool_installer = require("mason-tool-installer")
		local lspconfig = require("lspconfig")
		local cmp_nvim_lsp = require("cmp_nvim_lsp")
		local navic = require("nvim-navic")

		-- 12.12.2026: язык Go установлен без sudo в ~/.local/go. Mason собирает gopls и sqls командой go,
		-- а gopls без неё не работает, поэтому добавляем каталог в PATH для самого nvim.
		local go_bin = vim.env.HOME .. "/.local/go/bin"
		if vim.fn.isdirectory(go_bin) == 1 and not (vim.env.PATH or ""):find(go_bin, 1, true) then
			vim.env.PATH = go_bin .. ":" .. vim.env.PATH
		end

		require("mason").setup({
			ui = {
				icons = {
					package_installed = "✓",
					package_pending = "➜",
					package_uninstalled = "✗",
				},
			},
		})

		local capabilities = cmp_nvim_lsp.default_capabilities()
		local on_attach = function(client, bufnr)
			if client.server_capabilities.documentSymbolProvider then
				navic.attach(client, bufnr)
			end
			if client.name ~= "gopls" then
				client.server_capabilities.documentFormattingProvider = false
				client.server_capabilities.documentRangeFormattingProvider = false
			else
				-- Go форматируется самим gopls при сохранении файла
				vim.api.nvim_create_autocmd("BufWritePre", {
					buffer = bufnr,
					callback = function()
						vim.lsp.buf.format({
							filter = function(c)
								return c.name == "gopls"
							end,
							async = false,
						})
					end,
				})
			end
		end

		mason_lspconfig.setup({
			ensure_installed = {
				-- выключено: lua_ls, clangd, html, cssls
				-- "lua_ls",
				-- "clangd",
				-- "html",
				-- "cssls",
				"jsonls",
				"pyright",
				-- Go и SQL (12.12.2026); языку Go нужен каталог ~/.local/go, см. PATH выше
				"gopls",
				"sqls",
				-- DevOps: YAML, Dockerfile, docker compose, shell, Markdown
				"yamlls",
				"dockerls",
				"docker_compose_language_service",
				"bashls",
				"marksman",
			},
			automatic_installation = true,
			handlers = {
				["gopls"] = function()
					lspconfig.gopls.setup({
						capabilities = capabilities,
						on_attach = on_attach,
						filetypes = { "go" },
						settings = {
							gopls = {
								analyses = {
									unusedparams = true,
									shadow = true,
									unusedwrite = true,
								},
								staticcheck = true,
								completeUnimported = true,
								hints = {
									assignVariableTypes = true,
									compositeLiteralFields = true,
									constantValues = true,
									functionTypeParameters = true,
									parameterNames = true,
									rangeVariableTypes = true,
								},
								semanticTokens = false,
								codelenses = {
									generate = false,
									gc_details = false,
									test = true,
								},
							},
							},
						})
					end,
					-- sqls настраивается как остальные серверы — в lua/plugins/lsp/lsp-config.lua
				},
			})

		mason_tool_installer.setup({
			ensure_installed = {
				-- "clang-format",
				"prettier",
				-- "sql-formatter",
				-- "stylua",
			"black",
			-- "goimports",
			-- "golines",
			-- новой версии nvim-treesitter нужна команда tree-sitter для сборки парсеров (12.12.2026)
			"tree-sitter-cli",
		},
		})
	end,
}
