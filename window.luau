--!strict
-- folder-tabs, window half: mounts a sidebar panel that groups every tab of the
-- window by its working folder. Clicking a row switches to the tab's session
-- (when needed) and focuses its pane; middle-clicking a row closes its tab.
-- A palette command toggles the native tab list back on if the panel ever gets
-- in the way.

local PANEL_ID = "folders"
local REFRESH_MS = 50

-- Folders the user folded in the panel, by cwd.
local collapsed: { [string]: boolean } = {}
-- Whether the native sidebar list is currently replaced by the panel.
local native_hidden = true
-- Whether the sidebar collapses to a slim icon rail that expands on hover.
local rail_on = false
-- Pending coalesced refresh, and whether the mount is still alive.
local refresh_pending = false
local mounted = false
-- Guards against re-entering the mount handler while focusing.
local focusing = false
-- Last model JSON sent, so identical refreshes stay silent.
local last_model = ""

-- FNV-1a 32-bit hash, so UI node keys stay short whatever the folder path.
local function hash(s: string): string
	local h = 2166136261
	for i = 1, #s do
		h = bit32.bxor(h, string.byte(s, i))
		h = (bit32.lshift(h, 24) + h * 403) % 4294967296
	end
	return string.format("%08x", h)
end

local function basename(path: string): string
	if path == "" then
		return "~"
	end
	local name = string.match(path, "([^/]+)/*$")
	if name and name ~= "" then
		return name
	end
	return path
end

-- First grapheme of a title, keeping variation selectors, skin tones and ZWJ
-- sequences attached, for the collapsed rail's icon-only rows.
local function first_glyph(text: string): string
	if text == "" then
		return ""
	end
	local pos = utf8.offset(text, 2) or (#text + 1)
	local endpos = pos - 1
	while pos <= #text do
		local cp = utf8.codepoint(text, pos)
		local nxt = utf8.offset(text, 2, pos) or (#text + 1)
		if cp == 0xFE0F or cp == 0xFE0E or (cp >= 0x1F3FB and cp <= 0x1F3FF) or cp == 0x200D then
			endpos = nxt - 1
			pos = nxt
		else
			break
		end
	end
	return string.sub(text, 1, endpos)
end

local function current_session_id(cx: WindowCx): any
	local cur = cx.sessions:current()
	if type(cur) == "table" then
		return cur.id
	end
	return cur
end

-- The activity line for a pane, from the window's agent rows when one owns it.
local function activity_by_pane(cx: WindowCx): { [number]: string }
	local out: { [number]: string } = {}
	local ok, agents = pcall(function()
		return cx.agents:list()
	end)
	if not ok or type(agents) ~= "table" then
		return out
	end
	for _, agent in agents do
		local pane = agent.pane
		if type(pane) == "number" and out[pane] == nil then
			local state = agent.state
			if state == "working" then
				local text = agent.last_message
				out[pane] = if type(text) == "string" and text ~= "" then text else "Working…"
			elseif state == "waiting_input" then
				local text = agent.last_message
				out[pane] = if type(text) == "string" and text ~= "" then text else "Waiting on you"
			end
		end
	end
	return out
end

local function build_model(cx: WindowCx): any
	local focused = cx.session:focused()
	local cur_id = current_session_id(cx)
	local activity = activity_by_pane(cx)
	local groups: { any } = {}
	local by_cwd: { [string]: any } = {}

	for _, tab in cx.session:tabs() do
		local cwd = tab.cwd or ""
		local group = by_cwd[cwd]
		if not group then
			group = {
				key = "g" .. hash(cwd),
				cwd = cwd,
				label = basename(cwd),
				collapsed = collapsed[cwd] == true,
				count = 0,
				tabs = {},
			}
			by_cwd[cwd] = group
			table.insert(groups, group)
		end

		local title = tab.name
		if type(title) ~= "string" or title == "" then
			title = tab.title
		end
		if type(title) ~= "string" or title == "" then
			title = tab.program
		end
		if type(title) ~= "string" or title == "" then
			title = "Tab " .. tostring(tab.id)
		end

		local line = activity[tab.pane]
		if line == nil and tab.busy then
			line = "running"
		end

		table.insert(group.tabs, {
			key = "t" .. tostring(tab.id),
			id = tostring(tab.id),
			pane = tostring(tab.pane),
			title = title,
			glyph = first_glyph(title),
			activity = line,
			active = tab.pane == focused,
			busy = tab.busy == true,
			session_current = tab.session == cur_id,
			program = tab.program,
		})
		group.count += 1
	end

	return {
		groups = tern.json.array(groups),
		hidden = native_hidden,
		rail = rail_on,
	}
end

local function update_panel(cx: WindowCx)
	if not mounted then
		return
	end
	local model = build_model(cx)
	local encoded = tern.json.encode(model)
	if encoded ~= last_model then
		last_model = encoded
		tern.ui.update(PANEL_ID, model)
	end
end

local schedule_refresh: (number?) -> ()

local function focus_pane(cx: WindowCx, pane: number)
	local target = nil
	for _, tab in cx.session:tabs() do
		if tab.pane == pane then
			target = tab
			break
		end
	end
	if not target then
		return
	end
	if target.session ~= current_session_id(cx) then
		cx.sessions:switch(target.session)
	end
	cx.layout:focus(pane)
end

-- Focus the tab holding pane, then close the active tab so multi-pane tabs go
-- away as a whole, matching the native tab list's close_tab command.
local function close_tab(cx: WindowCx, pane: number)
	local target = nil
	for _, tab in cx.session:tabs() do
		if tab.pane == pane then
			target = tab
			break
		end
	end
	if not target then
		return
	end
	if target.session ~= current_session_id(cx) then
		cx.sessions:switch(target.session)
	end
	cx.layout:focus(pane)
	cx:command("close_tab")
end

local toggle_rail: () -> ()

local function on_activate(action: string, value: string, cx: WindowCx)
	if action == "toggle" then
		collapsed[value] = not collapsed[value]
		update_panel(cx)
		return
	end
	if action == "rail" then
		toggle_rail()
		schedule_refresh(0)
		return
	end
	if (action ~= "focus" and action ~= "close") or focusing then
		return
	end
	local pane = tonumber(value)
	if not pane then
		return
	end
	local run: (WindowCx, number) -> () = if action == "close" then close_tab else focus_pane
	focusing = true
	local ok, err = pcall(run, cx, pane)
	focusing = false
	if not ok then
		tern.log.warn("folder-tabs " .. action .. " failed: " .. tostring(err))
	end
	schedule_refresh(0)
end

-- Icon-rail sheet: shrinks the sidebar to 44px showing only the folder icons
-- of each group; hovering expands it over the content without reflowing the
-- terminal (--vt-room stays 44px). `!important` beats Tern's own sidebar
-- width rules.
local RAIL_CSS = table.concat({
	"html.tabs-v { --vt-room: 44px !important; }",
	"html.tabs-v #sidebar { width: 44px !important; overflow: hidden !important; padding-left: 0 !important; padding-right: 0 !important; transition: width .2s ease; }",
	"html.tabs-v #sidebar:hover { width: var(--vt-w) !important; overflow: visible !important; background: var(--bg-2) !important; box-shadow: 0 0 0 .5px var(--l1), 18px 0 48px -16px rgb(0 0 0 / 30%) !important; }",
	"html.tabs-v #sidebar:not(:hover) > .tn-vt-find { display: none !important; }",
	"html.tabs-v #sidebar:not(:hover) > .tn-vt-grip { display: none !important; }",
	"html.tabs-v #sidebar:not(:hover) .ft-body,",
	"html.tabs-v #sidebar:not(:hover) .ft-prog,",
	"html.tabs-v #sidebar:not(:hover) .ft-label,",
	"html.tabs-v #sidebar:not(:hover) .ft-count { display: none !important; }",
	"html.tabs-v #sidebar:not(:hover) .ft-glyph { display: inline-flex !important; }",
	"html.tabs-v #sidebar:not(:hover) .ft-row { padding: 5px 0 !important; justify-content: center !important; }",
	"html.tabs-v #sidebar:not(:hover) .ft-head { padding: 6px 0 4px !important; justify-content: center !important; }",
	"html.tabs-v #sidebar:not(:hover) .ft-top { justify-content: center !important; padding: 0 !important; }",
	"",
}, "\n")

local function apply_rail_css()
	-- The rail only applies while the plugin panel replaces the native list.
	tern.css("rail", if rail_on and native_hidden then RAIL_CSS else "")
end

toggle_rail = function()
	rail_on = not rail_on
	apply_rail_css()
	schedule_refresh(0)
end

local function apply_native_css()
	if native_hidden then
		-- The manifest sheet hides the native list; an empty override restores it.
		tern.css("native-toggle", "")
	else
		tern.css(
			"native-toggle",
			'#sidebar .tn-vt { display: flex; }\n'
				.. '#sidebar .plugin-mount[data-plugin="folder-tabs"][data-ui="panel"] { display: none; }\n'
		)
	end
	apply_rail_css()
end

-- Mount the panel immediately; the initial model is filled by the first refresh
-- once the window offers a session (entry load has no window cx).
tern.ui.mount(PANEL_ID, {
	ui = "panel",
	slot = "sidebar.panel",
	model = { groups = tern.json.array(), hidden = true },
	event = function(ev, cx)
		on_activate(ev.ev, ev.value or "", cx)
	end,
	closed = function()
		mounted = false
	end,
})
mounted = true

schedule_refresh = function(delay: number?)
	if refresh_pending then
		return
	end
	refresh_pending = true
	tern.timer(delay or REFRESH_MS, function(cx)
		refresh_pending = false
		update_panel(cx)
	end)
end

-- Coalesce bursts of tab/command events into one panel update.
for _, name in ipairs({
	"window_start",
	"tab_created",
	"tab_closed",
	"pane_created",
	"pane_closed",
	"cwd",
	"title",
	"focus",
	"session_ended",
	"agent_state",
	"command_started",
	"command_finished",
}) do
	if name == "window_start" then
		tern.on(name, function(_cx)
			schedule_refresh(0)
		end)
	else
		tern.on(name, function(_ev, _cx)
			schedule_refresh()
		end)
	end
end

tern.command({
	id = "toggle",
	title = "Toggle native tab list",
	description = "Show the native sidebar tab list instead of the folder-grouped panel, or bring the panel back.",
	icon = "folder",
	run = function(_cx)
		native_hidden = not native_hidden
		apply_native_css()
		schedule_refresh(0)
	end,
})

tern.command({
	id = "rail",
	title = "Toggle icon rail",
	description = "Collapse the sidebar to a slim icon rail that expands on hover, or expand it again.",
	icon = "sidebar",
	run = function(_cx)
		rail_on = not rail_on
		apply_rail_css()
		schedule_refresh(0)
	end,
})

-- Fill the panel as soon as the window settles.
tern.timer(0, function(cx)
	update_panel(cx)
end)
