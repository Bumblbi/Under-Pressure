# Under Pressure · правила разработки

Работайте в корне этого репозитория. Проект Noise in a Jar и соседние каталоги остаются без изменений. Не используйте абсолютные локальные пути в игровых ресурсах. Базовая версия — Godot 4.7.2 Standard, GDScript, Windows x64.

## Порядок работы

1. Уточните границы этапа по [GAME_DESIGN.md](GAME_DESIGN.md) и [ROADMAP.md](ROADMAP.md). Проверьте `git status --short --branch`. Сохраняйте чужие изменения.
2. Найдите затронутые компоненты по [ARCHITECTURE.md](ARCHITECTURE.md) и графу ниже. Опишите наблюдаемое поведение и проверку до начала правки.
3. Меняйте только необходимые модули. Применяйте доступные навыки GameDev по задаче. Для сцен и физики полезны `godot-nodes-scenes`, `godot-3d-essentials`, `godot-physics`, для сети и сборки — `godot-multiplayer`, `godot-gdscript-headless-testing`, `godot-export`. Примеры для иных версий проверяйте локальным движком.
4. Запускайте [проверки](TESTING.md). Обновляйте документацию вместе с изменением поведения. Укажите фактические результаты, условия проверки и оставшиеся ограничения.

## Код и структура

- Используйте типы GDScript, отступы табуляцией, имена файлов и функций в `snake_case`, имена классов в `PascalCase`. Для устойчивых зависимостей используйте сцены, дочерние узлы и сигналы.
- `simulation/` хранит игровые правила. `game/` управляет сеансом. `network/` обрабатывает транспорт и команды. `player/` и `interaction/` отвечают за движение и физику. Графика находится в `world/`, `presentation/` и модели игрока. Интерфейс живёт в `ui/`.
- Обновляйте симуляцию и физику только на хосте с фиксированным шагом. Передавайте от клиента намерения. Проверяйте отправителя, диапазоны, достижимость и владение предметом на хосте. Сохраняйте общий код симуляции для одиночной игры и сети.
- Добавляйте действия в InputMap. Сохраняйте `.gd.uid`, исходные ассеты и `.import` в Git. Исключайте `.godot/`, `artifacts/`, `build/`, ключи, настройки подписи и журналы. Проверяйте `git diff --cached --check` перед коммитом.
- Для внешних материалов фиксируйте источник и права использования. Не подключайте плагины и сервисы без потребности текущего этапа.

## Критерии готовности

После изменения логики запускайте `tools/test.ps1`. При изменении UI или визуализации дополнительно проверяйте графическое окно, захват мыши, читаемость HUD и возврат в меню. Для сетевого изменения обязательны реальные отдельные процессы, поздний вход и отключение держателя предмета. При подготовке сборки запустите экспортированный EXE, проверьте логи и убедитесь, что в поставку не попали тесты или ключи. Разделяйте результаты loopback и физической LAN.

<!-- codebase-memory-mcp:start -->
# Codebase Memory

## Codebase Knowledge Graph (codebase-memory-mcp)

This project uses codebase-memory-mcp to maintain a knowledge graph of the codebase.
ALWAYS prefer MCP graph tools over grep/glob/file-search for code discovery.

### Priority Order
1. `search_graph` — find functions, classes, routes, variables by pattern
2. `trace_path` — trace who calls a function or what it calls
3. `get_code_snippet` — read specific function/class source code
4. `check_index_coverage` — validate candidate paths and missed ranges before claims
5. `query_graph` — run Cypher queries for complex patterns
6. `get_architecture` — high-level project summary

### Evidence tiers
- **Scout (Tier 1):** quick positive lookup with few calls and targeted source checks. Mark it provisional. Do not make negative or exhaustive claims.
- **Verify (Tier 2, default):** task-directed graph evidence, relevant trace directions, exact snippets for material claims, and relevant pagination.
- **Auditor (Tier 3):** bounded-scope full verification with current generation, complete relevant pagination, both call directions and broader relationships when material, and every limitation disclosed.
- After candidate paths are known in any tier, call `check_index_coverage` once with every evidence path. Add relevant scopes for negative or exhaustive claims. A clean result means no recorded gap, not proof of completeness. For partial, skipped, excluded, stale, pending, or unknown coverage, read/grep the reported ranges or scope before relying on graph results.

### When to fall back to grep/glob
- Searching for string literals, error messages, config values
- Searching non-code files (Dockerfiles, shell scripts, configs)
- When MCP tools return insufficient results

### Examples
- Find a handler with `search_graph(name_pattern=".*OrderHandler.*")`
- Identify callers with `trace_path(function_name="OrderHandler", direction="inbound")`
- Read source with `get_code_snippet(qualified_name="pkg/orders.OrderHandler")`

### Session resets and subagents
- At session start or after compaction, confirm the nearest graph project and generation with `list_projects` or `index_status`, then choose Scout, Verify, or Auditor.
- Before spawning a subagent, query the graph and coverage in the parent. Pass the tier, project, generation/freshness, bounded scope, queries and pagination state, qualified symbols, paths, call-chain findings, coverage evidence with ranges/reasons, source fallback already performed, and unresolved questions in the delegated task context.
- Do not assume subagents inherit MCP access or the parent conversation. If a child lacks MCP tools, it must not call or claim MCP access. It should use the supplied evidence and read/grep exact source, especially every reported missed-coverage range.
<!-- codebase-memory-mcp:end -->

## Default working skills

- Apply `i-have-adhd` as the default response style. Put the answer or next action first, keep steps short and numbered when needed, and avoid tangents. This is a formatting preference, not a medical assumption. User requests and higher-priority instructions take precedence.
- Apply `karpathy-guidelines` by default for non-trivial coding, review, and refactoring. Surface material assumptions, keep changes scoped and simple, and verify outcomes. Do not turn trivial edits into a lengthy process.
- Use `security-audit` guidance for security-sensitive implementation, security questions, and focused vulnerability review. Run its full multi-phase audit only when explicitly requested. Do not start a full audit on every code change.
