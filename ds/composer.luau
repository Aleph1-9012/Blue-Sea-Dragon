local Button = require("@self/button")
-- Blue Sea Dragon: the template's own controls (+, the microphone, Send, Stop).
local Dragon = require("@self/blue_dragon/dragon")
local Ink = require("@self/blue_dragon/ink")
local Sea = require("@self/blue_dragon/sea")
local Icon = require("@self/icon")
local control = require("@self/control")
local FadeText = require("@self/fade_text")
local Tile = require("@self/tile")
local Dropdown = require("@self/dropdown")
local ModelPicker = require("@self/model_picker")
local Switch = require("@self/switch")
local Menu = require("@self/menu")
local markdown = require("@self/markdown_edit")
local DropOverlay = require("@self/drop_overlay")
local cargo = require("@self/composer_cargo")
local Lightbox = require("@self/lightbox")
local dock = require("@self/composer_dock")
local ask = require("@self/composer_ask")
local mentions = require("@self/composer_mentions")
local locale = require("@self/locale")
local Tooltip = require("@self/tooltip")
local VoiceWave = require("@self/voice_wave").VoiceWave
local context_usage = require("@self/context_usage")
local HoverCard = require("@self/hover_card")
local TextMetrics = require("@self/composer_metrics")
local Draft = require("@self/draft_text")
local Layout = require("@self/composer_layout")
local ComposerMotion = require("@self/composer_motion")
local EditorMenu = require("@self/editor_menu")
local ComposerAtoms = require("@self/composer_atoms")

type ViewGeometry = {
	height: number, header_height: number, tray_inset: number,
	text: { left: number, right: number, top: number, height: number },
	controls: Layout.Controls,
}

export type Usage = context_usage.Usage

export type Device = {
	value: string,
	label: string,
	cloud: boolean?,
	you: boolean?,
	offline: boolean?,
	description: string?,
	disabled: boolean?,
}
export type Notice = {
	tone: ("neutral" | "info" | "success" | "warning" | "danger")?,
	text: string,
	spinner: boolean?,
	action: string?,
	dismissable: boolean?,
	quiet: boolean?,
}
export type Answer = { values: { string }, text: string }
export type Fixed = {
	device: string?,
	name: string?,
	worktree: boolean,
	project: string?,
	hue: string?,
	src: string?,
	emoji: string?,
	cloud: boolean?,
	reach: string?,
}
export type Sizes = { rest: number, target: number, presented: number, active: boolean, ready: boolean, settling: boolean, context: number }
export type Props = {
	on_sizes: ((sizes: Sizes) -> ())?,
	value: State<string>,
	placeholder: (string | Message)?,
	send_with: (() -> string)?,
	-- Keeps the draft measurements across a composer reload.
	keep: string?,
	expanded: (boolean | () -> boolean)?,
	snap: State<number>?,
	running: State<boolean>?,
	access: State<string?>?,
	access_auto: (() -> boolean)?,
	plan: State<boolean>?,
	model: State<string?>,
	effort: State<string?>,
	fast: State<boolean>?,
	options: State<{ [string]: string }>?,
	harnesses: { ModelPicker.Harness } | State<{ ModelPicker.Harness }> | () -> { ModelPicker.Harness },
	models: { ModelPicker.Model } | State<{ ModelPicker.Model }> | () -> { ModelPicker.Model },
	models_loading: (() -> boolean)?,
	model_label: (() -> string?)?,
	default_model: (() -> string?)?,
	accounts: ((harness: string, model: string, provider: string?) -> { ModelPicker.Account }?)?,
	account_group: ((harness: string, provider: string?) -> ModelPicker.AccountGroup?)?,
	on_account: ((harness: string, id: string) -> ())?,
	on_accounts_open: (() -> ())?,
	context: (number | () -> number)?,
	usage: (() -> Usage?)?,
	-- Accepted from Zeron's composer caller. Blue Sea Dragon uses the same footer over artwork.
	over_art: (() -> boolean)?,
	device: State<string?>?,
	devices: ({ Device } | State<{ Device }> | () -> { Device })?,
	checkout: State<string?>?,
	branch: State<string?>?,
	branches: ({ Dropdown.Item } | State<{ Dropdown.Item }> | () -> { Dropdown.Item })?,
	branches_empty: ((query: string) -> Dropdown.Empty)?,
	branch_fixed: (() -> Fixed?)?,
	on_reach: ((reach: string) -> ())?,
	reach: State<string?>?,
	reach_default: (() -> string?)?,
	on_send: ((text: string) -> ())?,
	on_stop: (() -> ())?,
	on_escape: (() -> boolean)?,
	on_attach: (() -> ())?,
	menus_below: (boolean | () -> boolean)?,
	project: State<string?>?,
	projects: ({ Project } | State<{ Project }> | () -> { Project })?,
	on_new_project: (() -> ())?,

	cargo: State<{ cargo.Item }>?,
	on_remove_cargo: ((id: string) -> ())?,
	on_retry_cargo: ((id: string) -> ())?,
	on_open_cargo: ((id: string) -> ())?,
	atoms: State<{ ComposerAtoms.AtomEntry }>?,
	cargo_chip: ((item: cargo.Item) -> ComposerAtoms.ChipSpec?)?,
	on_paste_text: ((text: string) -> boolean)?,
	on_paste_image: (() -> boolean)?,
	on_files: ((files: { any }) -> ())?,
	dropping: State<boolean>?,

	queue: State<{ dock.Queued }>?,
	can_steer: (boolean | () -> boolean)?,
	turn_running: (() -> boolean)?,
	on_queue_send: ((id: string) -> ())?,
	on_queue_edit: ((id: string) -> ())?,
	on_queue_remove: ((id: string) -> ())?,
	on_queue_reorder: ((from: number, to: number) -> ())?,
	on_queue_save: ((id: string) -> ())?,
	on_queue_cancel: ((id: string) -> ())?,
	todos: State<{ dock.Todo }>?,
	on_dismiss_todos: (() -> ())?,
	tasks: State<{ dock.Task }>?,
	on_stop_task: ((id: string) -> ())?,
	on_stop_all: (() -> ())?,
	on_open_task: ((id: string) -> ())?,
	on_answer_task: ((task: string, answer: string) -> ())?,
	tray: State<dock.Tray?>?,
	alerts: State<{ dock.Alert }>?,
	on_alert_action: ((id: string) -> ())?,
	on_dismiss_alert: ((id: string) -> ())?,
	aside: (() -> number?)?,
	on_pill_width: ((w: number?) -> ())?,

	question: State<ask.Question?>?,
	chosen: State<{ [string]: boolean }>?,
	on_pick: ((value: string) -> ())?,
	on_answer: ((answer: Answer) -> ())?,
	on_back: (() -> ())?,
	on_close_question: (() -> ())?,
	approval: State<ask.Approval?>?,
	on_approve: ((scope: "once" | "always") -> ())?,
	on_deny: (() -> ())?,
	can_always: (boolean | () -> boolean)?,

	notice: State<Notice?>?,
	on_notice_action: (() -> ())?,
	on_dismiss_notice: (() -> ())?,
	dictating: State<boolean>?,
	on_dictate: (() -> ())?,
	on_cancel_dictation: (() -> ())?,
	dictation: any?,
	disabled: (boolean | () -> boolean)?,
	mentions: any?,
	narrow: (() -> boolean)?,
	focus: State<number>?,
	toolbar_id: string?,
	drop_overlay: boolean?,
	open_model: State<number>?,
	model_open: State<boolean>?,
	mention_enabled: ((trigger: string) -> boolean)?,
	on_mention: ((item: any, trigger: string, token: string) -> ())?,
	mention_empty: { [string]: string }?,
	draft_key: (() -> any)?,
	mention_sections: { [string]: { { id: string, label: any } } }?,
}

local PROJECT_MIN, PROJECT_MAX, BRANCH_MAX, BRANCH_FLOOR = 44, 140, 180, 36
-- Minimum and maximum widths for the device name.
local DEVICE_MAX, DEVICE_MIN = 120, 36
local PLACE_CHEVRON = 14
local CHIP_H, CHIP_RADIUS = 24, "$radius.lg"
local DIVIDER_H = 7
local LIFT = "$zeron.space.hair"
local function head_gap(): number
	local v = ui.theme.get("zeron.composer.chip.below")
	return if type(v) == "number" then v else 12
end
local NARROW = 480
local VOICE_LIMIT, VOICE_WARN = 60, 10

local function read<T>(v: T | () -> T): T
	return if type(v) == "function" then (v :: () -> T)() else v :: T
end

local function worded(t: { [string]: any }, words: { [string]: string }): any
	local out = table.clone(t)
	for field, key in words do
		out[field] = locale.s(key)
	end
	return out
end

local function ACCESS(auto: boolean, chosen: string?): { Dropdown.Item }
	local items = {
		worded({ value = "supervised", icon = "access-supervised" }, {
			label = "ds.composer.access.supervised",
			description = "ds.composer.access.supervised_hint",
		}),
		worded({ value = "edits", icon = "access-edits" }, {
			label = "ds.composer.access.edits",
			description = "ds.composer.access.edits_hint",
		}),
	}
	if auto or chosen == "auto" then
		table.insert(items, worded({ value = "auto", icon = "shield-check", disabled = not auto }, {
			label = if auto then "ds.composer.access.auto" else "ds.composer.access.auto_unavailable",
			description = if auto then "ds.composer.access.auto_hint" else "ds.composer.access.auto_unavailable_hint",
		}))
	end
	table.insert(items, worded({ value = "full", icon = "access-full" }, {
		label = "ds.composer.access.full",
		description = "ds.composer.access.full_hint",
	}))
	return items
end

local function plan_row(plan: State<boolean>): Node
	local row: ContainerProps = {
		on_click = function()
			plan:toggle()
		end,
		Menu.glyph("map-arrow-right"),
		ui.column {
			grow = 1,
			min_w = 0,
			gap = "$zeron.space.hair",
			ui.text {
				locale.t("ds.composer.plan.mode"),
				text_size = "$font.size.md",
				line_height = "$font.line.md",
				weight = "$font.weight.medium",
				color = "$text.primary",
			},
			ui.text {
				locale.t("ds.composer.plan.hint"),
				text_size = "$font.size.sm",
				line_height = "$font.line.sm",
				color = "$text.tertiary",
				wrap = true,
			},
		},
		ui.div { self = "center", Switch { value = plan, label = locale.t("ds.composer.plan.mode") :: any } },
	}
	Menu.look(row, true)
	return ui.row(row)
end

type Choice = Dropdown.Item

local function CHECKOUTS(): { Choice }
	return {
	worded({ value = "local", icon = "folder" }, {
		label = "ds.composer.checkout.local",
		description = "ds.composer.checkout.local_hint",
	}),
	worded({ value = "worktree", icon = "worktree" }, {
		label = "ds.composer.checkout.worktree",
		description = "ds.composer.checkout.worktree_hint",
	}),
	}
end

local function REACHES(): { Choice }
	return {
	worded({ value = "devices", icon = "monitor" }, {
		label = "ds.composer.reach.devices",
		description = "ds.composer.reach.devices_hint",
	}),
	worded({ value = "isolated", icon = "shield-check" }, {
		label = "ds.composer.reach.isolated",
		description = "ds.composer.reach.isolated_hint",
	}),
	}
end

local glyph = Menu.glyph

local function list_of(given: any): any
	if type(given) == "function" then
		local call: () -> any = given
		return call()
	elseif type(given) == "userdata" then
		local state: State<any> = given
		return state:get()
	end
	return given or {}
end

local function choice_mark(current: () -> Choice, ink: string?): Node
	return ui.presence(function(): string
		local c = current()
		return if c.hue or c.src or c.emoji then "tile" else "icon"
	end, function(kind: string): Node
		if kind == "tile" then
			return Tile {
				label = function(): string?
					return current().label
				end,
				hue = function(): string?
					return current().hue
				end,
				src = function(): string?
					return current().src
				end,
				emoji = function(): string?
					return current().emoji
				end,
				project = function(): string?
					return (current() :: any).project
				end,
				size = 18,
			}
		end
		return glyph(function(): Icon.Name
			return current().icon or "monitor"
		end, ink)
	end)
end

local function fixed_row(label: Message, current: () -> Choice): Node
	return ui.menu_item(Menu.look {
		label = label,
		disabled = true,
		cursor = "default",
		hover = {},
		active = {},
		choice_mark(current, "$text.disabled"),
		FadeText {
			function()
				return current().label
			end,
			text_size = "$font.size.md",
			color = "$text.disabled",
			grow = 1,
		},
	})
end

local function submenu(
	corridor: Menu.Corridor,
	label: Message,
	value: State<string?>,
	choices: { Choice } | () -> { Choice },
	fallback: number | () -> number,
	search: string?,
	actions: { Dropdown.Action }?,
	unlisted: ({ Choice } | () -> { Choice })?,
	on_choose: ((v: string) -> ())?
): Node
	local current_state = ui.computed(function(): Choice
		local v = value:get()
		local listed = list_of(choices) :: { Choice }
		for _, c in listed do
			if c.value == v then
				return c
			end
		end
		if unlisted then
			for _, c in list_of(unlisted) :: { Choice } do
				if c.value == v then
					return c
				end
			end
		end
		local at: number = if type(fallback) == "function" then fallback() else fallback
		return listed[at] or listed[1] or { value = "", label = "" }
	end)
	local function current(): Choice
		return current_state:get()
	end
	return Dropdown {
		corridor = corridor,
		on_choose = on_choose,
		value = value,
		items = choices,
		actions = actions,
		label = label :: any,
		search = search or false,
		width = 260,
		submenu = true,
		placement = { side = "right", align = "start", offset = 7 },
		trigger = function(menu: Dropdown.Menu): Node
			return ui.menu_item(Menu.look {
				label = label,
				bg = function()
					return if menu.open:get() then "$hover" else "#00000000"
				end,
				on_mount = menu.on_mount,
				on_click = menu.on_click,
				on_hover = menu.on_hover,
				on_pointer_move = menu.on_pointer_move,
				choice_mark(current),
				FadeText {
					function()
						return current().label
					end,
					text_size = "$font.size.md",
					color = "$text.primary",
					grow = 1,
				},
				ui.show(function()
					return current().warn == true
				end, ui.div {
					self = "center",
					shrink = 0,
					color = "$warning",
					Icon { name = "wifi-off", size = 12 },
				}),
				Menu.chevron(),
			})
		end,
	}
end

export type Project = {
	value: string,
	label: string,
	hue: string?,
	src: string?,
	emoji: string?,
	warn: boolean?,
	disabled: boolean?,
	description: string?,
	plain: boolean?,
}
local NO_PROJECT = "none"

local function on_cloud(device: State<string?>?, devices: any): boolean
	if not device or not devices then
		return false
	end
	local chosen = device:get()
	for _, d in list_of(devices) :: { Device } do
		if d.value == chosen then
			return d.cloud == true
		end
	end
	return false
end

local function work_in(
	corridor: Menu.Corridor,
	project: State<string?>?,
	projects: ({ Project } | State<{ Project }> | () -> { Project })?,
	on_new_project: (() -> ())?,
	checkout: State<string?>?,
	device: State<string?>?,
	devices: ({ Device } | State<{ Device }> | () -> { Device })?,
	reach: State<string?>?,
	reach_default: (() -> string?)?
): Node
	local rows: { Node } = {
		Menu.Heading { locale.t("ds.composer.work_in") },
	}
	if device and devices then
		local choices_state = ui.computed(function(): { Choice }
			local out: { Choice } = {}
			for _, d in list_of(devices) :: { Device } do
				local icon: Icon.Name = if d.cloud then "cloud" else "monitor"
				table.insert(out, {
					value = d.value,
					label = d.label,
					icon = icon,
					tag = if d.you then locale.s("ds.composer.device.you") else nil,
					warn = d.offline,
					description = d.description,
					disabled = d.disabled,
				})
			end
			return out
		end)
		local function choices(): { Choice }
			return choices_state:get()
		end
		table.insert(
			rows,
			ui.show(function(): boolean
				return #(list_of(devices) :: { Device }) > 0
			end, submenu(corridor, locale.t("ds.composer.device.label"), device, choices, 1, locale.s("ds.composer.device.search")))
		)
	end
	if project and projects then
		local choices_state = ui.computed(function(): { Choice }
			local out: { Choice } = {}
			for _, p in list_of(projects) :: { Project } do
				local icon: Icon.Name? = if p.hue or p.src or p.emoji then nil else "folder"
				table.insert(out, {
					value = p.value,
					label = p.label,
					hue = p.hue,
					src = p.src,
					emoji = p.emoji,
					icon = icon,
					warn = p.warn,
					disabled = p.disabled,
					description = p.description,
				})
			end
			return out
		end)
		local function choices(): { Choice }
			return choices_state:get()
		end
		local p = project
		table.insert(
			rows,
			submenu(corridor, locale.t("ds.composer.project.label"), project, choices, 1, locale.s("ds.composer.project.search"), {
				worded({
					icon = "close",
					on_click = function()
						p:set(NO_PROJECT)
					end,
					shown = function(): boolean
						return not on_cloud(device, devices)
					end,
				}, { label = "ds.composer.project.none_action" }),
				worded({ icon = "plus", on_click = on_new_project }, { label = "ds.composer.project.new" }),
			}, function(): { Choice }
				return { worded({ value = NO_PROJECT, icon = "folder" }, { label = "ds.composer.project.none" }) }
			end)
		)
	end
	if checkout then
		local function plain(): boolean
			if not project or not projects then
				return false
			end
			local v = project:get()
			for _, pr in list_of(projects) :: { Project } do
				if pr.value == v then
					return pr.plain == true
				end
			end
			return false
		end
		table.insert(
			rows,
			ui.show(function(): boolean
				return (project == nil or project:get() ~= NO_PROJECT) and not plain() and not on_cloud(device, devices)
			end, submenu(corridor, locale.t("ds.composer.checkout.label"), checkout, CHECKOUTS, 2))
		)
	end
	if reach and reach_default then
		table.insert(
			rows,
			ui.show(function(): boolean
				return on_cloud(device, devices) and reach_default() ~= nil
			end, submenu(corridor, locale.t("ds.composer.reach.label"), reach, REACHES, function(): number
				return if reach_default() == "isolated" then 2 else 1
			end))
		)
	end
	return ui.column { w_full = true, gap = "$zeron.list.gap", table.unpack(rows) }
end

local function fixed_work_in(corridor: Menu.Corridor, fixed: () -> Fixed?, on_reach: ((reach: string) -> ())?): Node
	local f_state = ui.computed(function(): Fixed
		return fixed() or { worktree = false }
	end)
	local function f(): Fixed
		return f_state:get()
	end
	local rows: { Node } = {
		Menu.Heading { locale.t("ds.composer.work_in") },
		ui.show(function(): boolean
			return f().device ~= nil
		end, fixed_row(locale.t("ds.composer.device.label"), function(): Choice
			local it = f()
			return { value = it.device or "", label = it.device or "", icon = if it.cloud then "cloud" else "monitor" }
		end)),
		fixed_row(locale.t("ds.composer.project.label"), function(): Choice
			local it = f()
			if it.project then
				return { value = it.project, label = it.project, hue = it.hue, src = it.src, emoji = it.emoji }
			end
			return worded({ value = NO_PROJECT, icon = "folder" }, { label = "ds.composer.project.none" })
		end),
		ui.show(function(): boolean
			local it = f()
			return it.project ~= nil and not it.cloud
		end, fixed_row(locale.t("ds.composer.checkout.label"), function(): Choice
			return CHECKOUTS()[if f().worktree then 2 else 1]
		end)),
	}
	if on_reach then
		local reach = ui.use_state(nil :: string?)
		ui.effect(function()
			local now = f().reach
			if reach:peek() ~= now then
				reach:set(now)
			end
		end)
		table.insert(
			rows,
			ui.show(function(): boolean
				return f().cloud == true and f().reach ~= nil
			end, submenu(corridor, locale.t("ds.composer.reach.label"), reach, REACHES, 1, nil, nil, nil, on_reach))
		)
	end
	return ui.column { w_full = true, gap = "$zeron.list.gap", table.unpack(rows) }
end

-- The context's air bubble (Blue Sea Dragon; ds/context_usage), the dragon's
-- float: a control's square, washed under the pointer as the controls
-- beside it are. Given what the context holds, it opens the card above
-- (below, with the menus below) as the pointer rests on it or the keys
-- reach it. In its corner (`cornered`), how full it is shows beside it
-- under the pointer (over the draft, taking no room of it).
local BUBBLE_BOX = 28
local function bubble_of(used: number | () -> number, usage: (() -> Usage?)?, side: () -> string, cornered: boolean): Node
	local function fraction(): number
		if usage then
			return context_usage.fraction(usage()) or 0
		end
		return math.clamp(if type(used) == "function" then used() else used, 0, 1)
	end
	local function known(): boolean
		return if usage then context_usage.fraction(usage()) ~= nil else true
	end
	local hovered = ui.use_state(false)
	local function build(at: string?): Node
		local bubble = ui.row {
			id = "composer-context",
			w = BUBBLE_BOX,
			h = BUBBLE_BOX,
			shrink = 0,
			items = "center",
			justify = "center",
			rounded = "$radius.md",
			hover = { bg = "$hover" },
			on_hover = function(inside: boolean)
				hovered:set(inside)
			end,
			focusable = usage ~= nil,
			label = locale.t("ds.composer.context_used"),
			tooltip = if usage then context_usage.Card { usage = usage } else nil,
			tooltip_placement = if at then { side = at, align = "end", offset = 8 } else nil,
			tooltip_delay = 150,
			context_usage.Bubble {
				fraction = fraction,
				usage = usage,
				hover = function(): boolean
					return hovered:get()
				end,
			},
		}
		if not cornered then
			return bubble
		end
		return ui.row {
			items = "center",
			gap = "$space.1",
			ui.show(known, ui.text {
				function(): string
					return locale.s("ds.composer.context.percent", { n = math.floor(fraction() * 100 + 0.5) })
				end,
				tabular = true,
				pointer_events = "none",
				text_size = "$font.size.xs",
				weight = "$font.weight.medium",
				color = function(): string
					return context_usage.ink(fraction())
				end,
				opacity = ui.tween(ui.computed(function(): number
					return if hovered:get() then 1 else 0
				end), { duration = 220 }),
			}),
			bubble,
		}
	end
	if not usage then
		return build(nil)
	end
	return ui.presence(side, build)
end

-- Blue Sea Dragon: the egg string (ds/blue_dragon/sea), by the air bubble: what is left of
-- the plan's windows, the week on its outer turn, the session inside, wet
-- ink for what is left. Rested on, or reached by the keys, a card says how
-- much of each is left, the string large at its head and the least left
-- large beside it (peach from a fifth, coral from a tenth).
local function eggs_of(windows: () -> { ModelPicker.Window }?, side: () -> string): Node
	local function left(week: boolean): number?
		local ws = windows() or {}
		for _, w in ws do
			if w.week == week then
				return w.left
			end
		end
		-- (Two windows, neither said to be a week's: the second is.)
		if week and #ws >= 2 then
			return ws[2].left
		end
		return nil
	end
	local function week(): number?
		return left(true)
	end
	local function session(): number?
		return left(false)
	end
	local function least(): number
		local l = 1
		for _, w in windows() or {} do
			l = math.min(l, w.left)
		end
		return l
	end
	local function percent(f: number): string
		return locale.s("ds.composer.context.percent", { n = math.floor(f * 100 + 0.5) })
	end
	local function ink(f: number, calm: string): string
		return if f <= 0.1 then "$danger" elseif f <= 0.2 then "$zeron.ink.peach" else calm
	end
	-- A window's line: its name (a session's hours said as one), how much
	-- is left.
	local function line(i: number): Node
		local function it(): ModelPicker.Window?
			local ws = windows()
			return if ws then ws[i] else nil
		end
		return ui.show(function(): boolean
			return it() ~= nil
		end, ui.row {
			w_full = true,
			gap = "$space.2",
			ui.text {
				function(): string
					local w = it()
					if not w then
						return ""
					end
					return if string.match(w.label, "^%d+%s*h$") then `Session ({w.label})` else w.label
				end,
				grow = 1,
				min_w = 0,
				text_size = "$font.size.sm",
				line_height = "$font.line.sm",
				color = "$text.tertiary",
			},
			ui.text {
				function(): string
					local w = it()
					return if w then `{percent(w.left)} left` else ""
				end,
				shrink = 0,
				tabular = true,
				text_size = "$font.size.sm",
				line_height = "$font.line.sm",
				color = function(): string
					local w = it()
					return ink(if w then w.left else 1, "$text.secondary")
				end,
			},
		})
	end
	local hovered = ui.use_state(false)
	local function card(): Node
		return HoverCard.Card {
			id = "composer-limits-card",
			w = 240,
			p = "$space.1",
			gap = 0,
			ui.row {
				pl = ui.raw(6, "the string's coil in from the card's edge, as the bubble's rim is"),
				pr = "$space.2",
				pt = "$space.2",
				pb = ui.raw(6, "the head's foot, as the context card's"),
				gap = "$space.3",
				items = "center",
				-- (Its coil sways while the pointer is on the mark, as the
				-- card shows: built with the row, it would otherwise run.)
				Sea.Eggs {
					week = week,
					session = session,
					box = 60,
					moving = function(): boolean
						return hovered:get()
					end,
				},
				ui.column {
					gap = ui.raw(2, "the heading over its figure"),
					ui.text {
						"Usage left",
						text_size = "$font.size.xs",
						color = "$text.tertiary",
					},
					ui.text {
						function(): string
							return percent(least())
						end,
						tabular = true,
						text_size = ui.raw(22, "the card's one large figure, as the context card's"),
						weight = "$font.weight.medium",
						color = function(): string
							return ink(least(), "$text.primary")
						end,
					},
				},
			},
			ui.column {
				px = "$space.2",
				pt = ui.raw(2, "the lines close under the head"),
				pb = "$space.2",
				gap = ui.raw(2, "between the windows' lines"),
				line(1),
				line(2),
				line(3),
			},
		}
	end
	return ui.presence(side, function(at: string): Node
		return ui.row {
			id = "composer-limits",
			w = BUBBLE_BOX,
			h = BUBBLE_BOX,
			shrink = 0,
			items = "center",
			justify = "center",
			rounded = "$radius.md",
			hover = { bg = "$hover" },
			on_hover = function(inside: boolean)
				hovered:set(inside)
			end,
			focusable = true,
			label = "Usage left",
			tooltip = card(),
			tooltip_placement = { side = at, align = "end", offset = 8 },
			tooltip_delay = 150,
			Sea.Eggs {
				week = week,
				session = session,
				hover = function(): boolean
					return hovered:get()
				end,
			},
		}
	end)
end

type Place = {
	device: (() -> string?)?,
	project: () -> Project?,
	in_project: () -> boolean,
	branch: () -> string,
	glyph: () -> Icon.Name?,
	folded: () -> boolean,
	-- (Blue Sea Dragon) The pointer on its chip: Velella rocks.
	hover: (() -> boolean)?,
}
local function place_line(p: Place): { Child }
	local function has_project(): boolean
		return p.project() ~= nil
	end
	local function name(): string
		local pr = p.project()
		return if pr then pr.label else locale.s("ds.composer.project.none")
	end
	local function unfolded(): boolean
		return not p.folded()
	end
	local natural, branch_natural, device_natural = ui.ref(), ui.ref(), ui.ref()
	local function device_name(): string
		return if p.device then p.device() or "" else ""
	end
	local function has_device(): boolean
		return device_name() ~= ""
	end
	local function branch_min(): number
		return math.min(BRANCH_FLOOR, math.ceil(branch_natural.width or BRANCH_FLOOR))
	end
	local function lead(): string
		return if p.in_project() then p.glyph() or "folder" else "folder"
	end
	return {
		ui.text {
			name,
			literal = true,
			ref = natural,
			absolute = true,
			left = 0,
			top = 0,
			opacity = 0,
			pointer_events = "none",
			aria_hidden = true,
		},
		ui.text {
			p.branch,
			literal = true,
			ref = branch_natural,
			absolute = true,
			left = 0,
			top = 0,
			opacity = 0,
			pointer_events = "none",
			aria_hidden = true,
		},
		ui.text {
			device_name,
			literal = true,
			ref = device_natural,
			absolute = true,
			left = 0,
			top = 0,
			opacity = 0,
			pointer_events = "none",
			aria_hidden = true,
		},
		-- Blue Sea Dragon: Velella leads, the by-the-wind sailor the dragon drifts
		-- among (rocking under the pointer); where it runs off the branch (a
		-- worktree's glyph, Cloud's) follows it. A local checkout's folder,
		-- or no project's, it says alone.
		Sea.Velella { hover = p.hover, box = 20 },
		ui.show(function(): boolean
			return lead() ~= "folder"
		end, ui.presence(lead, function(kind: string): Node
			return ui.div { class = `place-lead-{kind}`, Icon { name = kind :: Icon.Name, size = 12 } }
		end, { shrink = 0, w = 12, h = 12, items = "center", justify = "center", id = "composer-place-lead" })),
		ui.show(function(): boolean
			return unfolded() and has_device()
		end, ui.row {
			shrink = 1,
			min_w = function(): number
				return PLACE_CHEVRON + math.min(DEVICE_MIN, math.ceil(device_natural.width or DEVICE_MIN))
			end :: any,
			gap = "$space.1",
			items = "center",
			FadeText {
				device_name,
				roll = true,
				id = "composer-place-device",
				mb = LIFT,
				max_w = DEVICE_MAX,
				shrink = 1,
				fade = 16,
			},
			ui.div {
				shrink = 0,
				color = "$text.disabled",
				aria_hidden = true,
				Icon { name = "alt-arrow-right-bold", size = 10 },
			},
		}),
		ui.show(function(): boolean
			return unfolded() and (has_project() or not p.in_project())
		end, FadeText {
			name,
			roll = true,
			id = "composer-place-project",
			mb = LIFT,
			min_w = function(): number
				return math.min(PROJECT_MIN, math.ceil(natural.width or PROJECT_MIN))
			end :: any,
			max_w = PROJECT_MAX,
			shrink = 1,
			fade = 16,
		}),
		ui.show(function(): boolean
			return unfolded() and p.in_project()
		end, ui.row {
			shrink = 1000,
			min_w = function(): number
				return (if has_project() then 14 else 0) + branch_min()
			end :: any,
			overflow = "hidden",
			gap = "$space.1",
			items = "center",
			ui.show(has_project, ui.div {
				shrink = 0,
				color = "$text.disabled",
				aria_hidden = true,
				Icon { name = "alt-arrow-right-bold", size = 10 },
			}),
			FadeText {
				p.branch,
				roll = true,
				id = "composer-place-branch",
				mb = LIFT,
				min_w = branch_min :: any,
				max_w = BRANCH_MAX,
				shrink = 1,
				fade = 16,
			},
		}),
	}
end

local VOICE = ui.shader([[
fn fill(input: FillInput) -> vec4<f32> {
 let ink = input.params[0];
 let n = floor(input.size.x / 4.0);
 let x = input.p.x / input.size.x * n;
 let i = floor(x);
 let fx = fract(x);
 if (fx < 0.2 || fx > 0.8) { return vec4(0.0); }
 let t = input.time;
 let a1 = 0.5 + 0.5 * sin(i * 1.71 + t * 7.3);
 let a2 = 0.5 + 0.5 * sin(i * 0.37 - t * 2.9 + 1.3);
 let env = 0.55 + 0.45 * sin(t * 1.9 + i * 0.11);
 let h = 0.12 + 0.88 * a1 * a2 * env;
 let y = abs(input.p.y / input.size.y - 0.5) * 2.0;
 let a = clamp((h - y) * input.size.y * 0.5 * input.scale, 0.0, 1.0);
 return vec4(ink.rgb, ink.a * a);
}
]], { fps = 30 })

local lightboxes = 0

return ui.component(function(props: Props): Node
	local value = props.value
	local running = props.running
	local spoken = props.dictation
	if spoken then
		props.dictating, props.on_cancel_dictation = spoken.dictating, spoken.cancel
	end
	local field = if spoken then spoken.editor else ui.ref()
	local pill = ui.ref()

	local function kept<T>(key: string, initial: T): State<T>
		return if props.keep then ui.state(`composer:{props.keep}:{key}`, initial) else ui.use_state(initial)
	end
	local pill_w = kept("pill_w", 0)
	-- (Blue Sea Dragon: the room the open text leaves the air bubble at its top
	-- right; set below, once what it reads is made.)
	local corner_room: (() -> number)? = nil
	local metrics = TextMetrics.use {
		value = value,
		keep = props.keep,
		editor = field,
		width = function(peek: boolean?): number
			return Layout.measurement(if peek then pill_w:peek() else pill_w:get(), if corner_room then corner_room() else 0).width
		end,
		estimate = function(line_height: number): Layout.Sample?
			local line = ui.theme.get("zeron.composer.line")
			if type(line) == "number" and math.abs(line - line_height) > 0.01 then
				return nil
			end
			local capped = Layout.capped_lines(line_height)
			return Layout.estimate_lines(1 + #value:find("\n", { limit = capped - 1 }), line_height)
		end,
	}
	local head_h_seen = kept("head_h", 0)
	local function measure(into: State<number>, axis: "w" | "h"): (size: Size, _el: Element) -> ()
		return function(size: Size, _el: Element)
			local v = if axis == "w" then size.w else size.h
			if math.abs(into:peek() - v) >= 0.5 then
				into:set(v)
			end
		end
	end

	local function has_text(): boolean
		return Draft.has_text(value)
	end
	local function disabled(): boolean
		return read(props.disabled) == true
	end
	local function access_blocked(): boolean
		return props.access ~= nil
			and props.access_auto ~= nil
			and props.access:get() == "auto"
			and not props.access_auto()
	end
	local function dictating(): boolean
		return props.dictating ~= nil and props.dictating:get()
	end
	local function question(): ask.Question?
		return if props.question then props.question:get() else nil
	end
	local function approval(): ask.Approval?
		return if props.approval then props.approval:get() else nil
	end
	local function asking(): boolean
		return question() ~= nil or approval() ~= nil
	end
	local function has_cargo(): boolean
		return props.cargo ~= nil and #props.cargo:get() > 0
	end
	local function picked(): number
		local n = 0
		if props.chosen then
			for _, on in props.chosen:get() do
				if on then
					n += 1
				end
			end
		end
		return n
	end
	local function can_answer(): boolean
		return picked() > 0 or has_text()
	end
	local function answer()
		local q = question()
		if not q or not can_answer() then
			return
		end
		local values: { string } = {}
		if props.chosen then
			for _, o in q.options do
				if props.chosen:peek()[o.value] then
					table.insert(values, o.value)
				end
			end
		end
		if props.on_answer then
			props.on_answer({ values = values, text = value:peek() })
		end
		value:set("")
	end
	-- Blue Sea Dragon: as a message goes, ink runs up from the dragon's body into
	-- Send's hub, holds a moment, and dries (ds/blue_dragon/ink's M.body, its stalk).
	local risen, carried, carry = Ink.pulse(260, 220, 700)
	local function send()
		if spoken and spoken.before_send() then
			return
		end
		local text = value:peek()
		if asking() then
			answer()
			return
		end
		if not string.find(text, "%S") and not has_cargo() then
			return
		end
		if access_blocked() then
			return
		end
		if props.on_send then
			props.on_send(text)
		end
		carry()
		value:set("")
	end
	if spoken then
		spoken.send = send
	end
	local function stopping(): boolean
		return running ~= nil and running:get() and not has_text() and not has_cargo() and not asking() and not dictating()
	end

	local m = mentions.use {
		field = field,
		value = value,
		atoms = props.atoms,
		sources = props.mentions or {},
		enabled = props.mention_enabled,
		empty = props.mention_empty,
		on_choose = props.on_mention,
		key = props.draft_key,
		sections = props.mention_sections,
		in_view = function(): boolean
			return (pill_w:get() or 0) > 0
		end,
	}
	if props.atoms then
		local atoms_state = props.atoms
		ComposerAtoms.bind_editor(atoms_state, field)
		ui.effect(function()
			local _ = ui.theme.current:get()
			local cur = ComposerAtoms.live(atoms_state)
			if #cur > 0 then
				atoms_state:set(ComposerAtoms.restyle(cur))
			end
		end)
	end
	if props.focus then
		local focus = props.focus
		ui.effect(function()
			if focus:get() <= 0 then
				return
			end
			local el = field:peek()
			if el then
				el:focus()
				local n = #value:peek()
				el:set_selection_bytes(n, n)
			end
		end)
	end

	local narrow = props.narrow or function(): boolean
		local w = pill_w:get()
		return (if w > 0 then w else 1000) < NARROW
	end

	-- Blue Sea Dragon: the card's corner is small, but its controls sit where
	-- the round pill set them (an inset of 14 from its sides and foot, as
	-- on the one line): the corner the layout nests them in never goes
	-- under the pill's.
	local CONTROL_CORNER = 28
	-- Half Send's width (ds/blue_dragon/sea's CONTROL): where its middle is.
	local SEND_HALF = 14

	-- Blue Sea Dragon: what the one line holds at its sides, as fixed widths. On
	-- one line the chips are their marks alone, each a control's square, so
	-- nothing has to be measured, and what an open row measures never feeds
	-- back into whether it opens: on the left +, then the access mode's
	-- sting (Plan's rhinophores beside it while it's on); on the right the
	-- air bubble, the egg string, the microphone and Send. (The model is under the divider,
	-- at the strip's end.)
	local CONTROL = Sea.CONTROL
	local STING_PLAN, LEAD_GAP = 44, 2
	local function plan_on(): boolean
		return props.plan ~= nil and props.plan:get() == true
	end
	local function row_gap(): number
		local _ = ui.theme.current:get()
		return (ui.theme.get("space.2") :: number?) or 8
	end
	-- Whether the context's air bubble shows: with a window to be full of
	-- (or a fill given outright).
	local function bubble_shown(): boolean
		if props.usage then
			local u = (props.usage :: () -> Usage?)()
			return u ~= nil and u.window ~= nil and u.window > 0
		end
		return props.context ~= nil
	end
	-- The plan's windows of the account in use, as the model picker hands
	-- them over: the egg string shows by the air bubble while there are any.
	local limits = ui.use_state(nil :: { ModelPicker.Window }?)
	local function limits_shown(): boolean
		local l = limits:get()
		return l ~= nil and #l > 0
	end
	-- Its corner, the open text's top right, kept while no header is there.
	local BUBBLE_CORNER, BUBBLE_TOP = 28, 10
	corner_room = function(): number
		return if bubble_shown() and not has_cargo() and not asking() then BUBBLE_CORNER else 0
	end
	local function compact_leading(): number
		if not props.access then
			return CONTROL
		end
		return CONTROL + LEAD_GAP + (if plan_on() then STING_PLAN else CONTROL)
	end
	local function compact_trailing(): number
		local g = row_gap()
		return (if bubble_shown() then CONTROL + g else 0) + (if limits_shown() then CONTROL + g else 0) + CONTROL * 2 + g
	end

	local previous_text_expanded = ui.use_state(read(props.expanded) == true)
	local function layout_input(): Layout.Input
		local _ = ui.theme.current:get()
		return {
			width = pill_w:get(),
			sample = metrics.sample:get(),
			trailing_width = compact_trailing(),
			leading_width = compact_leading(),
			corner = if corner_room then corner_room() else 0,
			control_corner = math.max(control.nest("$zeron.composer.radius", Layout.BORDER), CONTROL_CORNER),
			header_height = head_h_seen:get(),
			header_gap = head_gap(),
			expanded = read(props.expanded) == true,
			cargo = has_cargo(),
			asking = asking(),
			dictating = dictating(),
			multiline = Draft.multiline(value),
		}
	end
	local target_geometry = ui.use_state(Layout.calculate(layout_input(), previous_text_expanded:peek()))
	ui.effect(function()
		local next = Layout.calculate(layout_input(), previous_text_expanded:peek())
		ui.batch(function()
			previous_text_expanded:set(next.next_text_expanded)
			if not Layout.same_target(target_geometry:peek(), next) then
				target_geometry:set(next)
			end
		end)
	end)
	ui.effect(function()
		local w = pill.width
		if w ~= nil and math.abs(pill_w:peek() - w) >= 0.5 then
			pill_w:set(w)
		end
	end)
	local settlement = ui.computed(function()
		local metrics_now = metrics.result:get()
		local actual = pill.height
		return { revision = metrics_now.revision,
			status = if metrics_now.status == "ready" and actual ~= nil
				and math.abs(actual - target_geometry:get().height) < 0.5 then "ready" else "pending" }
	end)
	local transition = ComposerMotion.use(target_geometry, props.snap, settlement)
	local frame_geometry = transition.frame
	local editor_height = ui.computed(function(): number
		return ComposerMotion.editor_height(
			frame_geometry:get(),
			transition.destination:get(),
			metrics.pending:get(),
			pill_w:peek()
		)
	end)
	local editor_width = ui.computed(function(): Length
		local g = frame_geometry:get()
		local dest = transition.destination:get()
		local live = if math.abs(g.text.left - dest.text.left) > 0.01
			or math.abs(g.text.right - dest.text.right) > 0.01
			then pill_w:get()
			else nil
		return ComposerMotion.editor_width(g, dest, live) or "100%"
	end)
	local view_geometry = ui.computed(function(): ViewGeometry
		local g = frame_geometry:get()
		local clip_h = ComposerMotion.clip_height(g, transition.destination:get())
		return { height = g.height, header_height = g.header_height,
			text = { left = g.text.left, right = g.text.right, top = g.text.top, height = clip_h },
			controls = g.controls, tray_inset = g.tray_inset }
	end)
	local function presented(select: (ViewGeometry) -> number): () -> number
		return function(): number
			return select(view_geometry:get())
		end
	end

	local attach = ui.show(dictating, Dragon.quiet {
		label = locale.t("ds.composer.cancel_dictation"),
		on_click = props.on_cancel_dictation,
		Icon { name = "close", size = 16 },
	}, Dragon.quiet {
		label = locale.t("ds.composer.attach"),
		disabled = disabled,
		on_click = props.on_attach,
		Icon { name = "plus", size = 18 },
	})
	local function side(): string
		local below = props.menus_below
		local on = if type(below) == "function" then below() else below == true
		return if on then "bottom" else "top"
	end
	-- Blue Sea Dragon: the access mode sits on the pill's own row. On one line
	-- it is its sting alone; opened out to two rows it says its name,
	-- folding back a step at a time as the pill runs short of room: 0, all
	-- of it; 1, without "Plan"; 2, the sting alone. While a question is
	-- asked or the voice taken down, it doesn't show: the row is theirs.
	local ACCESS_FOLDS = { 420, 360 }
	local function access_fold(): number
		if not target_geometry:get().expanded then
			return 2
		end
		local w = pill_w:get()
		if w <= 0 then
			return 0
		end
		for lv, least in ACCESS_FOLDS do
			if w >= least then
				return lv - 1
			end
		end
		return 2
	end
	local function chips_shown(): boolean
		return not asking() and not dictating()
	end
	-- The model folds to its name and provider mark, then to the mark alone.
	local MODEL_FOLDS = { 420, 340 }
	local function model_fold(): number
		local w = pill_w:get()
		if w <= 0 then
			return 0
		end
		for lv, least in MODEL_FOLDS do
			if w >= least then
				return lv - 1
			end
		end
		return 2
	end
	-- Where it works shares the strip with the model: it folds to its
	-- marks when the pill is narrow.
	local PLACE_FOLD = 320
	local function place_folded(): boolean
		local w = pill_w:get()
		return w > 0 and w < PLACE_FOLD
	end
	-- The air bubble: in its corner while the pill is open with no header
	-- there, else on the row before the microphone.
	local function bubble_cornered(): boolean
		return bubble_shown() and target_geometry:get().expanded and not has_cargo() and not asking()
	end
	local function bubble_inline(): boolean
		return bubble_shown() and not bubble_cornered()
	end

	local model = ui.presence(side, function(at: string): Node
		return ModelPicker {
			model = props.model,
			effort = props.effort,
			fast = props.fast,
			options = props.options,
			harnesses = props.harnesses :: any,
			models = props.models :: any,
			loading = props.models_loading,
			model_label = props.model_label,
			default_model = props.default_model,
			accounts = props.accounts,
			account_group = props.account_group,
			on_account = props.on_account,
			on_accounts_open = props.on_accounts_open,
			placement = { side = at, align = "end", offset = 6 },
			open_with = props.open_model,
			showing = props.model_open,
			fold = model_fold,
			sea = true,
			usage_out = limits,
			chip_h = Sea.CONTROL,
			chip_rounded = CHIP_RADIUS,
			chip_lift = LIFT,
		}
	end)

	-- The access mode (Blue Sea Dragon): the sting the dragon keeps from its
	-- prey (lidded, supervised; part out, edits; fired, full access), then
	-- its name, with plan mode on "· Plan" after it and Plan's rhinophores
	-- beside the sting. On one line, the marks alone. Up from the pill, as
	-- the model's menu opens (down, with the menus below).
	local access: Node? = nil
	if props.access then
		local plan = props.plan
		local mode = props.access
		local function level(): number
			local v = mode:get()
			-- (0.3.8's Auto, which checks each step, as edits: part out.)
			return if v == "full" then 2 elseif v == "edits" or v == "auto" then 1 else 0
		end
		local function name(): string
			local v = mode:get()
			for _, item in ACCESS(props.access_auto ~= nil and props.access_auto(), v) do
				if item.value == v then
					return item.label
				end
			end
			return ""
		end
		access = ui.presence(side, function(at: string): Node
			return Dropdown {
				value = mode,
				items = function(): { Dropdown.Item }
					return ACCESS(props.access_auto ~= nil and props.access_auto(), mode:get())
				end,
				label = locale.t("ds.composer.access.label") :: any,
				search = false,
				width = 300,
				extra = if plan then plan_row(plan) else nil,
				placement = { side = at, align = "start", offset = 6 },
				trigger = function(menu: Dropdown.Menu): Node
					local hovered = ui.use_state(false)
					return Sea.Chip {
						menu = menu,
						id = "composer-access",
						label = locale.t("ds.composer.access.label") :: any,
						hovered = hovered,
						folded = function(): boolean
							return access_fold() >= 2
						end,
						folded_w = function(): number
							return if plan_on() then STING_PLAN else CONTROL
						end,
						mark = Sea.Sting {
							level = level,
							hover = function(): boolean
								return hovered:get() or menu.open:get()
							end,
						},
						beside = if plan
							then ui.show(plan_on, Sea.Rhinophores { on = plan_on, box = 18 })
							else nil,
						words = function(): string
							local n = name()
							if plan_on() and access_fold() < 1 then
								return `{n} · {locale.s("ds.composer.plan.short")}`
							end
							return n
						end,
					}
				end,
			}
		end)
	end
	local function microphone(): Node
		if spoken then
			return spoken.mic()
		end
		local mic_hover = ui.use_state(false)
		return ui.show(dictating, Dragon.stop {
			label = locale.t("ds.composer.stop_dictating"),
			on_click = props.on_dictate,
		}, Dragon.quiet {
			label = locale.t("ds.composer.dictate"),
			disabled = disabled,
			on_click = props.on_dictate,
			on_hover = function(inside: boolean)
				mic_hover:set(inside)
			end,
			-- Blue Sea Dragon: the man o' war stood up as the microphone (ds/blue_dragon/sea).
			Sea.ManOWar {
				on = dictating,
				hover = function(): boolean
					return mic_hover:get()
				end,
			},
		})
	end
	local function can_send(): boolean
		return not disabled() and not access_blocked() and (has_text() or has_cargo() or dictating())
	end
	local function send_control(): Node
		return Dragon.send({
			label = function()
				return locale.s(if running and running:get() then "ds.composer.queue_message" else "ds.composer.send_message")
			end,
			disabled = function()
				return not can_send()
			end,
			on_press = if spoken then spoken.on_send_press else nil,
			on_click = send,
			Icon { name = "arrow-up", size = 14 },
		}, can_send)
	end
	local send_button = ui.show(
		access_blocked,
		ui.div {
			relative = true,
			send_control(),
			ui.div {
				absolute = true,
				left = 0,
				right = 0,
				top = 0,
				bottom = 0,
				tooltip = Tooltip { locale.t("ds.composer.send_auto_unavailable") },
			},
		},
		send_control()
	)
	local stop_button = Dragon.stop {
		label = locale.t("ds.composer.stop"),
		on_click = props.on_stop,
	}
	local function ask_controls(): Node
		return ui.row {
			gap = "$space.2",
			items = "center",
			ui.show(function()
				local q = question()
				return q ~= nil and (q.page or 1) > 1
			end, Button { locale.t("ds.composer.back"), size = "sm", tone = "ghost", on_click = props.on_back }),
			ui.show(function()
				return question() ~= nil
			end, Button {
				size = "sm",
				shape = "pill",
				label = function()
					local q = question()
					return locale.s(if q and q.pages and (q.page or 1) < q.pages then "ds.composer.next" else "ds.composer.submit")
				end,
				disabled = function()
					return not can_answer()
				end,
				on_click = answer,
				ui.text {
					function()
						local q = question()
						return locale.s(if q and q.pages and (q.page or 1) < q.pages then "ds.composer.next" else "ds.composer.submit")
					end,
				},
			}),
			ui.show(function()
				return approval() ~= nil
			end, ui.row {
				hook = false,
				gap = "$space.2",
				items = "center",
				Button { locale.t("ds.composer.deny"), size = "sm", tone = "ghost", on_click = props.on_deny },
				ui.show(
					function(): boolean
						local always = props.can_always
						if type(always) == "function" then
							return always()
						end
						return always ~= false
					end,
					Button {
						locale.t("ds.composer.always_allow"),
						size = "sm",
						tone = "secondary",
						on_click = function()
							if props.on_approve then
								props.on_approve("always")
							end
						end,
					}
				),
				Button {
					locale.t("ds.composer.allow"),
					size = "sm",
					shape = "pill",
					on_click = function()
						if props.on_approve then
							props.on_approve("once")
						end
					end,
				},
			}),
		}
	end

	local voice_seconds = ui.use_state(0)
	if props.dictating then
		local since = 0
		local stop: (() -> ())? = nil
		ui.effect(function()
			if props.dictating:get() then
				since = os.time()
				voice_seconds:set(0)
				if stop then
					stop()
				end
				stop = ui.every(500, function()
					voice_seconds:set(os.time() - since)
				end)
			elseif stop then
				stop()
				stop = nil
			end
		end)
	end
	local function clock(): string
		local s = voice_seconds:get()
		return `{s // 60}:{string.format("%02d", s % 60)}`
	end
	local function voice_track(): Node
		local track_w = ui.ref()
		return ui.div {
			absolute = true,
			left = presented(function(g) return g.controls.voice.left end),
			right = presented(function(g) return g.controls.voice.right end),
			bottom = presented(function(g) return g.controls.voice.bottom end),
			h = "$zeron.composer.voice.h",
			ref = track_w,
			overflow = "hidden",
			rounded = "$radius.full",
			pointer_events = "none",
			ui.presence(function(): string?
				return if dictating() then `on:{ui.theme.current:get()}` else nil
			end, function(_k: string): Node
				return ui.row {
					absolute = true,
					right = 0,
					top = 0,
					bottom = 0,
					w = function(): number
						return track_w.width or 0
					end,
					pl = "$space.3",
					pr = "$space.3",
					gap = "$space.2",
					items = "center",
					rounded = "$radius.full",
					bg = "$zeron.composer.voice.bg",
					ui.div {
						w = 8,
						h = 8,
						shrink = 0,
						rounded = "$radius.full",
						bg = "$zeron.composer.voice.ink",
						opacity = ui.loop { from = 0.35, to = 1, duration = 900, fps = 30 },
					},
					if spoken and spoken.levels and spoken.phase then VoiceWave { levels = spoken.levels, phase = spoken.phase } else ui.div {
						grow = 1,
						h = 16,
						min_w = 24,
						bg_shader = VOICE,
						shader_clock = true,
						shader_params = { ui.theme.get("zeron.composer.voice.ink"), { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 } },
					},
					ui.text {
						clock,
						shrink = 0,
						tabular = true,
						font = "$font.mono",
						text_size = "$font.size.xs",
						color = function()
							return if VOICE_LIMIT - voice_seconds:get() <= VOICE_WARN then "$warning" else "$text.secondary"
						end,
					},
				}
			end, {
				enter = { opacity = { 0, 1 }, x = { 40, 0 }, duration = 320, ease = "out(3)" },
				exit = { opacity = 0, x = 40, duration = 200, ease = "out(3)" },
			}),
		}
	end

	local dropping = props.dropping or ui.use_state(false)

	local cargo_lightbox = props.cargo ~= nil and not props.on_open_cargo
	local cargo_strip: Node? = nil
	if props.cargo then
		local items = props.cargo :: State<{ cargo.Item }>
		local group: string? = nil
		local open_image: ((string) -> ())? = nil
		if cargo_lightbox then
			lightboxes += 1
			local g = `composer{lightboxes}`
			group = g
			open_image = function(id: string)
				local images: { Lightbox.Item } = {}
				local at = nil
				for _, c in items:peek() do
					if (c.kind == "image" or c.kind == "appshot") and c.src and c.src ~= "" then
						table.insert(images, { src = c.src, name = c.name, path = (c :: any).path, key = c.id })
						if c.id == id then
							at = #images
						end
					end
				end
				if at then
					Lightbox.open(images, at, g)
				end
			end
		end
		cargo_strip = ui.show(
			function(): boolean
				return not asking()
			end,
			cargo.Strip {
				items = items,
				on_remove = props.on_remove_cargo,
				on_retry = props.on_retry_cargo,
				on_open = props.on_open_cargo or open_image,
				drag_item = if props.atoms and props.cargo_chip
					then function(item: cargo.Item): any?
						local spec = (props.cargo_chip :: (cargo.Item) -> ComposerAtoms.ChipSpec?)(item)
						if not spec then
							return nil
						end
						return { kind = "cargo_chip", spec = spec }
					end
					else nil,
				drag_preview = if props.atoms and props.cargo_chip
					then function(payload: any): Node
						return ComposerAtoms.chip_preview(if type(payload) == "table" and payload.spec then payload.spec.data else nil)
					end
					else nil,
				source = if group
					then function(item: cargo.Item): { [string]: any }?
						local radius = ui.theme.get("zeron.composer.chip.radius")
						return Lightbox.source(group, item.id, if type(radius) == "number" then radius else 0)
					end
					else nil,
			}
		)
	end

	local head: Node = ui.column {
		on_resize = function(size: Size)
			local v = if has_cargo() or asking() then size.h else 0
			if math.abs(head_h_seen:peek() - v) >= 0.5 then
				head_h_seen:set(v)
			end
		end,
		absolute = true,
		left = 0,
		right = 0,
		top = 0,
		w_full = true,
		ui.presence(function(): string?
			local q = question()
			if q then
				return `question:{q.text}:{q.page or 1}:{if q.multi then 1 else 0}`
			elseif approval() then
				return "approval"
			end
			return nil
		end, function(key: string): Node
			local kind = string.match(key, "^(%a+)")
			if kind == "question" then
				local q = question() :: ask.Question
				return ask.Question {
					question = q,
					chosen = props.chosen or ui.use_state({} :: { [string]: boolean }),
					on_pick = props.on_pick,
					on_close = props.on_close_question,
					closes_on_escape = function()
						return (q.page or 1) <= 1 and not can_answer()
					end,
				}
			end
			return ask.Approval { approval = approval() :: ask.Approval }
		end, {
			w_full = true,
			enter = { opacity = { 0, 1 }, duration = 200, ease = "outCubic" },
			exit = { opacity = 0, duration = 120 },
		}),
		cargo_strip,
	}

	local function placeholder(): string
		if question() then
			return locale.s(if picked() > 0 then "ds.composer.placeholder.answer_picked" else "ds.composer.placeholder.answer")
		elseif approval() then
			return locale.s("ds.composer.placeholder.instead")
		end
		local own = props.placeholder :: any
		if own == nil then
			return locale.s("ds.composer.placeholder.default")
		end
		return if type(own) == "string" then own else own:get()
	end

	local function to_draft()
		local el = field:peek()
		if el then
			el:focus()
			local n = #value:peek()
			el:set_selection_bytes(n, n)
		end
	end

	-- Blue Sea Dragon: whether the draft has the keys, and the body's ink
	-- following it (run from its head under Send along to its tail as it
	-- takes them, drying away as it loses them).
	local focused = ui.use_state(false)
	local inked, dried = Ink.inking(function(): boolean
		return focused:get()
	end, 620)


	local hovered_atom: any = nil
	local drag_restore_sel: { number }? = nil
	local drop_restore_sel: { number }? = nil
	local function accepts_chip_drop(payload: any): boolean
		return props.atoms ~= nil
			and type(payload) == "table"
			and (payload.kind == "composer_atom" or payload.kind == "cargo_chip")
	end
	local function on_chip_drag_over(_payload: any, p: any)
		local el = field:peek()
		if not el then
			return
		end
		if drop_restore_sel == nil then
			local a, b = el:selection_bytes()
			if a ~= nil and b ~= nil then
				drop_restore_sel = { a, b }
			end
		end
		local at = ui.editor.offset_at(el, p.x, p.y)
		if at ~= nil then
			local atoms_state = props.atoms
			if atoms_state then
				at = ComposerAtoms.snap_byte(value:peek(), atoms_state:peek(), at)
			end
			el:focus()
			el:set_selection_bytes(at, at)
		end
	end
	local function on_chip_drag_leave()
		local sel = drop_restore_sel
		drop_restore_sel = nil
		local el = field:peek()
		if sel and el then
			el:set_selection_bytes(sel[1], sel[2])
		end
	end
	local function on_chip_drop(payload: any, p: any)
		drop_restore_sel = nil
		drag_restore_sel = nil
		local atoms_state = props.atoms
		if not atoms_state or type(payload) ~= "table" then
			return
		end
		local el = field:peek()
		local at = if el and p then ui.editor.offset_at(el, p.x, p.y) else nil
		if at == nil then
			at = #value:peek()
		end
		if payload.kind == "composer_atom" and type(payload.id) == "string" then
			ComposerAtoms.move_atom(el, value, atoms_state, payload.id, at)
		elseif payload.kind == "cargo_chip" and type(payload.spec) == "table" then
			local after = ComposerAtoms.insert_at(el, value, atoms_state, at, at, payload.spec, true)
			if el then
				el:focus()
				el:set_selection_bytes(after, after)
			end
		end
	end

	local surface = ui.div {
		ref = pill,
		on_resize = measure(pill_w, "w"),
		relative = true,
		w_full = true,
		h = presented(function(g) return g.height end),
		overflow = "hidden",
		rounded = "$zeron.composer.radius",
		border = Layout.BORDER,
		border_color = "#00000000",
		on_file_hover = if props.on_files or props.drop_overlay ~= false
			then function(inside: boolean)
				dropping:set(inside)
			end
			else nil,
		on_file_drop = if props.on_files or props.drop_overlay ~= false
			then function(files: { any })
				dropping:set(false)
				if props.on_files then
					props.on_files(files)
				end
			end
			else nil,
		drop_when = if props.atoms then accepts_chip_drop else nil,
		on_drag_over = if props.atoms then on_chip_drag_over else nil,
		on_drag_leave = if props.atoms then on_chip_drag_leave else nil,
		on_drop = if props.atoms then on_chip_drop else nil,
		ui.div {
			absolute = true,
			left = 0,
			right = 0,
			top = 0,
			bottom = 0,
			cursor = "text",
			focus_on_press = false,
			on_press = to_draft,
		},
		ui.div {
			absolute = true, left = 0, right = 0, top = 0,
			h = presented(function(g) return g.header_height end),
			overflow = "hidden",
			head,
		},
		ui.div {
			absolute = true,
			left = presented(function(g) return g.text.left end),
			right = presented(function(g) return g.text.right end),
			top = presented(function(g) return g.text.top end),
			h = presented(function(g) return g.text.height end),
			overflow = "hidden",
			ui.textarea(EditorMenu.on({
				ref = field,
				value = value,
				atoms = props.atoms,
				atom_style = if props.atoms
					then { bg = "$zeron.chip.bg", color = "$text.primary", padding = { 2, 7, 2.4 }, radius = 5 }
					else nil,
				on_atom_hover = if props.atoms
					then function(atom: any)
						hovered_atom = atom
					end
					else nil,
				on_atom_press = if props.atoms
					then function(atom: any)
						if atom then
							hovered_atom = atom
						end
						return true
					end
					else nil,
				on_drag = if props.atoms
					then function()
						if not hovered_atom then
							return nil
						end
						local el = field:peek()
						if el then
							local a, b = el:selection_bytes()
							if a ~= nil and b ~= nil then
								drag_restore_sel = { a, b }
							end
						end
						return {
							kind = "composer_atom",
							id = hovered_atom.id,
							data = hovered_atom.data,
							style = hovered_atom.style,
						}
					end
					else nil,
				drag_preview = if props.atoms
					then function(payload: any): Node
						return ComposerAtoms.chip_preview(if type(payload) == "table" then payload.data else nil)
					end
					else nil,
				drag_preview_anchor = if props.atoms then { 0.5, 0.5 } else nil,
				drag_preview_offset = if props.atoms then { 0, -4 } else nil,
				on_drag_end = if props.atoms
					then function(_payload: any, accepted: boolean?)
						local sel = drag_restore_sel
						drag_restore_sel = nil
						if not accepted and sel then
							local el = field:peek()
							if el then
								el:set_selection_bytes(sel[1], sel[2])
							end
						end
					end
					else nil,
				drop_when = if props.atoms then accepts_chip_drop else nil,
				on_drag_over = if props.atoms then on_chip_drag_over else nil,
				on_drag_leave = if props.atoms then on_chip_drag_leave else nil,
				on_drop = if props.atoms then on_chip_drop else nil,
				label = locale.t("ds.composer.message"),
				placeholder = placeholder,
				placeholder_color = "$text.tertiary",
				read_only = disabled,
				absolute = true,
				left = 0,
				top = 0,
				w = function(): Length
					return editor_width:get()
				end,
				h = function(): number
					return editor_height:get()
				end,
				px = 0,
				py = 0,
				border = 0,
				rounded = 0,
				bg = "#00000000",
				focus = { border = 0, outline = 0 },
				wrap = true,
				text_size = "$zeron.composer.text",
				line_height = "$zeron.composer.line",
				color = "$text.primary",
				caret_color = "$zeron.composer.caret",
				caret_width = ui.theme.get("zeron.composer.caret_width"),
				highlight = mentions.highlight,
				active_descendant = m.descendant,
				on_caret = if spoken
					then function(line, column, anchor, focus)
						m.on_caret(line, column, anchor, focus)
						spoken.on_caret()
					end
					else m.on_caret,
				on_change = if spoken then spoken.on_change else nil,
				on_focus = function()
					focused:set(true)
					m.on_focus(true)
					if spoken and spoken.on_focus then
						spoken.on_focus()
					end
				end,
				on_blur = function()
					focused:set(false)
					m.on_focus(false)
					if spoken and spoken.on_blur then
						spoken.on_blur()
					end
				end,
				on_key_up = if spoken then spoken.on_key_up else nil,
				on_paste = function(e)
					if e.files and #e.files > 0 and props.on_files then
						props.on_files(e.files)
						return true
					end
					if e.text and props.on_paste_text then
						return props.on_paste_text(e.text)
					end
					if e.text == nil and props.on_paste_image then
						return props.on_paste_image()
					end
					return false
				end,
				on_key = function(e)
					if spoken and spoken.on_key and spoken.on_key(e) then
						return true
					end
					if dictating() and e.key == "Escape" then
						if props.on_cancel_dictation then
							props.on_cancel_dictation()
						end
						return true
					end
					if m.keys(e) then
						return true
					end
					local q = question()
					if q then
						local d = string.match(e.key, "^(%d)$")
						if d and not has_text() and not e.cmd and not e.ctrl and not e.alt then
							local o = q.options[tonumber(d) :: number]
							if o and props.on_pick then
								props.on_pick(o.value)
							end
							return true
						end
						if e.key == "Escape" then
							if (q.page or 1) > 1 and props.on_back then
								props.on_back()
							elseif not can_answer() and props.on_close_question then
								props.on_close_question()
							end
							return true
						end
					end
					if e.key == "Escape" and not e.shift and not e.cmd and not e.alt then
						if props.on_escape and props.on_escape() then
							return true
						end
						local el = field:peek()
						if el then
							el:blur()
							return true
						end
						return false
					end
					local enter_breaks = props.send_with ~= nil and props.send_with() == "mod_enter" and not e.cmd
					if e.key == "Enter" and not e.shift and not enter_breaks then
						if e.cmd and not has_text() and not has_cargo() and props.queue and props.on_queue_send then
							local list = props.queue:peek()
							local newest = list[#list]
							if newest then
								props.on_queue_send(newest.id)
								return true
							end
						end
						if stopping() then
							return true
						end
						send()
						return true
					end
					if e.key == "Enter" and (e.shift or enter_breaks) then
						local el = field:peek()
						if el then
							local a, b = el:selection_bytes()
							local from, to, text = nil, nil, nil
							if a and b then
								from, to, text = markdown.newline(value:peek(), a, b)
							end
							if from and to and text then
								el:set_selection_bytes(from, to)
								el:replace_selection(text)
								return true
							end
						end
					end
					return false
				end,
			}, { takes_paste = props.on_paste_image ~= nil or props.on_files ~= nil })),
		},
		-- The controls, on the pill's foot. (Blue Sea Dragon: + and the access
		-- mode's sting on the left; on the right the air bubble while it has
		-- no corner, the egg string, the microphone and Send.)
		ui.row {
			absolute = true,
			left = presented(function(g) return g.controls.leading.left end),
			bottom = presented(function(g) return g.controls.leading.bottom end),
			items = "center",
			gap = ui.raw(LEAD_GAP, "+ beside the access mode's sting"),
			ui.show(function()
				return not asking()
			end, attach),
			if access
				then ui.show(chips_shown, ui.div {
					hook = false,
					shrink = 0,
					access,
				})
				else nil,
		},
		voice_track(),
		-- The air bubble in its corner, its middle over Send's.
		ui.show(bubble_cornered, ui.div {
			absolute = true,
			top = ui.raw(BUBBLE_TOP, "the bubble's corner, by the open text's first line"),
			right = presented(function(g) return g.controls.trailing.right end),
			if props.usage then bubble_of(0, props.usage, side, true) else bubble_of(props.context or 0, nil, side, true),
		}),
		ui.row {
			absolute = true,
			right = presented(function(g) return g.controls.trailing.right end),
			bottom = presented(function(g) return g.controls.trailing.bottom end),
			h = presented(function(g) return g.controls.trailing.height end),
			items = "center",
			gap = "$space.2",
			ui.show(asking, ask_controls()),
			ui.show(function()
				return not asking()
			end, ui.row {
				items = "center",
				gap = "$space.2",
				ui.show(bubble_inline, if props.usage then bubble_of(0, props.usage, side, false) else bubble_of(props.context or 0, nil, side, false)),
				ui.show(limits_shown, eggs_of(function(): { ModelPicker.Window }?
					return limits:get()
				end, side)),
				microphone(),
				ui.show(stopping, stop_button),
				ui.show(function()
					return not stopping()
				end, send_button),
			}),
		},
		if props.drop_overlay ~= false
			then DropOverlay {
				shown = function(): boolean
					return dropping:get()
				end,
			}
			else nil,
	}

	local footer: Node
	do
		local left: { Child } = {}
		-- (Blue Sea Dragon: the access mode is on the pill's row; where it works
		-- leads the strip, the model ends it.)
		if props.branch then
			local checkout = props.checkout
			local picker_corridor = if checkout or props.device or props.project then Menu.corridor() else nil
			local function head_node(): Node?
				return if picker_corridor
					then work_in(
						picker_corridor,
						props.project,
						props.projects :: any,
						props.on_new_project,
						checkout,
						props.device,
						props.devices :: any,
						props.reach,
						props.reach_default
					)
					else nil
			end
			local project = props.project
			local function in_project(): boolean
				return project == nil or project:get() ~= NO_PROJECT
			end
			local chosen_project_state = ui.computed(function(): Project?
				if not project or not props.projects or not in_project() then
					return nil
				end
				local v = project:get()
				for _, pr in list_of(props.projects) :: { Project } do
					if pr.value == v then
						return pr
					end
				end
				return nil
			end)
			local function chosen_project(): Project?
				return chosen_project_state:get()
			end
			local branch_state = props.branch :: State<string?>
			local branch_name_state = ui.computed(function(): string
				local v = branch_state:get()
				for _, item in list_of(props.branches) :: { Dropdown.Item } do
					if item.value == v then
						return item.label
					end
				end
				return v or locale.s("ds.composer.branch.no_ref")
			end)
			local function branch_name(): string
				return branch_name_state:get()
			end
			local function runs_in(): Icon.Name?
				if on_cloud(props.device, props.devices) then
					return "cloud"
				end
				local chosen = chosen_project()
				if chosen and chosen.plain then
					return nil
				end
				return if checkout and checkout:get() == "local" then nil else "worktree"
			end
			local chosen_device_state = ui.computed(function(): string?
				if not props.device or not props.devices then
					return nil
				end
				local v = props.device:get()
				for _, d in list_of(props.devices) :: { Device } do
					if d.value == v then
						return d.label
					end
				end
				return nil
			end)
			local function chosen_device(): string?
				return chosen_device_state:get()
			end
			-- The chip: [glyph] device › project › branch, washed under the
			-- pointer and while its panel is open, as a chip is.
			-- (Blue Sea Dragon: the pointer on it, or its panel open, rocks Velella.)
			local function chip(menu: Dropdown.Menu, label: Message | () -> string, place: Place): Node
				local hovered = ui.use_state(false)
				place.hover = function(): boolean
					return hovered:get() or menu.open:get()
				end
				return ui.button {
					label = label :: any,
					on_hover = function(inside: boolean)
						hovered:set(inside)
					end,
					h = CHIP_H,
					px = "$zeron.space.tight",
					gap = "$zeron.space.tight",
					items = "center",
					min_w = 0,
					rounded = CHIP_RADIUS,
					text_size = "$font.size.sm",
					weight = "$font.weight.medium",
					bg = function(): string
						return if menu.open:get() then "$hover" else "#00000000"
					end,
					color = "$text.tertiary",
					hover = { bg = "$hover", color = "$text.secondary" },
					active = { bg = "$pressed", color = "$text.secondary" },
					on_click = menu.toggle,
					table.unpack(place_line(place)),
				}
			end
			local picker = Dropdown {
				value = props.branch,
				label = locale.t("ds.composer.branch.label") :: any,
				search = locale.s("ds.composer.branch.search"),
				items = (props.branches or {}) :: any,
				empty = props.branches_empty,
				list_when = in_project,
				width = 280,
				corridor = picker_corridor,
				head = head_node(),
				trigger = function(menu: Dropdown.Menu): Node
					return chip(menu, locale.t("ds.composer.branch.label"), {
						device = chosen_device,
						project = chosen_project,
						in_project = in_project,
						branch = branch_name,
						glyph = runs_in,
						folded = place_folded,
					})
				end,
			}
			local fixed_raw = props.branch_fixed
			local fixed_state = if fixed_raw then ui.computed(fixed_raw) else nil
			local fixed: (() -> Fixed?)? = if fixed_state
				then function(): Fixed?
					return fixed_state:get()
				end
				else nil
			local static_corridor = if fixed then Menu.corridor() else nil
			local static: Node? = if fixed and static_corridor
				then Dropdown {
					value = ui.use_state(nil :: string?),
					label = locale.t("ds.composer.branch.label") :: any,
					items = {},
					search = false,
					list_when = function(): boolean
						return false
					end,
					width = 280,
					corridor = static_corridor,
					head = fixed_work_in(static_corridor, fixed, props.on_reach),
					trigger = function(menu: Dropdown.Menu): Node
						return chip(menu, function(): string
							local f = fixed()
							return locale.s("ds.composer.branch.fixed", { name = if f and f.name then f.name else "" })
						end, {
							device = function(): string?
								local f = fixed()
								return if f then f.device else nil
							end,
							project = function(): Project?
								local f = fixed()
								if f and f.project then
									return { value = f.project, label = f.project, hue = f.hue, src = f.src, emoji = f.emoji }
								end
								return nil
							end,
							in_project = function(): boolean
								return true
							end,
							branch = function(): string
								local f = fixed()
								return if f and f.name then f.name else locale.s("ds.composer.branch.no_ref")
							end,
							glyph = function(): Icon.Name?
								local f = fixed()
								if f and f.cloud then
									return "cloud"
								end
								return if f and f.worktree then "worktree" else nil
							end,
							folded = place_folded,
						})
					end,
				}
				else nil
			table.insert(
				left,
				ui.row {
					min_w = 0,
					if static
						then ui.show(function(): boolean
							return (fixed :: any)() ~= nil
						end, static, picker)
						else picker,
				}
			)
		end
		local function footer_margin(): number
			return (ui.theme.get("space.3") :: number?) or 12
		end
		footer = ui.row {
			id = props.toolbar_id,
			relative = true,
			-- The place chip sits centered beside the model control.
			h = Sea.CONTROL,
			-- Blue Sea Dragon: in the card's label strip, always: a step under
			-- the dragon's body and above the card's foot, in from its sides as
			-- far as the pill's own controls (less the card's edge, which
			-- the strip sits inside).
			mt = "$space.3",
			mb = "$space.3",
			px = function(): any
				return ui.raw(view_geometry:get().tray_inset - Layout.BORDER, "the pill's controls' inset, inside the card's edge")
			end :: any,
			items = "center",
			gap = "$space.1",
			ui.div {
				absolute = true,
				left = 0,
				right = 0,
				-- Include the painted divider and both margins in this background hit target.
				top = function(): number return -footer_margin() - DIVIDER_H end,
				bottom = function(): number return -footer_margin() end,
				focus_on_press = false,
				on_press = to_draft,
			},
			ui.row {
				hook = "chat.composer.toolbar.start",
				pointer_events = "none",
				gap = "$space.1",
				items = "center",
				min_w = 0,
				grow = 1,
				overflow = "hidden",
				table.unpack(left),
			},
			-- Blue Sea Dragon: the model ends the strip, under Send. (The context
			-- is on the pill; the end stays, for plugins.)
			ui.row {
				shrink = 0,
				items = "center",
				model,
			},
			ui.row {
				hook = "chat.composer.toolbar.end",
				pointer_events = "none",
				items = "center",
				shrink = 0,
			},
		}
	end

	local trays: Node? = nil
	local tray_pill: Node? = nil
	local NOTICE = "\0notice"
	local alerts: any = props.alerts
	if props.notice then
		local notice = props.notice
		alerts = ui.computed(function(): { dock.Alert }
			local out: { dock.Alert } = {}
			local n = notice:get()
			if n then
				local tone: dock.AlertTone = if n.tone == "danger" then "danger" elseif n.tone == "warning" then "warning" else "info"
				table.insert(out, {
					id = NOTICE,
					tone = tone,
					title = n.text,
					action = n.action,
					spinner = n.spinner,
					dismissable = n.dismissable == true,
					quiet = n.quiet == true,
				})
			end
			if props.alerts then
				for _, x in props.alerts:get() do
					table.insert(out, x)
				end
			end
			return out
		end)
	end
	if props.queue or props.todos or props.tasks or alerts then
		trays, tray_pill = dock.parts {
			queue = props.queue,
			can_steer = props.can_steer,
			turn_running = props.turn_running,
			on_queue_send = props.on_queue_send,
			on_queue_edit = props.on_queue_edit,
			on_queue_remove = props.on_queue_remove,
			on_queue_reorder = props.on_queue_reorder,
			on_queue_save = props.on_queue_save,
			on_queue_cancel = props.on_queue_cancel,
			todos = props.todos,
			live = function()
				return running ~= nil and running:get()
			end,
			on_dismiss_todos = props.on_dismiss_todos,
			tasks = props.tasks,
			on_stop_task = props.on_stop_task,
			on_stop_all = props.on_stop_all,
			on_open_task = props.on_open_task,
			on_answer_task = props.on_answer_task,
			open = props.tray,
			narrow = narrow,
			aside = props.aside,
			alerts = alerts,
			on_alert_action = function(id: string)
				if id == NOTICE then
					if props.on_notice_action then
						props.on_notice_action()
					end
				elseif props.on_alert_action then
					props.on_alert_action(id)
				end
			end,
			on_dismiss_alert = function(id: string)
				if id == NOTICE then
					if props.on_dismiss_notice then
						props.on_dismiss_notice()
					end
				elseif props.on_dismiss_alert then
					props.on_dismiss_alert(id)
				end
			end,
			on_pill_width = props.on_pill_width,
		}
	end

	local footer_size, deck_size, outer_size = ui.ref(), ui.ref(), ui.ref()
	local body = ui.column {
		w_full = true,
		relative = true,
		opacity = function(): number
			return if disabled() then (ui.theme.get("zeron.disabled") :: number?) or 0.4 else 1
		end,
		ui.column {
			w_full = true,
			shrink = 0,
			relative = true,
			ui.div {
				absolute = true,
				left = 0,
				right = 0,
				top = 0,
				bottom = 0,
				pointer_events = "none",
				rounded = "$zeron.composer.radius",
				border = 1,
				border_color = "$zeron.composer.edge",
				bg = "$zeron.composer.solid",
				shadow = "$zeron.composer.shadow",
			},
			ui.column { ref = deck_size, w_full = true, shrink = 0, trays },
			ui.popover(m.popover(surface)),
			-- Blue Sea Dragon: the footer is the card's own, a label strip under
			-- the dragon's body, as a specimen's label sits under its plate.
			-- (Inside the card's edge: its tint never covers the body.)
			ui.column {
				ref = footer_size,
				w_full = true,
				shrink = 0,
				px = Layout.BORDER,
				pb = Layout.BORDER,
				ui.column {
					w_full = true,
					bg = "$zeron.dragon.strip",
					rounded = control.nest("$zeron.composer.radius", Layout.BORDER),
					rounded_tl = 0,
					rounded_tr = 0,
					-- The divider: the painting's foot (ds/blue_dragon/ink's body), its
					-- tail at the left breaking into loose blots, its head
					-- under Send, and from it a pale stalk up into Send's
					-- hub, so the cerata grow from the body. At rest all of
					-- it, faint; as the draft takes the keys it's inked
					-- again over that, out of Send and along to the tail.
					-- Its canvas reaches up from the divider to Send's
					-- middle (the controls sit their inset in from the
					-- pill's foot and right, half a control across).
					ui.div {
						w_full = true,
						h = DIVIDER_H,
						relative = true,
						Ink.body {
							absolute = true,
							left = function(): any
								return ui.raw(view_geometry:get().tray_inset - Layout.BORDER, "the pill's controls' inset, inside the card's edge")
							end :: any,
							right = function(): any
								return ui.raw(view_geometry:get().tray_inset - Layout.BORDER, "the pill's controls' inset, inside the card's edge")
							end :: any,
							top = function(): any
								return ui.raw(-(view_geometry:get().tray_inset + SEND_HALF), "up to Send's middle")
							end :: any,
							bottom = ui.raw(DIVIDER_H / 2 - Ink.BODY_FOOT, "the stroke's middle on the divider's"),
							-- The stalk's top under Send's hub, and the head
							-- that far left of it.
							to = { SEND_HALF, 7 },
							head = 16,
							-- (Faint at rest, but clear: under this its
							-- bands sank into the glass.)
							base = 0.55,
							land = function(): number
								return inked:get()
							end,
							fade = function(): number
								return dried:get()
							end,
							rise = function(): number
								return risen:get()
							end,
							dry = function(): number
								return carried:get()
							end,
						},
					},
					footer,
				},
			},
		},
		if tray_pill
			then ui.row {
				absolute = true,
				left = 0,
				right = 0,
				justify = "center",
				top = ui.raw(-(dock.PILL_H + dock.PILL_GAP), "the pill's height and its gap over the composer"),
				h = dock.PILL_H,
				pointer_events = "none",
				tray_pill,
			}
			else nil,
	}

	if props.on_sizes then
		local on_sizes = props.on_sizes
		local rest = ui.computed(function(): number
			local _ = ui.theme.current:get()
			return Layout.calculate({
				-- An empty draft has the same resting height at every width.
				width = 0, sample = nil, trailing_width = 0,
				control_corner = math.max(control.nest("$zeron.composer.radius", Layout.BORDER), CONTROL_CORNER),
				header_height = 0, header_gap = 0, expanded = read(props.expanded) == true,
				cargo = false, asking = false, dictating = false, multiline = false,
			}, false).height
		end)
		local ready = ui.computed(function(): boolean
			return settlement:get().status == "ready"
		end)
		local target_h = ui.computed(function(): number
			return target_geometry:get().height
		end)
		local last: Sizes? = nil
		ui.effect(function()
			local footer_h, deck_h, actual = footer_size.height, deck_size.height, outer_size.height
			local context = if props.snap then props.snap:get() else 0
			if footer_h == nil or deck_h == nil or not actual or actual <= 0 then
				return
			end
			local sizes: Sizes = { rest = rest:get() + footer_h + deck_h, target = target_h:get() + footer_h + deck_h,
				presented = actual, active = transition.active:get(), ready = ready:get(),
				settling = transition.settling:get(), context = context }
			local was = last
			if was and was.rest == sizes.rest and was.target == sizes.target and was.presented == sizes.presented
				and was.active == sizes.active and was.ready == sizes.ready and was.settling == sizes.settling
				and was.context == sizes.context then
				return
			end
			last = sizes
			on_sizes(sizes)
		end)
	end

	-- Blue Sea Dragon: wider than the conversation's column, out into the room
	-- the page keeps each side of the composer (screens/chat/dock's SIDES,
	-- 32): most of it, so a narrow pane still shows a margin. (Nothing says
	-- how wide the pane is; that room is the one sure thing.)
	return ui.column {
		ref = outer_size,
		mx = ui.raw(-24, "out into the page's room beside the composer, short of its edge"),
		gap = 0,
		body,
		if cargo_lightbox then Lightbox.Host() else nil,
	}
end)
