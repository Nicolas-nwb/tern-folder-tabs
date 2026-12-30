# Repository Guidelines

## Project Overview

`folder-tabs` is a Tern (macOS terminal) Lua/Luau plugin. It replaces the native vertical tab list with a custom sidebar panel that groups tabs by working folder (`cwd`), shows per-tab agent activity, supports collapsing groups, and offers an optional icon-rail mode (44 px, expands on hover).

The plugin never creates or moves Tern sessions or panes. The only session mutation it performs is closing a tab when its row is middle-clicked. Keep it that way.

## Files

Single directory, no subprojects:

- `window.luau`: window entry — model building, event wiring to panel refreshes, palette commands, dynamic CSS sheets (rail mode, native-list toggle).
- `ui.luau`: panel renderer and action dispatch back to the window entry.
- `panel.css`: panel-scoped styles.
- `hide-native.css`: global sheet hiding the native vertical tab list and widening the resize grip.
- `tests/`: Tern scenario files; only `tests/smoke.txt` exists.
- `README.md`, `docs/`: public overview and illustrative mockups.
- `plugin.toml`: manifest. `LICENSE`: MIT.

No `src/`, `scripts/`, `.github/`, Makefile, package manifests or CI.

## Development Commands

Run from the repo root; requires the Tern app and its `tern` CLI.

```bash
tern plugin test .                 # scenario tests
tern plugin link "$PWD"            # link working copy into Tern
tern plugin list
tern plugin reload folder-tabs
tern plugin unlink folder-tabs
```

Palette commands: `plugin.folder-tabs.toggle` (native tab list), `plugin.folder-tabs.rail` (icon rail).

There is no build step, no package manager, no linter/formatter config. The repo is a Git repository with no CI.

## Intentions & Constraints

- Luau with `--!strict`; comments and strings in English.
- The rail is opt-in (off by default): the fixed 280 px sidebar is the default layout.
- Activity text shows only working and waiting-input states (plus a running fallback when a tab is busy); never show idle or exited.
- Icons come from a fixed map of recognised app names; shells and unknown programs get none, and only valid Tern icon names may be passed to the icon helper.
- Tern events drive a coalesced refresh (about 50 ms); the one exception is a group fold/unfold action, which updates the panel immediately so folding feels instant. Skip refreshes when the model is unchanged.
- Click/focus errors must be logged and never crash the panel.
- The panel relies on Tern's sidebar DOM and CSS variables; Tern's CSS subset forbids `@import`, `@scope` and `~`, and overriding the sidebar width/room from a dynamic sheet requires `!important`.
- Layout depends on host settings in Tern's `settings.json` (vertical tabs, resizable sidebar, tab activity); the plugin does not read them.
- Reloading the plugin drops mounts, which flickers the UI for the user — avoid reloading while editing.

## Testing & QA

- `tests/smoke.txt` is the only automated check: an action-only scenario with no assertions; it fails if a selector or step errors.
- Live checks against the running Tern window:

```bash
tern ctl state
tern ctl dump '<selector>'          # e.g. .ft-root, .ft-head, .ft-row, .ft-pin, .tn-vt-grip
tern ctl tree '<selector>'          # visible-only tree (text appears only when visible)
tern ctl click '<selector>'
tern ctl move X Y                   # triggers :hover (rail expansion)
tern ctl down X Y; tern ctl move X Y; tern ctl up X Y   # drag resize grip
tern ctl palette '<query>'; tern ctl key Enter          # run a palette command
```
