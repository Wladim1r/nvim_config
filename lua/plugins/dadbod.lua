return {
	{
		"tpope/vim-dadbod",
		cmd = "DB",
	},
	{
		"kristijanhusak/vim-dadbod-ui",
		dependencies = "tpope/vim-dadbod",
		cmd = { "DBUI", "DBUIToggle", "DBUIAddConnection", "DBUIFindBuffer", "DBUIRenameBuffer" },
		init = function()
			vim.g.db_ui_use_nerd_fonts = 1
			vim.g.dbs = {
				{ name = "labdb", url = "postgres://postgres@localhost:5432/labdb" },
			}

			-- Tab в дереве: то же, что Enter, но курсор остаётся в дереве.
			-- Enter после выполнения сам переводит курсор в окно результата.
			vim.api.nvim_create_autocmd("FileType", {
				pattern = "dbui",
				callback = function(ev)
					vim.keymap.set("n", "<Tab>", function()
						local tree = vim.api.nvim_get_current_win()
						local keys = vim.api.nvim_replace_termcodes("<Plug>(DBUI_SelectLine)", true, true, true)
						vim.api.nvim_feedkeys(keys, "m", false)
						local waited = 0
						local function back()
							if not vim.api.nvim_win_is_valid(tree) then
								return
							end
							if vim.api.nvim_get_current_win() ~= tree then
								vim.api.nvim_set_current_win(tree)
								waited = 0
							end
							-- если ничего не происходило 400 мс (например, просто раскрылась таблица) — отпускаем курсор
							waited = waited + 50
							if waited < 400 then
								vim.defer_fn(back, 50)
							end
						end
						vim.defer_fn(back, 50)
					end, { buffer = ev.buf, desc = "DBUI: открыть, не уходя из дерева" })
				end,
			})

			-- :DBErd — схема таблиц со связями прямо в буфере nvim, псевдографикой.
			-- Нужны psql и graph-easy (пакет libgraph-easy-perl). Аргумент — имя схемы, по умолчанию public.
			vim.api.nvim_create_user_command("DBErd", function(opts)
				local conn = (vim.g.dbs and vim.g.dbs[1] and vim.g.dbs[1].url) or ""
				local login, host, port, name = conn:match("^postgres://([^@]-)@([^:/]+):?(%d*)/([^/?]+)")
				if not name then
					vim.notify("DBErd: не понял адрес базы из настройки g:dbs", vim.log.levels.ERROR)
					return
				end
				local schema = opts.args ~= "" and opts.args or "public"
				local sql = [[
with cols as (
	select c.table_name, c.ordinal_position, c.column_name, c.data_type,
	       exists (
	           select 1 from information_schema.table_constraints tc
	           join information_schema.key_column_usage k
	             on k.constraint_name = tc.constraint_name and k.table_schema = tc.table_schema
	           where tc.constraint_type = 'PRIMARY KEY' and tc.table_schema = c.table_schema
	             and tc.table_name = c.table_name and k.column_name = c.column_name) as is_pk,
	       exists (
	           select 1 from information_schema.table_constraints tc
	           join information_schema.key_column_usage k
	             on k.constraint_name = tc.constraint_name and k.table_schema = tc.table_schema
	           where tc.constraint_type = 'FOREIGN KEY' and tc.table_schema = c.table_schema
	             and tc.table_name = c.table_name and k.column_name = c.column_name) as is_fk
	from information_schema.columns c
	where c.table_schema = :'schema'
),
fields as (
	select table_name, ordinal_position,
	       format('%s : %s%s%s', column_name, data_type,
	              case when is_pk then ' PK' else '' end, case when is_fk then ' FK' else '' end) as field
	from cols
),
tables as (
	select table_name,
	       format('%s\n%s\n%s', table_name, repeat('-', length(table_name)),
	              string_agg(field, '\n' order by ordinal_position)) as label
	from fields group by table_name
),
fks as (
	select ccu.table_name as parent, tc.table_name as child, kcu.column_name as fk_col
	from information_schema.table_constraints tc
	join information_schema.key_column_usage kcu
	  on kcu.constraint_name = tc.constraint_name and kcu.table_schema = tc.table_schema
	join information_schema.constraint_column_usage ccu
	  on ccu.constraint_name = tc.constraint_name and ccu.table_schema = tc.table_schema
	where tc.constraint_type = 'FOREIGN KEY' and tc.table_schema = :'schema'
),
lines as (
	select 0 as o, '' as t, 'graph { flow: down; }' as line
	union all select 1, table_name, format('[ "%s" ] { shape: rect; align: left; label: "%s"; }', table_name, replace(replace(label, '\', '\\'), '"', '\"')) from tables
	union all select 2, child, format('[ "%s" ] --> { label: "%s"; } [ "%s" ]', child, fk_col, parent) from fks
)
select string_agg(line, E'\n' order by o, t, line) from lines
]]
				local first = vim.system(
					{ "psql", "-h", host, "-p", port ~= "" and port or "5432", "-U", login:match("^[^:]+"), "-d", name, "-v", "ON_ERROR_STOP=1", "-v", "schema=" .. schema, "-At" },
					{ stdin = sql, text = true }
				):wait()
				if first.code ~= 0 then
					vim.notify("DBErd: ошибка psql — " .. first.stderr, vim.log.levels.ERROR)
					return
				end
				local second = vim.system({ "graph-easy", "--as_boxart" }, { stdin = first.stdout, text = true }):wait()
				if second.code ~= 0 then
					vim.notify("DBErd: ошибка graph-easy — " .. second.stderr, vim.log.levels.ERROR)
					return
				end
				vim.cmd("botright new")
				local buf = vim.api.nvim_get_current_buf()
				vim.bo[buf].buftype = "nofile"
				vim.bo[buf].bufhidden = "hide"
				vim.bo[buf].swapfile = false
				pcall(vim.api.nvim_buf_set_name, buf, ("erd://%s/%s"):format(name, schema))
				vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(second.stdout, "\n", { plain = true, trimempty = true }))
				vim.bo[buf].modifiable = false
				vim.bo[buf].filetype = "text"
				vim.wo.wrap = false
				vim.wo.number = false
				vim.wo.relativenumber = false
				vim.wo.list = false
			end, { nargs = "?" })
		end,
	},
}
