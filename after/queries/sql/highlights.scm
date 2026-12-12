; extends
; Добавка к стандартной подсветке SQL (12.12.2026).
; Первая строка «; extends» обязательна: без неё Neovim молча отбрасывает файл и оставляет
; только первый найденный highlights.scm (из каталога парсера).

; NEW и OLD в теле триггера. Парсер SQL в разных местах считает их по-разному:
;   * ключевым словом  — узел keyword_new / keyword_old (RETURN NEW; IF NEW.x ... THEN)
;   * типом (таблицей) — identifier внутри object_reference (NEW.name, OLD.equipment_count)
;   * именем столбца   — identifier внутри field
; поэтому все три случая помечаются одним захватом @constant.builtin.
; priority 110 выше стандартных 100 — эта окраска перекрывает разметку из основного файла запросов.

(
  (keyword_new) @constant.builtin
  (#set! priority 110)
)

(
  (keyword_old) @constant.builtin
  (#set! priority 110)
)

; Регистр не важен: new, OLD, New — тоже подходит (\c в шаблоне — «не различать регистр»).
(
  (identifier) @constant.builtin
  (#match? @constant.builtin "\\c^(new|old)$")
  (#set! priority 110)
)
