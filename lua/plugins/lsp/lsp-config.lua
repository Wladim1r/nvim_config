return {
	"neovim/nvim-lspconfig",
	event = { "BufReadPre", "BufNewFile" },
	dependencies = {
		"hrsh7th/cmp-nvim-lsp",
		{ "antosha417/nvim-lsp-file-operations", config = true },
		{ "folke/neodev.nvim", opts = {} },
		"williamboman/mason-lspconfig.nvim",
		-- Каталог JSON-схем: Kubernetes, Prometheus, Ansible, GitLab CI, GitHub Actions и др. (12.12.2026)
		{ "b0o/SchemaStore.nvim" },
	},
	config = function()
		local lspconfig = require("lspconfig")
		local cmp_nvim_lsp = require("cmp_nvim_lsp")
		local navic = require("nvim-navic")
		-- diagnostic settings
		vim.diagnostic.config({
			underline = true,
			update_in_insert = true,
			virtual_text = false,
			severity_sort = true,
			float = {
				source = "if_many",
				border = "rounded",
				header = "",
				format = function(d)
					return d.message
				end,
			},
			signs = {
				text = {
					[vim.diagnostic.severity.ERROR] = "E",
					[vim.diagnostic.severity.WARN] = "W",
					[vim.diagnostic.severity.INFO] = "I",
					[vim.diagnostic.severity.HINT] = "H",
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

		-- lspconfig.lua_ls.setup({
			-- capabilities = capabilities,
			-- on_attach = on_attach,
			-- settings = {
				-- Lua = {
					-- diagnostics = {
						-- globals = { "vim" },
						-- disable = { "missing-parameters", "unused-local" },
					-- },
					-- workspace = { checkThirdParty = false },
					-- completion = { callSnippet = "Replace" },
				-- },
			-- },
		-- })
		-- lspconfig.clangd.setup({
			-- capabilities = capabilities,
			-- on_attach = on_attach,
			-- filetypes = { "c", "cpp", "h", "hpp" },
			-- cmd = {
				-- "clangd",
				-- "--background-index",
				-- "--clang-tidy",
				-- "--header-insertion=never",
				-- "--completion-style=detailed",
				-- "--function-arg-placeholders",
				-- "--fallback-style=llvm",
			-- },
		-- })
		-- lspconfig.html.setup({
			-- capabilities = capabilities,
			-- on_attach = on_attach,
			-- filetypes = { "html" },
		-- })
		-- lspconfig.cssls.setup({
			-- capabilities = capabilities,
			-- on_attach = on_attach,
			-- filetypes = { "css", "scss", "less" },
		-- })
		-- JSON LSP
		lspconfig.jsonls.setup({
			capabilities = capabilities,
			on_attach = on_attach,
			filetypes = { "json", "jsonc" },
			settings = {
				json = {
					-- схемы из SchemaStore: package.json, tsconfig, GitHub Actions и др.
					schemas = require("schemastore").json.schemas(),
					validate = { enable = true },
				},
			},
		})
		lspconfig.pyright.setup({
			capabilities = capabilities,
			on_attach = on_attach,
			filetypes = { "python" },
			settings = {
				python = {
					analysis = {
						useLibraryCodeForTypes = false,
					},
				},
			},
		})
		-- DevOps: YAML, Dockerfile, docker compose, shell, Markdown
		-- 12.12.2026: YAML проверяется по схемам из SchemaStore — Ansible, Prometheus, Helm, GitLab CI,
		-- GitHub Actions, docker compose и др.; сервер сам выбирает схему по имени файла.
		-- Основные схемы скачаны на диск в ~/.local/share/nvim/schemas: сервер читает их мгновенно и без сети
		-- (из сети каждая качалась бы минутами). Шаблоны имён файлов берутся из каталога, меняется только адрес.
		local schemastore = require("schemastore")
		local schema_dir = vim.fn.stdpath("data") .. "/schemas"
		local function on_disk(name, file)
			local path = schema_dir .. "/" .. file
			local original = schemastore.json.get(name)
			if not (original and vim.uv.fs_stat(path)) then
				return
			end
			return name, vim.tbl_extend("force", {}, original, { url = "file://" .. path })
		end
		local replace = {}
		for _, item in ipairs({
			{ "Ansible Playbook", "ansible/ansible-playbook.json" },
			{ "Ansible Tasks File", "ansible/ansible-tasks.json" },
			{ "Ansible Inventory", "ansible/inventory.json" },
			{ "Ansible Vars File", "ansible/vars.json" },
			{ "prometheus.json", "prometheus.json" },
			{ "prometheus.rules.json", "prometheus.rules.json" },
			{ "prometheus-alertmanager.json", "prometheus-alertmanager.json" },
			{ "kustomization.yaml", "kustomization.json" },
			{ "Helm Chart.yaml", "chart.json" },
			{ "gitlab-ci", "gitlab-ci.json" },
			{ "GitHub Workflow", "github-workflow.json" },
		}) do
			local name, entry = on_disk(item[1], item[2])
			if name then
				replace[name] = entry
			end
		end
		-- Kubernetes: в каталоге SchemaStore схемы нет. Набор kubernetes-json-schema v1.34.1 скачан в kubernetes/,
		-- там на каждый вид объекта свой файл — их и сопоставляем по имени файла. Общий файл all.json не годится:
		-- сервер перебирает с ним 730 видов и выдаёт только «совпало несколько схем».
		-- Шаблоны разных строк не должны перекрываться, иначе файл совпадёт с двумя схемами.
		local kubernetes = {}
		for _, kind in ipairs({
			{ "deployment-apps-v1.json", { "deployment*.y*ml", "deploy*.y*ml" } },
			{ "service-v1.json", { "service.y*ml", "svc*.y*ml" } },
			{ "configmap-v1.json", { "configmap*.y*ml", "cm.y*ml", "cm-*.y*ml" } },
			{ "secret-v1.json", { "secret*.y*ml" } },
			{ "ingress-networking-v1.json", { "ingress*.y*ml" } },
			{ "statefulset-apps-v1.json", { "statefulset*.y*ml", "sts.y*ml", "sts-*.y*ml" } },
			{ "daemonset-apps-v1.json", { "daemonset*.y*ml", "ds.y*ml", "ds-*.y*ml" } },
			{ "job-batch-v1.json", { "job*.y*ml" } },
			{ "cronjob-batch-v1.json", { "cronjob*.y*ml", "cj.y*ml", "cj-*.y*ml" } },
			{ "namespace-v1.json", { "namespace*.y*ml", "ns.y*ml", "ns-*.y*ml" } },
			{ "serviceaccount-v1.json", { "serviceaccount*.y*ml", "sa.y*ml", "sa-*.y*ml" } },
			{ "horizontalpodautoscaler-autoscaling-v2.json", { "hpa*.y*ml" } },
			{ "persistentvolumeclaim-v1.json", { "pvc*.y*ml" } },
			{ "clusterrolebinding-rbac-v1.json", { "clusterrolebinding*.y*ml" } },
			{ "clusterrole-rbac-v1.json", { "clusterrole.y*ml", "clusterrole-*.y*ml" } },
			{ "rolebinding-rbac-v1.json", { "rolebinding*.y*ml" } },
			{ "role-rbac-v1.json", { "role.y*ml", "role-*.y*ml" } },
			{ "pod-v1.json", { "pod.y*ml", "pod-*.y*ml" } },
			{ "replicaset-apps-v1.json", { "replicaset*.y*ml", "rs.y*ml", "rs-*.y*ml" } },
			{ "networkpolicy-networking-v1.json", { "networkpolicy*.y*ml", "netpol*.y*ml" } },
		}) do
			local path = schema_dir .. "/kubernetes/" .. kind[1]
			if vim.uv.fs_stat(path) then
				table.insert(kubernetes, {
					name = "Kubernetes: " .. kind[1]:gsub("%.json$", ""),
					description = "Манифесты Kubernetes",
					url = "file://" .. path,
					fileMatch = kind[2],
				})
			end
		end
		lspconfig.yamlls.setup({
			capabilities = capabilities,
			on_attach = on_attach,
			settings = {
				yaml = {
					-- не переставлять ключи при автодополнении
					keyOrdering = false,
					-- встроенный каталог сервера выключен, отдаём ему наш список
					schemaStore = {
						enable = false,
						-- без пустой строки сервер падает с «Cannot read properties of undefined»
						url = "",
					},
					schemas = schemastore.yaml.schemas({
						extra = kubernetes,
						replace = replace,
					}),
				},
			},
		})
		lspconfig.dockerls.setup({
			capabilities = capabilities,
			on_attach = on_attach,
		})
		-- сервер docker compose подключается только к типу yaml.docker-compose,
		-- а сам nvim даёт compose-файлам обычный тип yaml — учим его распознавать
		vim.filetype.add({
			filename = {
				["docker-compose.yml"] = "yaml.docker-compose",
				["docker-compose.yaml"] = "yaml.docker-compose",
				["compose.yml"] = "yaml.docker-compose",
				["compose.yaml"] = "yaml.docker-compose",
			},
			-- файлы переопределения: docker-compose.prod.yml, compose.local.yaml
			-- (косой черты в шаблоне быть не должно: иначе nvim сверяет его с полным путём)
			pattern = {
				["docker%-compose%.[%w_.-]+%.ya?ml"] = "yaml.docker-compose",
				["compose%.[%w_.-]+%.ya?ml"] = "yaml.docker-compose",
			},
		})
		lspconfig.docker_compose_language_service.setup({
			capabilities = capabilities,
			on_attach = on_attach,
		})
		lspconfig.bashls.setup({
			capabilities = capabilities,
			on_attach = on_attach,
		})
		lspconfig.marksman.setup({
			capabilities = capabilities,
			on_attach = on_attach,
		})
		-- SQL LSP (12.12.2026): автодополнение ключевых слов и функций, структура запроса, :SqlsFormat.
		-- Подключения к базе нет: пароль в этот файл не кладём (репозиторий уходит в git). Чтобы появились
		-- подсказки таблиц и колонок, опишите соединение сами в ~/.config/sqls/config.yml (man: sqls).
		lspconfig.sqls.setup({
			capabilities = capabilities,
			on_attach = on_attach,
		})
	end,
}
