# Repository Guidelines

## Project Overview

`folder-tabs` is a Tern (macOS terminal) Lua/Luau plugin. It replaces the native vertical tab list with a custom `sidebar.panel` mount that groups tabs automatically by working folder (`cwd`), shows per-tab activity (OSC 7501 agent state), supports collapsing groups, and offers an optional icon-rail mode that collapses the sidebar to 44 px and expands on hover. It never creates or moves Tern sessions or panes; the only mutation is closing a tab when its row is middle-clicked.

## Architecture & Data Flow

- `window.luau` (window-scope entry, `--!strict`): runs at plugin load, builds the model in `build_model(cx)` from `cx.session:tabs()` and `cx.agents:list()`, mounts the panel via `tern.ui.mount("folders", { ui = "panel", slot = "sidebar.panel", model, event, closed })`, refreshes with a coalesced 50 ms timer triggered by `tern.on` events (`tab_created`, `tab_closed`, `pane_created`, `pane_closed`, `cwd`, `title`, `focus`, `session_ended`, `agent_state`, `command_started`, `command_finished`, `window_start`), and registers palette commands.
- `ui.luau` (PaneUI bundle, `--!strict`): renders the grouped panel from the model and patches keyed nodes in place. Clicks send actions back to the window entry: `focus` (pane id), `close` (middle-click on a tab row), `toggle` (cwd of a group), `rail` (toggle icon rail).
- Activation: `focus_pane` switches session (`cx.sessions:switch`) if needed and focuses the pane (`cx.layout:focus`). Middle-click close mirrors that targeting, then runs the built-in `close_tab` command so multi-pane tabs close as a whole.
- CSS: `hide-native.css` (global manifest sheet) hides `#sidebar .tn-vt`, orders the plugin mount first and widens the native resize grip. `panel.css` is scoped to the panel (`:scope`). Dynamic global sheets are installed with `tern.css(id, css)`: `"rail"` holds `RAIL_CSS` or `""`, `"native-toggle"` holds override rules or `""`.
- Model shape: `{ groups = [...], hidden = bool, rail = bool }`; each group is `{ key = "g" .. hash(cwd), cwd, label = basename(cwd), collapsed, count, tabs }`; each tab is `{ key = "t" .. tab.id, id, pane (string), title, glyph (first grapheme), activity, active, busy, session_current, program }`.

## Key Directories

Single directory, no subprojects:

- `window.luau`: window entry, model building, refresh coalescing, event wiring, commands, dynamic CSS sheets.
- `ui.luau`: panel renderer, keyed diffing, icon mapping, action dispatch.
- `panel.css`: panel-scoped styles (`.ft-root`, `.ft-top`, `.ft-pin`, `.ft-head`, `.ft-row`, `.ft-*`).
- `hide-native.css`: global styles hiding the native vertical tab list and adjusting the resize grip.
- `tests/`: Tern scenario files; only `tests/smoke.txt` exists.
- `README.md`: public-facing English feature overview, install and usage guide with mockups.
- `docs/`: `sidebar.svg/png` and `rail.svg/png` illustrative mockups for the README (fictional projects, 1:1 CSS-scale layout, export with `rsvg-convert -z 2`).
- `LICENSE`: MIT licence.
- `.gitignore`: ignores macOS metadata and editor swap files.
- `AGENTS.md`: this file.
- Confirmed absent: `src/`, `scripts/`, `bin/`, `.github/`, `Makefile`, `justfile`, package manifests, `tern.d.luau`.

## Development Commands

Run from the repo root. Requires the Tern app and its `tern` CLI.

```bash
# Scenario tests (requires at least one scenario in tests/)
tern plugin test .

# Link the working copy into Tern (instead of installing a copy)
tern plugin link "$PWD"
tern plugin list
tern plugin reload folder-tabs

# Remove the link
tern plugin unlink folder-tabs
```

Palette commands exposed by the plugin (qualified ids): `plugin.folder-tabs.toggle` ("Toggle native tab list"), `plugin.folder-tabs.rail` ("Toggle icon rail").

There is no build step, no package manager and no formatter/linter configuration.

## Code Conventions & Common Patterns

- Luau with `--!strict`; Tern globals (`tern.*`, `WindowCx`) are used directly, no local type stubs exist.
- Comments and strings are in English.
- Module-level state plus `local function`s; the window file executes side effects at load (mount, event registration, commands, initial `tern.timer(0, ...)`).
- Forward declarations for mutually referenced functions (e.g. `local toggle_rail: () -> ()`, `schedule_refresh`).
- Refresh coalescing: never call `tern.ui.update` directly from events; use `schedule_refresh(delay)` (50 ms), and skip identical models via `tern.json.encode` comparison (`last_model`).
- Panel keys are short hashes (`hash` FNV-1a, `"g" .. hash(cwd)`, `"t" .. tab.id`) so UI node keys stay short.
- Event protocol between `ui.luau` and `window.luau`: action strings `focus`, `close`, `toggle`, `rail`, passed through `on_activate(action, value, cx)`. Guard re-entrancy (`focusing`).
- Mutation guarantee: no session creation, no pane moves; only `cx.sessions:switch`, `cx.layout:focus`, and closing a tab through `cx:command("close_tab")` on middle-click.
- Activity text comes from `cx.agents:list()`: show only `working` (`last_message` or `"Working…"`) and `waiting_input` (`last_message` or `"Waiting on you"`); never display `idle` or `exited`.
- Icons: `PROGRAM_ICONS` maps recognised app names only; shells and unknown programs get no icon (no terminal glyph). `ui.icon` faults on unknown icon names, so only Tern icon names are allowed. Group headers use `folder-open`/`folder`; the rail pin uses `pin`.
- CSS uses Tern variables (`--t1`..`--t4`, `--fill-2`, `--fill-3`, `--row-cur`, `--accent`, `--bg-2`, `--l1`, `--vt-w`, `--vt-room`).
- Tern CSS subset constraints: no `@import`, `@scope`, `~`; `:hover` on ancestors and width transitions work. Rules that must override Tern's own `#sidebar` width/room rules in dynamic sheets require `!important` (see `RAIL_CSS`). Manifest `styles` are global; `[ui.panel].styles` are scoped to the mount.
- Keep the rail opt-in (`rail_on = false` default): the fixed 280 px sidebar is the default layout; the pin button or `plugin.folder-tabs.rail` toggles the rail.
- Errors in click/focus paths are logged with `tern.log.warn` and must not crash the panel.

## Important Files

- `plugin.toml`: manifest (schema 1, `id = "folder-tabs"`, `window = "window.luau"`, `styles = ["hide-native.css"]`, `[ui.panel] entry = "ui.luau" styles = ["panel.css"]`, `icon = "folder"`).
- `window.luau`: `PANEL_ID = "folders"`, `REFRESH_MS = 50`, `collapsed`, `native_hidden`, `rail_on`; key functions `hash`, `basename`, `first_glyph`, `activity_by_pane`, `build_model`, `update_panel`, `focus_pane`, `on_activate`, `RAIL_CSS`, `apply_rail_css`, `toggle_rail`, `apply_native_css`, `schedule_refresh`.
- `ui.luau`: `PROGRAM_ICONS`, keyed node helpers (`ui.el`, `ui.bind`, `ui.send`, `ui.text`, `ui.icon`, `ui.remove`, `ui.insert`, `ui.classes`), node classes `.ft-*`.
- `hide-native.css`, `panel.css`: see above.
- `tests/smoke.txt`: Tern scenario DSL (`ready`, `wait <ms>`, `click <selector>`, `plugins run <command id>`).

## Runtime/Tooling Preferences

- Runtime: Tern macOS app + `tern` CLI (developed against Tern 1.0.7). No Node/Bun/Python tooling.
- Installation model: `tern plugin link` (working copy, writes `~/Library/Application Support/Tern/plugins/folder-tabs.path`); `tern plugin install <dir|git URL>` copies or clones a package; `tern plugin test` runs scenarios.
- Host settings the plugin depends on for its layout (set in Tern `settings.json`, not read by plugin code): vertical tabs (`tabs: "Vertical"`), resizable sidebar (`tabs_resizable: true`), tab activity (`tab_activity: true`). Sidebar width lives in `state.json` as `tabs_width` (280 px used; native range 212-560) or is dragged via the native grip (widened to 12 px by `hide-native.css`).
- Coupling to Tern DOM internals to preserve: `#sidebar`, `nav.tn-vt`, `.tn-vt-grip`, `.tn-vt-find`, `.plugin-mount[data-slot="sidebar.panel"]`, `html.tabs-v`, and CSS variables `--vt-w`, `--vt-room`.
- Plugins are reloaded with `tern plugin reload folder-tabs`; reloading drops mounts, so avoid reloading while editing to prevent UI flicker for the user.

## Testing & QA

- Only automated artifact is `tests/smoke.txt`, run via `tern plugin test .`. It is an action-only scenario (mount, fold/unfold first header, click first tab row, toggle native list twice) with no explicit assertions; it fails if a selector or step errors.
- Not covered: grouping labels/counts, rail command and hover expansion, multi-session switching, middle-click close, `focus_pane` error path, agent activity states, `first_glyph`/`basename`/`hash` edge cases. No unit-test harness exists for Luau logic.
- Live verification against the running Tern window:

```bash
tern ctl state
tern ctl dump '<selector>'          # e.g. .ft-root, .ft-head, .ft-row, .ft-pin, .tn-vt-grip
tern ctl tree '<selector>'          # visible-only tree (text appears only when visible)
tern ctl click '<selector>'
tern ctl move X Y                   # triggers :hover (rail expansion)
tern ctl down X Y; tern ctl move X Y; tern ctl up X Y   # drag resize grip
tern ctl palette '<query>'; tern ctl key Enter          # run a palette command
```

- Useful selectors: `.ft-root`, `.ft-head`, `.ft-row`, `.ft-row.on`, `.ft-pin`, `.ft-pin.on`, `.ft-label`, `.ft-count`, `.ft-act`, `.ft-glyph`, `.ft-prog`.
- The repo is a Git repository with no CI.
