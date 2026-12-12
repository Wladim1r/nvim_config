-- Подсветка SQL поверх tokyonight: ключевые слова светлее стандартного #9d7cd8.
-- Группы с суффиксом .sql действуют только в SQL-файлах (и в SQL-блоках внутри Markdown).
local colors = {
	keyword = "#c2affa", -- CREATE, SELECT, FROM, EXECUTE, INSERT...
	conditional = "#c2affa", -- CASE, WHEN
	column = "#c0caf5", -- имена столбцов: белым
	string = "#9ece6a", -- текст в одинарных кавычках '...': зелёным
	new_old = "#ff9e64", -- NEW, OLD в теле триггера
}

vim.api.nvim_set_hl(0, "@keyword.sql", { fg = colors.keyword })
vim.api.nvim_set_hl(0, "@keyword.conditional.sql", { fg = colors.conditional })
-- 12.12.2026: имена столбцов белым, строки в кавычках зелёным. Цвет комментариев здесь не задаётся,
-- берётся от темы (как было).
vim.api.nvim_set_hl(0, "@variable.member.sql", { fg = colors.column })
vim.api.nvim_set_hl(0, "@string.sql", { fg = colors.string })
-- NEW и OLD: парсер SQL в разных местах считает их по-разному (ключевым словом, типом, столбцом),
-- поэтому все три случая покрашены отдельно — в after/queries/sql/highlights.scm, одним цветом.
vim.api.nvim_set_hl(0, "@constant.builtin.sql", { fg = colors.new_old })

-- Строки '...' внутри функции на PL/pgSQL (RAISE EXCEPTION '...', RAISE NOTICE '...').
-- Парсер SQL не понимает IF ... THEN и RAISE: такой участок он помечает узлом ERROR, и строка
-- в кавычках остаётся без собственного узла — правилом подсветки treesitter её не взять.
-- Поэтому ниже отдельный оформитель (тот же механизм, каким treesitter и indent-blankline рисуют
-- своё): при каждой перерисовке окна он берёт узлы ERROR, попадающие на видимые строки SQL-дерева,
-- читает их текст и помечает строки '...' группой @string.sql. Отметки временные (ephemeral):
-- живут до следующей перерисовки и после правки текста всегда пересчитываются заново.
local quoted_ns = vim.api.nvim_create_namespace("sql.quoted_strings")
-- запрос «все узлы ERROR» для SQL; собирается при первом обращении
local error_query

-- Находит в строке текста, с позиции pos по last, строки '...' — возвращает их список
-- {начало, конец} (байтовые индексы с 1) и состояние block_comment: идёт ли после строки
-- незакрытый комментарий /* ... */ (он мог начаться на одной из предыдущих строк).
local function quoted_in_line(line, pos, block_comment, last)
	local res = {}
	while pos <= last do
		if block_comment then
			local close = line:find("*/", pos, true)
			if not close then
				break
			end
			pos, block_comment = close + 2, false
		else
			-- ближайшая кавычка либо начало комментария (-- или /*)
			local hit = line:find("['/-]", pos)
			if not hit or hit > last then
				break
			end
			local two = line:sub(hit, hit + 1)
			if two == "--" then
				break -- комментарий до конца строки
			elseif two == "/*" then
				pos, block_comment = hit + 2, true
			elseif line:sub(hit, hit) == "'" then
				-- закрывающая кавычка; две подряд ('') — кавычка внутри строки
				local close = hit + 1
				while true do
					close = line:find("'", close, true)
					if not close or line:sub(close + 1, close + 1) ~= "'" then
						break
					end
					close = close + 2
				end
				if not close then
					break -- кавычка не закрыта до конца строки
				end
				res[#res + 1] = { hit, close }
				pos = close + 1
			else
				pos = hit + 1
			end
		end
	end
	return res, block_comment
end

-- Помечает строки '...' в одном узле ERROR — только на видимых строках top..bot
local function mark_quoted(node, buf, top, bot)
	local start_row, start_col, end_row, end_col = node:range()
	local last_row = end_col > 0 and end_row or end_row - 1
	local first, last = math.max(start_row, top), math.min(last_row, bot)
	-- Чтобы понять, не открыт ли к первой видимой строке комментарий /* ... */, строки узла выше неё
	-- придётся прочитать. Если там нет ни одного /* — комментарий открыт быть не может,
	-- и тогда большие узлы не перечитываются при каждой перерисовке.
	local block_comment = false
	if start_row < first then
		local above = vim.api.nvim_buf_get_lines(buf, start_row, first, false)
		above[1] = above[1]:sub(start_col + 1) -- узел начинается не с начала своей первой строки
		if table.concat(above, "\n"):find("/*", 1, true) then
			for _, text in ipairs(above) do
				_, block_comment = quoted_in_line(text, 1, block_comment, #text)
			end
		end
	end
	for row = first, last do
		local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1]
		-- на первой строке узел начинается не с её начала, на последней — может закончиться до её конца
		local from = row == start_row and start_col + 1 or 1
		local upto = row == last_row and end_col > 0 and end_col or #line
		local found
		found, block_comment = quoted_in_line(line, from, block_comment, upto)
		for _, range in ipairs(found) do
			vim.api.nvim_buf_set_extmark(buf, quoted_ns, row, range[1] - 1, {
				end_col = range[2],
				hl_group = "@string.sql",
				priority = 110, -- выше обычной подсветки treesitter (100)
				ephemeral = true,
			})
		end
	end
end

-- Обходит дерево буфера (со встроенными языками: SQL-блоки внутри Markdown — тоже SQL-деревья)
local function for_sql_trees(langtree, top, bot, fn)
	langtree:parse({ top, bot + 1 }) -- разбирает только видимую часть
	if langtree:lang() == "sql" then
		for _, tree in ipairs(langtree:trees()) do
			if tree then
				fn(tree)
			end
		end
	end
	for _, child in ipairs(langtree:children()) do
		for_sql_trees(child, top, bot, fn)
	end
end

vim.api.nvim_set_decoration_provider(quoted_ns, {
	on_win = function(_, _, buf, top, bot)
		-- ошибка внутри перерисовки вылезала бы сообщением при каждом обновлении экрана,
		-- поэтому на всякий случай гасим её: без окраски строк редактор остаётся рабочим
		pcall(function()
			local parser = vim.treesitter.get_parser(buf)
			if not parser then
				return
			end
			for_sql_trees(parser, top, bot, function(tree)
				-- узлы ERROR на видимых строках ищет сам движок запросов treesitter: он не перебирает
				-- дерево целиком, поэтому на больших файлах перерисовка не замедляется
				error_query = error_query or vim.treesitter.query.parse("sql", "(ERROR) @error")
				for _, node in error_query:iter_captures(tree:root(), buf, top, bot + 1) do
					mark_quoted(node, buf, top, bot)
				end
			end)
		end)
		return false -- на on_range для этого окна оформителя вызываться не нужно
	end,
})
