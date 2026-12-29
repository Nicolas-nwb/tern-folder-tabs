--!strict
-- folder-tabs UI bundle: renders the grouped sidebar panel from the window
-- model, patching keyed nodes in place. Clicks send `focus` (a pane id) or
-- `toggle` (a folder cwd) back to the window entry.

local live: { [string]: boolean } = {}
local tags: { [string]: string } = {}
local parents: { [string]: string } = {}
local children: { [string]: { string } } = {}
local classes: { [string]: string } = {}
local texts: { [string]: string } = {}
local icons: { [string]: string } = {}
local bound: { [string]: { [string]: boolean } } = {}
local actions: { [string]: { act: string, value: string } } = {}
local desired: { [string]: boolean } = {}

-- Program names (TabInfo.program) to Tern icon names for recognised apps only.
-- Shells and unknown programs get no icon (no terminal glyph). Only names in
-- Tern's own icon set are used: ui.icon faults on an unknown name.
local PROGRAM_ICONS: { [string]: string } = {
	codex = "app-codex",
	omp = "app-omp",
	claude = "app-claude",
	hermes = "app-hermes",
	vim = "app-vim",
	nvim = "app-vim",
	vi = "app-vim",
	helix = "app-helix",
	hx = "app-helix",
	python = "app-python",
	python3 = "app-python",
	node = "app-node",
	npm = "app-node",
	pnpm = "app-node",
	yarn = "app-node",
	bun = "app-bun",
	deno = "app-deno",
	docker = "app-docker",
	rust = "app-rust",
	cargo = "app-rust",
	go = "app-go",
	java = "app-java",
	ruby = "app-ruby",
	htop = "app-htop",
	btop = "app-btop",
	git = "branch",
	lazygit = "branch",
	file = "file",
	files = "files",
	board = "canvas",
	screen = "monitor",
	carly = "sparkle",
	workplane = "layers",
	lua = "code",
}

local function icon_for_program(program: any): string?
	if type(program) ~= "string" or program == "" then
		return nil
	end
	return PROGRAM_ICONS[string.lower(program)]
end

local function group_icon(collapsed: boolean): string
	return if collapsed then "folder" else "folder-open"
end

local function reset()
	table.clear(live)
	table.clear(tags)
	table.clear(parents)
	table.clear(children)
	table.clear(classes)
	table.clear(texts)
	table.clear(icons)
	table.clear(bound)
	table.clear(actions)
	table.clear(desired)
end

-- One node of the flat declaration list built from the model.
type NodeSpec = {
	key: string,
	parent: string,
	tag: string,
	class: string?,
	text: string?,
	icon: string?,
	action: { act: string, value: string }?,
	middle_close: boolean?,
}

local function bind_event(ui: any, key: string, name: string)
	local events = bound[key]
	if not events then
		events = {}
		bound[key] = events
	end
	if not events[name] then
		events[name] = true
		ui.bind(key, name)
	end
end

local function apply_classes(ui: any, key: string, class: string?)
	local value = class or ""
	if classes[key] ~= value then
		classes[key] = value
		ui.classes(key, value)
	end
end

local function apply_text(ui: any, key: string, text: string?)
	if text == nil then
		return
	end
	if texts[key] ~= text then
		texts[key] = text
		ui.text(key, text)
	end
end

local function apply_icon(ui: any, key: string, icon: string?)
	if icon == nil then
		return
	end
	if icons[key] ~= icon then
		icons[key] = icon
		ui.icon(key, icon)
	end
end

local function render(ui: any, model: any)
	local specs: { NodeSpec } = {}
	local function add(spec: NodeSpec)
		table.insert(specs, spec)
	end

	add({ key = "root", parent = "", tag = "div", class = "ft-root" })
	add({ key = "top", parent = "root", tag = "div", class = "ft-top" })
	add({
		key = "pin",
		parent = "top",
		tag = "button",
		class = if model and model.rail then "ft-pin on" else "ft-pin",
		icon = "pin",
		action = { act = "rail", value = "" },
	})

	local groups = model and model.groups or {}
	for _, group in groups do
		local headKey = "h_" .. tostring(group.key)
		add({
			key = headKey,
			parent = "root",
			tag = "div",
			class = if group.collapsed then "ft-head folded" else "ft-head",
			action = { act = "toggle", value = tostring(group.cwd or "") },
		})
		add({
			key = headKey .. "_i",
			parent = headKey,
			tag = "span",
			class = "ft-ico ft-folder",
			icon = group_icon(group.collapsed == true),
		})
		add({ key = headKey .. "_l", parent = headKey, tag = "span", class = "ft-label", text = tostring(group.label or "") })
		add({ key = headKey .. "_c", parent = headKey, tag = "span", class = "ft-count", text = tostring(group.count or 0) })

		if not group.collapsed then
			for _, tab in group.tabs or {} do
				local rowKey = "r_" .. tostring(tab.key)
				add({
					key = rowKey,
					parent = "root",
					tag = "div",
					class = if tab.active then "ft-row on" else "ft-row",
					action = { act = "focus", value = tostring(tab.pane or "") },
					middle_close = true,
				})
				local progIcon = icon_for_program(tab.program)
				if progIcon then
					add({
						key = rowKey .. "_i",
						parent = rowKey,
						tag = "span",
						class = "ft-ico ft-prog",
						icon = progIcon,
					})
				end
				add({ key = rowKey .. "_g", parent = rowKey, tag = "span", class = "ft-glyph", text = tostring(tab.glyph or "") })
				add({ key = rowKey .. "_b", parent = rowKey, tag = "div", class = "ft-body" })
				add({ key = rowKey .. "_t", parent = rowKey .. "_b", tag = "div", class = "ft-title", text = tostring(tab.title or "") })
				local activity = tab.activity
				if type(activity) == "string" and activity ~= "" then
					add({ key = rowKey .. "_a", parent = rowKey .. "_b", tag = "div", class = "ft-act", text = activity })
				end
			end
		end
	end

	table.clear(desired)
	for _, spec in specs do
		desired[spec.key] = true
		local key = spec.key
		local tag = tags[key]
		local parent = parents[key]
		if not live[key] or tag ~= spec.tag or parent ~= spec.parent then
			if live[key] then
				ui.remove(key)
				live[key] = nil
				tags[key] = nil
				parents[key] = nil
				classes[key] = nil
				texts[key] = nil
				icons[key] = nil
				bound[key] = nil
				children[key] = nil
			end
			ui.el(key, spec.parent, spec.tag)
			live[key] = true
			tags[key] = spec.tag
			parents[key] = spec.parent
			classes[key] = nil
			texts[key] = nil
			icons[key] = nil
			bound[key] = nil
			children[key] = nil
		end
		apply_classes(ui, key, spec.class)
		apply_text(ui, key, spec.text)
		apply_icon(ui, key, spec.icon)
		if spec.action then
			actions[key] = spec.action
			bind_event(ui, key, "click")
			if spec.middle_close then
				bind_event(ui, key, "pointerup")
			end
		else
			actions[key] = nil
		end
	end

	-- Remove nodes the new model no longer declares (their children go with them).
	for key in pairs(live) do
		if not desired[key] then
			local parent = parents[key]
			if parent == nil or parent == "" or desired[parent] then
				ui.remove(key)
			end
			live[key] = nil
			tags[key] = nil
			parents[key] = nil
			classes[key] = nil
			texts[key] = nil
			icons[key] = nil
			bound[key] = nil
			actions[key] = nil
			children[key] = nil
		end
	end

	-- Keep each parent's child order matching the model; move only when needed.
	local want: { [string]: { string } } = {}
	for _, spec in specs do
		local list = want[spec.parent]
		if not list then
			list = {}
			want[spec.parent] = list
		end
		table.insert(list, spec.key)
	end
	for parent, list in want do
		local have = children[parent]
		local same = have ~= nil and #have == #list
		if same then
			for i, key in list do
				if have[i] ~= key then
					same = false
					break
				end
			end
		end
		if not same then
			-- Insert from the last child backwards, each before its next sibling.
			for i = #list, 1, -1 do
				ui.insert(list[i], parent, if i < #list then list[i + 1] else nil)
			end
			children[parent] = table.clone(list)
		end
	end
end

return {
	mount = function(ui: any, model: any)
		reset()
		render(ui, model)
	end,
	update = function(ui: any, model: any)
		render(ui, model)
	end,
	event = function(ui: any, ev: any)
		if ev.ev == "click" then
			if ev.button == "middle" then
				return
			end
			local action = actions[ev.key]
			if action then
				ui.send(ev.key, action.act, action.value)
			end
			return
		end
		if ev.ev == "pointerup" and ev.button == "middle" then
			local action = actions[ev.key]
			if action and action.act == "focus" then
				ui.send(ev.key, "close", action.value)
			end
		end
	end,
	unmount = function(_ui: any)
		reset()
	end,
}
