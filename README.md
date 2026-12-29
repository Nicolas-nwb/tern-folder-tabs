# Folder Tabs for Tern

**Your tabs, grouped by project. Automatically.**

Tern is fast, but when a dozen conversations and terminals pile up in the sidebar, finding the right one becomes a chore. Folder Tabs replaces the flat tab list with a clean, project-grouped sidebar that groups every tab by its working folder, shows what each agent is doing at a glance, and folds out of your way when you need space.

It never creates sessions, never moves panes, never touches your shell; the only mutation is closing a tab when its row is middle-clicked.

<p align="center">
  <img src="docs/sidebar.png" alt="Folder Tabs sidebar: tabs grouped by project folder with live activity lines" width="340">
  &nbsp;&nbsp;
  <img src="docs/rail.png" alt="Pinned icon rail: 44 px strip with folder icons and tab glyphs, expands on hover" width="230">
</p>
<p align="center"><em>Left: tabs grouped automatically by folder, with live agent activity and a collapsed group. Right: the pinned icon rail that expands on hover.</em></p>

## Highlights

- **Automatic folder grouping.** Every tab is filed under the folder it runs in, with its own header, tab count and an open/closed folder icon. Open a new tab or change directory and the sidebar updates itself instantly. No manual sessions, no bookmarks, no maintenance.
- **Live agent activity.** Working agents show their current step under the tab title, waiting agents flag themselves. Idle tabs stay quiet and compact.
- **Collapsible folders.** Click a folder header to fold or unfold its tabs. Your view stays readable even with 30 tabs open.
- **Pin to icon rail.** Click the pin button and the sidebar folds down to a 44 px rail showing folder icons and a glyph for each tab (the first character of its title, usually an emoji). Hover it and it expands smoothly over the terminal, without pushing your content around. Click the pin again to go back to a full sidebar.
- **Fixed or resizable.** Prefer a permanent sidebar? Leave the rail off and drag the right edge to any width. Your width is remembered.
- **Click to focus.** Click a tab in the sidebar to switch to its session and focus the right pane.
- **Middle-click to close.** Middle-click a tab in the sidebar to close its tab.
- **Theme-aware.** Uses Tern's own colour variables, so it blends with every theme, light or dark.
- **Zero dependencies.** A handful of Luau and CSS files. Nothing to compile, nothing to install.

## Installation

Requires Tern on macOS (developed against Tern 1.0.7) with the `tern` CLI on your `PATH`.

Install directly from a local checkout:

```bash
tern plugin install ~/path/to/tern-folder-tabs
```

Or install from a Git repository:

```bash
tern plugin install github.com/Nicolas-nwb/tern-folder-tabs
```

For development, link your working copy instead of copying it:

```bash
tern plugin link ~/path/to/tern-folder-tabs
tern plugin list
```

The plugin is enabled as soon as it is installed; the sidebar switches to the grouped view immediately.

## Usage

1. Open the sidebar with vertical tabs (Tern's default side tabs layout). Folder Tabs takes over the tab list automatically.
2. Click a tab to focus it, or middle-click a tab to close it. Click a folder header to collapse or expand it.
3. Click the pin button at the top of the sidebar to toggle the icon rail.

### Commands

Two palette commands are also available:

- **Toggle icon rail** (`plugin.folder-tabs.rail`): same as clicking the pin.
- **Toggle native tab list** (`plugin.folder-tabs.toggle`): temporarily restores Tern's original tab list and hides the plugin panel, useful as an escape hatch.

### Recommended Tern settings

- `tabs`: `Vertical` (side tabs)
- `tabs_resizable`: `true` to drag the sidebar width
- `tab_activity`: `true`

## How it works

Folder Tabs mounts a panel into Tern's `sidebar.panel` slot and hides the native vertical tab list with a small stylesheet. The window entry listens to Tern's tab, pane, directory, title and agent events, coalesces them into a single model update every 50 ms, and hands the grouped list to the panel renderer. Focus and close actions are routed back to the window entry, which switches the session if needed, focuses the target pane, and closes the active tab with Tern's `close_tab` command. The icon rail is a dynamic stylesheet toggled at runtime, which is why the fixed sidebar stays exactly as wide as you set it until you pin it.

## Compatibility

- macOS with Tern (plugin manifest schema 1, `sidebar.panel` slot, Luau `tern.*` window API).
- Works with Tern's built-in themes and custom themes, since it only uses Tern CSS variables.
- No external dependencies, no network access, no file system access.

## Development

```bash
# Run the smoke scenario against Tern
tern plugin test .

# Reload after edits
tern plugin reload folder-tabs
```

The scenario files live in `tests/` and use Tern's test DSL (`ready`, `wait`, `click`, `plugins run`). See `AGENTS.md` for architecture notes, conventions and live verification commands.

## Project layout

```
plugin.toml        Plugin manifest
window.luau        Window entry: model, events, commands, rail CSS
ui.luau            Sidebar panel renderer
panel.css          Panel-scoped styles
hide-native.css    Global styles hiding the native tab list
tests/smoke.txt    Smoke scenario
docs/              Mockup images used by this README (SVG sources + PNG exports)
LICENSE            MIT licence
```

## Licence

MIT — see [LICENSE](LICENSE).
