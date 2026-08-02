# OpenCode Self-Improvement — журнал циклов

Цель: превзойти "claude code mythos" при простой модели за счёт качества памяти, промптов и инструментов (по методологии «Модель систем»).

Методика (по `~/.config/opencode/memory/core/methodology.md`):
1. Системность — улучшать систему (связи), а не отдельные файлы.
2. Спиральная динамика — не наращивать сложность без пользы.
3. Байес — улучшения подкреплять фактами, помечать эксперименты.
4. Петля обратной связи — у каждого улучшения должен быть observable-эффект.

## Статус
- Создана граф-память (memory-graph plugin + skill + index).
- Конфиг: instructions (индекс памяти + AGENTS.md), small_model, model.
- Агент self-improvement-agent для циклов.
- Волна 1 (4 read-only аудита) → фиксы применены и проверены.

## Волны

### Волна 1 (2026-08-02): 4 read-only цикла анализа
Делегирования: positive-beige-gazelle (промпты), mean-peach-coral (плагины), powerful-turquoise-mandrill (память), exciting-magenta-roadrunner (конфиг/воркфлоу).

**Применённые улучшения:**
1. **Двойная инъекция индекса устранена**: индекс теперь грузится ТОЛЬКО через `instructions` (детерминированный, работает для task-агентов), плагин инжектит только правила памяти. −52 строки дубля на запрос.
2. **Path traversal в background-agents**: `delegation_read`/`deleteDelegation` теперь валидируют id `/^[a-z0-9-]{1,64}$/i` — закрыт произвольный чтение файлов.
3. **generateMetadata**: LLM round-trip пропускается, когда small_model не задан или равен модели (fallback-тривиация) — экономия токенов.
4. **memory-graph.ts**: фикс краша findInMemory на `../`, запрет store type=index, локальная дата (не UTC), поддержка confidence/valid/valid_to, каталог cycles, эхо-фильтрация секретов в memory_search.
5. **Промпты субагентов**: research/reviewer/implementation получили шаг памяти (memory_search перед работой + memory_store результата).
6. **implementation-agent**: убран `question: allow` — гейты возвращаются оркестратору.
7. **self-improvement-agent**: права ужаты (bash ask + whitelist команд, edit/write только в конфиге), добавлен question.
8. **Секреты вычищены из памяти**: факт-credentials теперь только указатели на места хранения.
9. **Orchestrator**: добавлен self-improvement-agent в allowlist task.
10. **Связи памяти**: единый формат `subdir/file.md` без `../`, все рёбра проверены (валидны).

**Валидация (выполнена):**
- `opencode debug config` — конфиг резолвится корректно.
- `opencode models` — модель deepseek-v4-flash-free существует.
- smoke: все 6 инструментов (memory_* + delegate_*) загружены и работают.
- сквозной тест: memory_search + memory_load возвращают данные, секреты не эхо-раскрываются.
- YAML frontmatter: 200 файлов, 0 ошибок. Связи `links:` — все OK.

### Волна 2 (next)
- Применение выводов цикла 4 (C5): создание валидационного скрипта, дальнейшие улучшения.
- Оценка: убрать ли tavily MCP (дубль с websearch.ts) — пока оставлен, поиск рабочий.
- Упрощение DELEGATION_RULES (41 строка) vs скилл background-delegation.

## Что фиксировать в каждом цикле
1. Гипотеза (что и почему, связь с системой).
2. Изменения (файлы и правки).
3. Эффект (observable + как проверить).
4. Риски (что сломается, как откатить).
5. Следующий шаг.
