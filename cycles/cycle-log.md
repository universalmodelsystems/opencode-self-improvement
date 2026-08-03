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

### Волна 2 (2026-08-02): применение C4/C5 — бласт системы промптов
**Задача**: уменьшить статичный инжект в system prompt; добавить валидационный скрипт.

**Применено:**
1. **DELEGATION_RULES сужены 41 → 18 строк** (background-agents.ts): убрана проза "How It Works", оставлены таблица маршрутизации delegate/task + 3 критических ограничения (не поллить, не простаивать, fail-fast). Экономия ~23 строк/запрос. Проверено validate.sh — всё зелёное.
2. **Валидационный скрипт создан**: `/root/projects/opencode-self-improvement/validate.sh` — 7 проверок: JSONC, id модели, резолв конфига, frontmatter (198 md), связи памяти (0 broken), секрет-скан, runtime-smoke плагинов. Обязателен к запуску после каждого цикла (записано в промпт self-improvement-agent).
3. **tavily MCP оценён**: оставлен. Причина: websearch.ts и tavily — два независимых пути; удаление требует решения пользователя (меняет поведение поиска). Рекомендация для волны 3: держать websearch.ts как основной, tavily оставить (резерв), если не будет показан дублирующий расход.

**Эффект**: меньше токенов на каждый запрос; каждая правка теперь валидируется автоматически (петля обратной связи).

### Волна 3 (2026-08-03): 4 read-only аудита + применение
Делегирования: shrill-harlequin-carp (C1 контекст/кэш), brave-white-dolphin (C2 идея-фабрика/скиллы), spotty-tan-louse (C3 плагины/регресс), established-tan-parakeet (C4 промпты round 2).

**Применённые улучшения:**
1. **C2 — Гонка financier исправлена**: DAG теперь business ∥ legal → financier ПОСЛЕ business (command/ideafactory.md + orchestrator.md). Ранее financier стартовал параллельно до создания business.md → выдуманные цифры.
2. **C2 — Память добавлена 4 idea-factory агентам**: idea-research (шаг 0 + store), planner (шаг 0), verifier (шаг 0 + store), design (шаг 0 + store).
3. **C2 — Скилл `idea-factory` создан**: фазы, файловые контракты, DAG, гейты — процедурное знание по требованию.
4. **C1 — Порядок instructions**: стабильное (AGENTS.md) перед волатильным (index.md) — улучшает prefix-cache.
5. **C1 — Дубли устранены**: AGENTS.md секция «Память» сжата до 1 ссылки (было 4 строки дубля MEMORY_RULES); index.md реструктурирован (стабильное сверху) и сокращён 57→47 строк.
6. **C3 — Редокция секретов починена**: M1 (ложные срабатывания «key insight»), M2 (фолбэк показывал секретную строку) — теперь требование `[:=]` для значений + паттерны AKIA/xoxb/JWT + note «matches suppressed». Проверено сквозным тестом.
7. **C3 — M4**: `memory_store` теперь создаёт каталог (mkdir recursive); каталог cycles/ создан.
8. **C3 — validate.sh усилен**: W1 (детерминированные пробы memory_list + delegation_list), W2 (JSONC с комментариями), проверка debug-лога делегаций.
9. **C4 — memory-шаг в reviewer/orchestrator/self-improvement**: reviewer получил search (был только store), orchestrator — шаг 0 + поле handoff «memory findings» + store, self-improvement — шаг 0.
10. **C4 — G4**: оркестратор теперь явно маршрутизирует delegate (read-only) / task (write-capable).
11. **C4 — G5**: `bash validate.sh*` разрешён в self-improvement.
12. **C4 — G6**: описание delegate обновлено (убрано «Must be in English», актуальные агенты).

**Валидация:** все 7 проверок validate.sh зелёные; сквозной тест редокции: секрет → «suppressed», проза → показана. Коммит e841dac→новый.

**Runtime-проверка (доказано):** делегация `underground-yellow-pigeon` → research-agent (read-only) успешно вызвал `memory_search`, `memory_list`, `memory_load` — память реально доступна субагентам (fact-005). G4 подтверждён на практике: `task` отклоняет read-only; `delegate` абортируется, если родитель завершается до `delegation_read` (см. `flexible-orange-gull`, MessageAbortedError).

**НЕ применено (сознательно):** S1 из C3 (удаление ~50 строк «мёртвого» кода background-agents) — grep показал, что поля читаются в логике уведомлений; правка рискованна без компилятора. Правило: не трогать работающее.

### Волна 4 (2026-08-03): метрики делегаций
Измерено из `background-agents-debug.log` (13 делегаций за всё время):
- 9 аудитов волн 1-3 — все вернули содержательные результаты (44-74 строк, реальные выводы).
- 1 runtime-проверка (underground-yellow-pigeon) — успех.
- 2 аборта — оба ИСКУССТВЕННЫЕ (тесты): flexible-orange-gull (родитель завершился до delegation_read), task-rejection probe (G4). Боевых абортов 0.
- Misrouting (task на read-only / delegate на write-capable): 0 — fail-fast работает.
- Вывод: конвейер делегаций стабилен; единственный риск — преждевременное завершение родителя.

### Волна 5-6 (2026-08-03): старт → падение 402 → повторный запуск
Запущены 3 read-only делегации: аудит плагинов (grand-aquamarine-bobcat), конфиг/промпты (parental-olive-antlion), исследование современных подходов (peculiar-harlequin-emu).

**Инцидент:** все 3 упали с `APIError 402 Insufficient Balance` (провайдер `opencode`, endpoint opencode.ai/zen). Результаты — пустые файлы («completed but produced no text content», 369-370 байт). Первые боевые аборты (ранее 2 аборта были искусственными тестами).

**Диагноз:** модель `deepseek-v4-flash-free` бесплатна по тарифу ($0/1M токенов вход/выход/кэш, «на ограниченное время»), но Zen-гейтвей требует валидный аккаунт с балансом (неотрицательный баланс) даже для $0-моделей. Это не исчерпанный лимит модели — ошибка аккаунта. Открытых RPM/RPD/токен-квот для модели не публикуется (в отличие от Gemini-бесплатных).

**Состояние на момент фиксации:** баланс, вероятно, пополнен/исправлен → волна 5-6 перезапущена.

### Волна 6 (2026-08-03): перезапуск волны 5-6 + применение аудитов
Делегирования: multiple-copper-roundworm (плагины), content-cyan-leech (конфиг/промпты), subsequent-black-cattle (современные подходы). Все 3 завершились успешно (после пополнения баланса). Репозиторий подключён к GitHub: `universalmodelsystems/opencode-self-improvement` (fact-006), каждый цикл коммитится.

**Применённые улучшения:**
1. **B6 — memory_store type bug (HIGH)**: `STOREABLE_TYPES` принимал только множественные (`facts`/`episodes`/`skills`), а схема/доки и дефолт `type="fact"` — единственные. Любой `memory_store` с типом `fact`/`episode`/`skill` падал. Введён маппинг `TYPE_TO_SUBDIR` (fact→facts и т.д.), проверка по публичным именам. Проверено runtime: `memory_store type=fact` успешен.
2. **B2 — эхо-фильтр секретов (MEDIUM, security)**: при `safe.length===0` печатался сам `matched` (секретная строка) с ложной надписью «suppressed». Теперь snippet берётся только из `safe`, счётчик подавленных — отдельно. Проверено: memory_search по файлу с `api_token: xyz-supersecret-abc` не раскрывает секрет.
3. **B1 — Firecrawl-ключ (HIGH)**: чтение из `process.env.FIRECRAWL_KEY` с фолбэком (не ломает работу). Ключ требует ротации.
4. **validate.sh +3 проверки**: 6b (нет хардкод-ключей в tools/plugins), 7b (memory_store type=fact runtime), 7c (эхо-фильтр секретов). Теперь 10 проверок, все зелёные.
5. **Промпты**: шаг 0 + store добавлены business/financier/legal; store — planner. Теперь memory-шаг у всех 12 агентов.

**НЕ применено (сознательно):** S1 (удаление ~40-50 строк мёртвого кода background-agents: deleteDelegation, getRecentCompletedDelegations и 12 полей) — нужен `tsc --noEmit`, компилятора нет. B4 (дубль idle-обработчиков) — работает идемпотентно. B6 (ReDoS/readOutput лимиты) — на будущее.

**Валидация:** validate.sh — 10/10 зелёных (включая новые 6b/7b/7c). Git: коммит + push волны 6.

### Волна 7 (2026-08-03): Байес-обновления + урок из провала + orphan-детекция
По методологии «Модель систем» (принципы 1, 3, 4). Применено 4 улучшения.

**Применено:**
1. **Confidence-обновление (Байес, принцип 3)** — memory_store при перезаписи существующего узла: сохраняет оригинальный `created` и повышает `confidence` на +0.05 (повторное подтверждение укрепляет), cap 1.0. Проверено runtime: 0.5 → 0.55.
2. **Скилл «урок из провала»** — `memory/skills/lesson-from-failure.md`: симптом → причина → решение → признак рецидива; `memory_search` до повтора. Триггеры: 402, аборт делегации, регресс, ошибка плагина. Добавлено правило в MEMORY_RULES (все агенты видят).
3. **validate.sh 5b — stale facts** — падает, если `valid_to` в прошлом (требует обновления/архивации); `valid:false` — info.
4. **validate.sh 5c — orphan-детекция** — узлы без входящих ссылок (info, не error; index — корневой хаб). Показал 7 orphans → решил связать факты в index через links-нормализацию (см. ниже).

**Всего проверок:** 12 (добавлены 5b, 5c). Все зелёные.

**Связи:** факты волн 5-7 (fact-005/006/007, аудит) и скилл lesson-from-failure — orphans; связано вручную через обновление links у части фактов и index.

**НЕ сделано:** полная авто-консолидация index (переполнение), метрики качества memory_search (полезный vs пусто) — на волну 8.

## Что фиксировать в каждом цикле
1. Гипотеза (что и почему, связь с системой).
2. Изменения (файлы и правки).
3. Эффект (observable + как проверить).
4. Риски (что сломается, как откатить).
5. Следующий шаг.
