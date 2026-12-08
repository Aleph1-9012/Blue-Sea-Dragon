--!strict
-- The pieces of a session's panel home (screens/panel/home): the right
-- panel's page while no tab is in front. What the session is (its device,
-- project and branch), the project's run actions, what can open here (each
-- with the one key that opens it), and the session's lanes, folded.
-- Breakwater groups the opening shortcuts in a dock above the run and port rows.
--
--   PanelHome.Row { icon = name | Node, label, trail?, on_click?, id?,
--                   tooltip?, tone? }     a row: interactive with `on_click`
--   PanelHome.Choice { id, icon, label, key, on_click }   what opens here,
--                                         its painted mark and shortcut key
--   PanelHome.Heading { label, trail? }   a part's title
--   PanelHome.Lanes { id, list, label, icon, open, on_toggle, items, name,
--                     on_open, expanded, on_expand, harness?,
--                     working_first?, options? }
--                                         a part of lanes (side chats,
--                                         subagents) drawn as the sidebar's
--                                         groups (ds/session_row): it folds,
--                                         only its rows in view built; with
--                                         `options`, its own menu (a "…" on
--                                         its title, a secondary click on it)
--   PanelHome.inner(inset)                a corner `inset` in from a row's
--
-- Plugins' rows on the page (`hook:panel.empty`) take `Choice` for the
-- same look: a plugin is lent the design system.

local Icon = require("@self/icon")
local Breakwater = require("@self/blue_dragon/breakwater")
local control = require("@self/control")
local status = require("@self/status")
local motion = require("@self/motion")
local locale = require("@self/locale")
local Tooltip = require("@self/tooltip")
local SessionRow = require("@self/session_row")
local Tile = require("@self/tile")
local ContextMenu = require("@self/context_menu")
local IconButton = require("@self/icon_button").IconButton
-- Blue Sea Dragon: the panel's ink marks.
local PanelMarks = require("@self/blue_dragon/panel_marks")
-- Blue Sea Dragon: the page as one colony.
local Colony = require("@self/blue_dragon/colony")

local M = {}

M.ROW_H = SessionRow.SLOT
M.ROW_RADIUS = "$radius.lg"
M.ICON = 18
local PAD = "$space.2"
local PAD_PT = 8
M.LANE_H = 32
M.LANE_FIRST = 5
local SLIDE = { duration = 260, ease = "out(3)" }

function M.inner(inset: number, outer: any?): any
	return ui.raw(control.nest(outer or M.ROW_RADIUS, inset), "nested in the panel home's row")
end

export type RowProps = {
	icon: (Icon.Name | Node)?,
	label: string | Message | () -> string,
	trail: Node?,
	on_click: (() -> ())?,
	id: string?,
	name: (string | Message | () -> string)?,
	tooltip: (string | () -> string)?,
	tone: ("normal" | "muted")?,
	lead: Node?,
	class: string?,
	h: number?,
}

local function glyph(icon: (Icon.Name | Node)?, lead: Node?, muted: boolean): Node
	local inside: Node? = lead
	if not inside and icon ~= nil then
		inside = if type(icon) == "string" then Icon { name = icon :: Icon.Name, size = M.ICON } else icon :: Node
	end
	return ui.row {
		w = M.ICON,
		h = M.ICON,
		shrink = 0,
		items = "center",
		justify = "center",
		color = if muted then "$text.tertiary" else "$text.secondary",
		inside,
	}
end

function M.Row(props: RowProps): Node
	local muted = props.tone == "muted"
	local h = props.h or M.ROW_H
	local box: { [any]: any } = {
		id = props.id,
		class = props.class,
		w_full = true,
		h = h,
		shrink = 0,
		px = PAD,
		gap = "$space.3",
		items = "center",
		rounded = M.ROW_RADIUS,
		color = if muted then "$text.secondary" else "$text.primary",
		theme = { radius = { sm = control.nest(M.ROW_RADIUS, (h - 20) / 2) } },
		glyph(props.icon, props.lead, muted),
		ui.text { props.label, grow = 1, min_w = 0, truncate = true, text_size = "$font.size.md" },
		props.trail,
	}
	if props.on_click then
		box.role = "button"
		box.label = props.name or props.label
		box.focusable = true
		box.cursor = "pointer"
		box.hover = { bg = "$hover", color = "$text.primary" }
		box.focus = control.ring
		local click = props.on_click
		box.on_click = click
		box.on_key = function(e: any): boolean?
			if (e.key == "Enter" or e.key == " ") and not (e.cmd or e.ctrl or e.alt) then
				click()
				return true
			end
			return nil
		end
	else
		box.label = props.name or props.label
	end
	if props.tooltip then
		box.tooltip = if type(props.tooltip) == "function" then Tooltip { props.tooltip :: any } else props.tooltip
		box.tooltip_placement = require("@self/icon_button").placement("left")
	end
	return ui.row(box)
end

export type ChoiceProps = { id: string, icon: Icon.Name, label: string | Message, key: string, on_click: () -> () }

-- Core and plugin shortcuts share the same cell and the plugin retains its callbacks.
function M.columns(width: number): number return if width <= 305 then 3 else 4 end
function M.inset(width: number): number return if width <= 305 then 11 else 18 end
local function cell_height(width: number): number return if width >= 457 then 59 else 53 end
local function cell_width(width: number): number
	local columns = M.columns(width)
	return math.max(1, (math.min(width, 600) - 2 * M.inset(width) - 4 * (columns - 1)) / columns)
end

-- Blue Sea Dragon's colony: the openers
-- ride in swimming bells, alternating down the colony's stem from the
-- first (left of it), each name and key on its bell's outer side. The
-- dock's own art paints the stem and every bell (a plugin's too); a cell
-- is the bell's place, its mark, name and key. Plugins' cells (Git's) each
-- stand in a row a bell's step tall, after the core ones.
M.BELL_TOP = Colony.BELL_TOP -- the first bell's middle, from the dock's top
M.BELL_STEP = Colony.BELL_STEP -- each next bell's, down the stem
M.BELL_W, M.BELL_H = 60, 46
-- The stem's swing from the last bell's place to the members' line.
M.TURN = Colony.TURN
-- The members' stem line, from the panel's edge (its block's, padding in).
M.LANE = 56
function M.bell_y(index: number): number
	return M.BELL_TOP + M.BELL_STEP * index
end
-- The block's width inside its padding.
function M.content_width(pane: number): number
	return math.min(pane, 600) - 2 * M.inset(pane)
end

local function bell_card(props: ChoiceProps, index: number, pane: () -> number, said: () -> string, top: number): Node
	local side = if index % 2 == 0 then -1 else 1
	local function stem(): number
		return M.content_width(pane()) / 2
	end
	local key = ui.text { props.key, shrink = 0, font = "$font.mono", text_size = ui.raw(10, "small shortcut letter"),
		color = "$zeron.breakwater.quiet", aria_hidden = true }
	local name = ui.text { props.label, min_w = 0, shrink = 1, truncate = true, text_size = "$font.size.md" }
	local words = ui.row {
		grow = 1, basis = 0, min_w = 0, items = "center", gap = ui.raw(4, "a bell's name to its key"),
		justify = if side < 0 then "end" else "start",
		table.unpack(if side < 0 then { name, key } else { key, name }),
	}
	-- The mark sits in the bell's dark inner bell, toward its outer side.
	local bell = ui.div {
		w = M.BELL_W, h = M.BELL_H, shrink = 0,
		ui.row {
			absolute = true, left = M.BELL_W / 2 + side * 4 - 11, top = M.BELL_H / 2 + 1.5 - 11, w = 22, h = 22,
			items = "center", justify = "center",
			Breakwater.mark(props.icon :: string, 21) or Icon { name = props.icon, size = 19 },
		},
	}
	local edge = ui.div { w = ui.raw(1, "a bell's edge to the stem"), shrink = 0 }
	return ui.row {
		id = props.id, class = "panel-home-choice", role = "button", label = props.label,
		focusable = true, cursor = "pointer",
		absolute = true, top = top, h = M.BELL_H,
		left = function(): number
			return if side < 0 then 0 else stem() + 2
		end,
		w = function(): number
			return math.max(M.BELL_W + 2, if side < 0 then stem() - 2 else M.content_width(pane()) - stem() - 2)
		end,
		items = "center", gap = if side < 0 then ui.raw(5, "a bell's name to the bell") else ui.raw(9, "the bell to its key"),
		rounded = ui.raw(8, "a bell's place"), color = "$zeron.breakwater.body",
		hover = { color = "$text.primary" }, focus = control.ring,
		tooltip = Tooltip { said :: any }, tooltip_placement = require("@self/icon_button").placement("bottom"),
		on_click = props.on_click,
		on_key = function(e: any): boolean?
			if (e.key == "Enter" or e.key == " ") and not (e.cmd or e.ctrl or e.alt) then
				props.on_click()
				return true
			end
			return nil
		end,
		table.unpack(if side < 0 then { words, bell, edge } else { edge, bell, words }),
	}
end

local function said_of(props: ChoiceProps): () -> string
	return function(): string
		local l: any = props.label
		local s: any = l
		if type(l) == "function" then
			s = l()
		elseif type(l) ~= "string" then
			local ok, v = pcall(function(): any
				return l:get()
			end)
			s = if ok then v else ""
		end
		return `{tostring(s or "")} ({props.key})`
	end
end

-- A core opener's bell, the `index`th down the stem (its place in the
-- dock's frame).
function M.Bell(props: { choice: ChoiceProps, index: number, pane: () -> number }): Node
	return bell_card(props.choice, props.index, props.pane, said_of(props.choice), M.bell_y(props.index) - M.BELL_H / 2)
end

local ChoiceCell = ui.component(function(input: { choice: ChoiceProps }): Node
	local props = input.choice
	local width = ui.use_context("breakwater_width")
	local core_count = ui.use_context("breakwater_count", 0)
	local colony = ui.use_context("colony_bells", false)
	local function pane(): number return if width then width:get() else 380 end
	local function cell(): number return cell_width(pane()) end
	local function height(): number return cell_height(pane()) end
	local said = said_of(props)
	if colony then
		-- A plugin's opener in the colony: its bell after the core ones
		-- (Git's History after its Changes), standing in a row a step tall.
		local index = core_count + (if props.id == "git-open-history" then 1 else 0)
		return ui.div {
			w_full = true, h = M.BELL_STEP, shrink = 0, pointer_events = "none",
			bell_card(props, index, pane, said, (M.BELL_STEP - M.BELL_H) / 2),
		}
	end
	local card = ui.column {
		id = props.id, class = "panel-home-choice", role = "button", label = props.label,
		focusable = true, cursor = "pointer", w = cell, h = height, shrink = 0, min_w = 0,
		pl = ui.raw(7, "dock mark inset"), pr = ui.raw(5, "dock key inset"), gap = ui.raw(2, "mark above the shortcut name"), justify = "center", items = "start",
		rounded = ui.raw(5, "dock corner"), border = 1, border_color = "$zeron.breakwater.edge", color = "$zeron.breakwater.body",
		hover = { bg = "$zeron.breakwater.hover" }, focus = control.ring,
		tooltip = Tooltip { said :: any }, tooltip_placement = require("@self/icon_button").placement("bottom"),
		on_click = props.on_click,
		on_key = function(e: any): boolean?
			if (e.key == "Enter" or e.key == " ") and not (e.cmd or e.ctrl or e.alt) then
				props.on_click()
				return true
			end
			return nil
		end,
		Breakwater.mark(props.icon :: string, 22) or Icon { name = props.icon, size = 20 },
		ui.text { props.label, min_w = 0, w_full = true, truncate = true, text_size = "$font.size.sm" },
		ui.text { props.key, absolute = true, top = 4, right = 5, font = "$font.mono",
			text_size = ui.raw(10, "small shortcut letter"), color = "$zeron.breakwater.quiet", aria_hidden = true, pointer_events = "none" },
	}
	if not width or (props.id ~= "git-open-changes" and props.id ~= "git-open-history") then
		return card
	end

	-- Git contributes a column containing both buttons. The first reserves their
	-- shared row(s); the second is placed in the next grid cell inside that column.
	local function wraps(): boolean
		local columns = M.columns(pane())
		return core_count % columns == columns - 1
	end
	if props.id == "git-open-changes" then
		return ui.div { w_full = true, h = function(): number
			return if wraps() then 2 * height() + 4 else height()
		end, pointer_events = "none", card }
	end
	return ui.div {
		absolute = true, w = cell, h = height,
		left = function(): number
			local step = cell() + 4
			return if wraps() then -(M.columns(pane()) - 1) * step else step
		end,
		top = function(): number return if wraps() then height() + 4 else 0 end,
		card,
	}
end)

function M.Choice(props: ChoiceProps): Node
	return ChoiceCell { choice = props }
end

-- (`colony`: a colony part's title, quieter, over its members' words.)
function M.Heading(props: { label: string | Message | () -> string, trail: Node?, colony: boolean? }): Node
	if props.colony then
		return ui.row {
			w_full = true,
			h = 24,
			pl = ui.raw(M.TEXT_X, "the members' words' column"),
			items = "center",
			gap = "$space.2",
			ui.text { props.label, grow = 1, min_w = 0, truncate = true, font = "$font.sans", text_size = "$font.size.sm", weight = "$font.weight.medium", color = "$zeron.breakwater.quiet" },
			props.trail,
		}
	end
	return ui.row {
		w_full = true,
		h = 24,
		items = "center",
		gap = "$space.2",
		ui.text { props.label, grow = 1, min_w = 0, truncate = true, font = "$font.sans", text_size = "$font.size.md", weight = "$font.weight.semibold", color = "$zeron.breakwater.title" },
		props.trail,
	}
end

-- The colony's members: each row's member hangs in the gutter left of its
-- words (painted by `Colony.Member`), and each part's stem runs down
-- behind them (`Colony.Stem`), bowing between members.
M.TEXT_X = 78 -- the members' words, from the block's left (inside its padding)
M.RUN_ROW, M.PORT_ROW, M.CHAT_ROW = 50, 58, 56
-- Where a polyp's or tentacle's node is on the stem, down its row.
M.NODE_Y = 4
-- The members' stem line, inside the block's padding.
function M.member_lane(pane: number): number
	return M.LANE - M.inset(pane)
end

export type MemberProps = {
	h: number,
	-- Its piece: "polyp.run", "polyp.idle", "polyp.add", "tentacle",
	-- "swimmer.working", "swimmer.needs", "swimmer.done".
	kind: () -> string,
	lane: () -> number,
	-- Its anchor down the row (a node's; a swimmer's middle), and across
	-- from the stem's line (a swimmer floats off it).
	y: number,
	dx: number?,
	seed: number?,
	-- What it says: the row's own, from the words' column on (a little
	-- before, for its hover and focus).
	row: Node,
	-- Over the member (a chat's mark in its swimmer).
	over: Node?,
}
local MEMBER_MARGIN = 12
function M.Member(props: MemberProps): Node
	local box: { [any]: any } = {
		w_full = true,
		h = props.h,
		shrink = 0,
		pl = ui.raw(M.TEXT_X - 8, "a member's gutter, its words' hover a little before them"),
		-- (Its art's frame a margin past the row, for a tentacle's tip and a
		-- swimmer's wake.)
		Colony.Member({
			absolute = true,
			left = -MEMBER_MARGIN, top = -MEMBER_MARGIN, bottom = -MEMBER_MARGIN,
			w = M.TEXT_X + MEMBER_MARGIN,
		}, function(): any
			return {
				kind = props.kind(),
				x = props.lane() + (props.dx or 0) + MEMBER_MARGIN,
				y = props.y + MEMBER_MARGIN,
				seed = props.seed or 0,
			}
		end),
		props.row,
	}
	if props.over then
		table.insert(box, props.over)
	end
	return ui.row(box)
end

-- A part's stem: `first` its first member's node from the part's top,
-- `step` member to member, `count` of them; on through the gap under it.
function M.ColonyStem(props: { lane: () -> number, first: () -> number, step: () -> number, count: () -> number }): Node
	return Colony.Stem({
		absolute = true, left = 0, top = 0, w = M.TEXT_X,
		bottom = ui.raw(-14, "the stem on through the gap below"),
	}, function(): any
		return { lane = props.lane(), y0 = props.first(), step = props.step(), count = props.count(), bow = 6 }
	end)
end

-- The tail under the last part: the stem trailing off toward the jelly.
function M.ColonyTail(lane: () -> number): Node
	return Colony.Tail({ w = M.TEXT_X + 30, grow = 1, min_h = 60 }, function(): any
		return { lane = lane() }
	end)
end

export type LaneGroup = { key: string, name: string, kind: "project" | "device", hue: string?, src: string?, emoji: string?, here: boolean?, cloud: boolean? }
export type Lane = {
	id: string,
	title: string,
	status: string?,
	agent: string?,
	at: number?,
	created: number?,
	corner: string?,
	project: { id: string, name: string, hue: string?, src: string?, emoji: string? }?,
	device: { id: string, name: string, here: boolean?, cloud: boolean? }?,
	branch: string?,
	detail: string?,
	faded: boolean?,
	group: LaneGroup?,
}
export type View = { compact: boolean?, organize: string?, sort: string?, details: { [string]: any }? }
export type LanesProps = {
	ports: boolean?,
	-- In the colony (its members' stem line): a port's tentacle in each
	-- row's gutter, the part's stem behind them.
	colony: (() -> number)?,
	id: string,
	list: string,
	label: string | Message,
	open: () -> boolean,
	on_toggle: () -> (),
	items: () -> { Lane },
	name: (lane: Lane) -> string,
	on_open: (lane: Lane) -> (),
	-- Grouped lists provide fold callbacks. Paging uses "all" for a flat list.
	group_open: ((key: string) -> boolean)?,
	on_group_toggle: ((key: string) -> ())?,
	expanded: (key: string) -> boolean,
	on_expand: (key: string, whole: boolean) -> (),
	view: (() -> View)?,
	flat: boolean?,
	on_archive: ((lane: Lane) -> ())?,
	menu: ((lane: Lane) -> { any }?)?,
	icon: ((lane: Lane) -> Icon.Name?)?,
	tooltip: ((lane: Lane) -> string)?,
	working_first: (() -> boolean)?,
	options: (() -> { ContextMenu.Entry }?)?,
	on_new: ((groups: { LaneGroup }) -> ())?,
	new_label: ((group: LaneGroup) -> string)?,
}

local function active(l: Lane): boolean
	local k = l.status
	return k == "working" or k == "running" or k == "input" or k == "approval" or k == "done" or k == "failed"
end

local function at_work(l: Lane): boolean
	return l.status == "working" or l.status == "running"
end

local function as_session(l: Lane): SessionRow.Session
	local k = if l.status == "running" then "working" else l.status
	return {
		id = l.id,
		title = l.title,
		status = if k and status.KINDS[k :: any] then k :: any else nil,
		agent = l.agent :: any,
		time = l.corner or l.at,
	}
end

type Item = {
	kind: "group" | "lane" | "pager",
	key: string,
	gkey: string,
	group: LaneGroup?,
	lane: Lane?,
	n: number?,
	pressing: string?,
	whole: boolean?,
	last: boolean?,
	path: { LaneGroup }?,
	through: boolean?,
}

function M.Lanes(props: LanesProps): Node
	local function view(): View
		return if props.view then props.view() else {}
	end
	local function on(option: string): boolean
		local d = view().details
		return not (d and d[option] == false)
	end
	local function harness(): boolean
		return props.icon ~= nil or on("harness")
	end
	local function keep(): boolean
		return on("keep_active")
	end
	local function compact(): boolean
		return view().compact ~= false
	end
	local function levels(): { string }
		if props.flat or not props.group_open or not props.on_group_toggle then return {} end
		return SessionRow.levels(view().organize)
	end
	local function organize(): string
		return SessionRow.organize_key(levels())
	end
	local function group_at(l: Lane, level: string, prefix: string): LaneGroup?
		if not (l.project or l.device) then
			return nil
		end
		if level == "project" then
			local p = l.project
			if p then
				return { key = `{prefix}project:{p.id}`, name = p.name, kind = "project", hue = p.hue or "gray", src = p.src, emoji = p.emoji, project = p.id }
			end
			return { key = `{prefix}project:none`, name = locale.s("shell.sidebar.chats"), kind = "project", hue = "gray" }
		end
		local d = l.device
		return {
			key = `{prefix}device:{if d then d.id else "none"}`,
			name = if d then d.name else locale.s("ds.sidebar.unknown_device"),
			kind = "device",
			here = d ~= nil and d.here == true,
			cloud = d ~= nil and d.cloud == true,
		}
	end
	local function detail_of(l: Lane): string
		if l.detail then
			return l.detail
		end
		return SessionRow.detail(
			if l.project then l.project.name else nil,
			if l.device then l.device.name else nil,
			l.branch,
			organize(),
			on("location"),
			on("branch")
		)
	end
	local function sort_key(l: Lane): number
		if view().sort == "created" then
			return l.created or l.at or -math.huge
		end
		return l.at or -math.huge
	end
	local all = ui.computed(props.items)
	local solo: Item? = nil
	local solo_state = ui.use_state(nil :: Item?)
	local items = ui.computed(function(): { Item }
		solo = nil
		local list = table.clone(all:get())
		local came: { [Lane]: number } = {}
		for i, l in list do
			came[l] = i
		end
		local first = props.working_first ~= nil and props.working_first()
		table.sort(list, function(a: Lane, b: Lane): boolean
			if first then
				local wa, wb = at_work(a), at_work(b)
				if wa ~= wb then
					return wa
				end
			end
			local x, y = sort_key(a), sort_key(b)
			if x ~= y then
				return x > y
			end
			return came[a] < came[b]
		end)
		type Node_ = { group: LaneGroup?, lanes: { Lane }, children: { Node_ }? }
		local function grouped(lanes: { Lane }, level: string?, prefix: string): { Node_ }
			local order: { string } = {}
			local by: { [string]: Node_ } = {}
			for _, l in lanes do
				local group = if level then group_at(l, level, prefix) else nil
				local key = if group then group.key else `{prefix}all`
				local g = by[key]
				if not g then
					g = { group = group, lanes = {} }
					by[key] = g
					table.insert(order, key)
				end
				table.insert(g.lanes, l)
			end
			local newest: { [string]: number } = {}
			local rank: { [string]: number } = {}
			for i, k in order do
				rank[k] = i
				local best = -math.huge
				for _, l in by[k].lanes do
					best = math.max(best, sort_key(l))
				end
				newest[k] = best
			end
			table.sort(order, function(a: string, b: string): boolean
				if newest[a] ~= newest[b] then
					return newest[a] > newest[b]
				end
				return rank[a] < rank[b]
			end)
			local out: { Node_ } = {}
			for _, k in order do
				table.insert(out, by[k])
			end
			return out
		end
		local lv = levels()
		local tops = grouped(list, lv[1], "")
		if lv[2] then
			for _, g in tops do
				if g.group then
					g.children = grouped(g.lanes, lv[2], `{g.group.key}/`)
				end
			end
		end
		local out: { Item } = {}
		local function pressing_of(lanes: { Lane }): string?
			local ss = {}
			for _, l in lanes do
				table.insert(ss, as_session(l))
			end
			return SessionRow.pressing(ss)
		end
		local function any_active(lanes: { Lane }): boolean
			for _, l in lanes do
				if active(l) then
					return true
				end
			end
			return false
		end
		local function emit(g: Node_, path: { LaneGroup }, only_active: boolean)
			local gkey = if g.group then g.group.key else "all"
			local here = table.clone(path)
			if g.group then
				table.insert(here, g.group)
				table.insert(out, { kind = "group", key = `g:{gkey}`, gkey = gkey, group = g.group, path = path, n = #g.lanes, pressing = pressing_of(g.lanes) })
			end
			local open = (g.group == nil or (props.group_open :: (string) -> boolean)(gkey)) and not only_active
			if g.children then
				local pkey = `{gkey}/groups`
				local whole = props.expanded(pkey)
				local spans: { { from: number, to: number } } = {}
				local hidden = 0
				for i, c in g.children do
					local active_here = keep() and any_active(c.lanes)
					if open then
						if whole or i <= M.LANE_FIRST or active_here then
							local from = #out + 1
							emit(c, here, false)
							table.insert(spans, { from = from, to = #out })
						else
							hidden += 1
						end
					elseif active_here then
						local from = #out + 1
						emit(c, here, true)
						table.insert(spans, { from = from, to = #out })
					end
				end
				local paged = open and ((whole and #g.children > M.LANE_FIRST) or hidden > 0)
				if paged then
					table.insert(out, { kind = "pager", key = `p:{pkey}`, gkey = pkey, group = g.group, path = here, n = hidden, whole = whole, last = true })
				end
				for i, span in spans do
					local final = i == #spans and not paged
					out[span.from].last = final
					if not final then
						for j = span.from + 1, span.to do
							out[j].through = true
						end
					end
				end
				return
			end
			local lanes = g.lanes
			local shown: { Lane } = {}
			local hidden = 0
			local whole = props.expanded(gkey)
			if open then
				for i, l in lanes do
					if whole or i <= M.LANE_FIRST or active(l) then
						table.insert(shown, l)
					else
						hidden += 1
					end
				end
			elseif keep() then
				for _, l in lanes do
					if active(l) then
						table.insert(shown, l)
					end
				end
			end
			local paged = open and ((whole and #lanes > M.LANE_FIRST) or hidden > 0)
			for i, l in shown do
				table.insert(out, { kind = "lane", key = `l:{l.id}`, gkey = gkey, group = g.group, path = here, lane = l, last = i == #shown and not paged })
			end
			if paged then
				local pager: Item = { kind = "pager", key = `p:{gkey}`, gkey = gkey, group = g.group, path = here, n = hidden, whole = whole, last = true }
				if #tops == 1 and #path == 0 then
					solo = pager
				else
					table.insert(out, pager)
				end
			end
		end
		for _, g in tops do
			emit(g, {}, false)
		end
		return out
	end)
	ui.effect(function()
		items:get()
		local was = solo_state:peek()
		local now = solo
		if was == nil and now == nil then
			return
		end
		if was and now and was.gkey == now.gkey and was.n == now.n and was.whole == now.whole then
			return
		end
		solo_state:set(if now then table.clone(now) else nil)
	end)
	local GAP = M.LANE_H - SessionRow.SLOT
	local function item_h(it: Item): number
		if it.kind == "lane" then
			if props.ports then return if props.colony then M.PORT_ROW else 40 end
			return SessionRow.row_h(compact(), detail_of(it.lane :: Lane)) + GAP
		end
		return M.LANE_H
	end
	local function total_h(rows: { Item }): number
		local h = 0
		for _, it in rows do
			h += item_h(it)
		end
		return h
	end
	local height = ui.computed(function(): number
		return total_h(items:get())
	end)
	local was = items:peek()
	local was_whole = solo ~= nil and solo.whole == true
	local away: { Item }? = nil
	local settles = ui.use_state(0)
	local drawn = ui.computed(function(): { Item }
		settles:get()
		local now_raw = items:get()
		local whole = solo ~= nil and solo.whole == true
		local here: { [string]: boolean } = {}
		local dirty = false
		for i = 1, #now_raw do
			local it = now_raw[i]
			if type(it) ~= "table" or it.key == nil or here[it.key] then
				dirty = true
			else
				here[it.key] = true
			end
		end
		local now = now_raw
		if dirty then
			table.clear(here)
			local deduped: { Item } = {}
			for i = 1, #now_raw do
				local it = now_raw[i]
				if type(it) == "table" and it.key ~= nil and not here[it.key] then
					here[it.key] = true
					table.insert(deduped, it)
				end
			end
			now = deduped
		end
		if whole or solo == nil then
			away = nil
		elseif was_whole then
			away = was
		end
		was, was_whole = now, whole
		if not away then
			return now
		end
		local out = table.clone(now)
		for _, it in away do
			if type(it) == "table" and it.key ~= nil and not here[it.key] then
				here[it.key] = true
				table.insert(out, it)
			end
		end
		return out
	end)
	local heights = ui.computed(function(): { number }
		local out = {}
		for i, it in drawn:get() do
			out[i] = item_h(it)
		end
		return out
	end)
	local drawn_h = ui.computed(function(): number
		return total_h(drawn:get())
	end)
	local shown = ui.use_state(height:peek())
	local target = shown:peek()
	local going: any = nil
	local slide = 0
	ui.effect(function()
		local to = height:get()
		if to == target then
			return
		end
		target = to
		drawn:peek()
		if going then
			going:cancel()
		end
		slide += 1
		local this = slide
		going = anime.animate(shown, motion.params({
			value = to,
			duration = SLIDE.duration,
			ease = SLIDE.ease,
			onComplete = function()
				if slide == this then
					going = nil
				end
				if away then
					away = nil
					settles:set(settles:peek() + 1)
				end
			end,
		}))
	end)
	local function list_h(): number
		return math.floor(math.min(shown:get(), drawn_h:get()) + 0.5)
	end
	local function trunk_of(g: LaneGroup?): number
		if g and g.kind == "project" and not on("project_icon") then
			return 12.5
		end
		return SessionRow.SLOT / 2
	end
	local function trunk_at(path: { LaneGroup }, depth: number): number
		local x = 0
		for i = 1, depth do
			x = (if i > 1 then x + SessionRow.BEND + SessionRow.REACH else 0) + trunk_of(path[i])
		end
		return x
	end
	local function tree_of(now: State<any>): () -> SessionRow.Tree?
		return function(): SessionRow.Tree?
			local it = now:get() :: Item?
			if it == nil then
				return nil
			end
			local path = it.path or {}
			local depth = if it.kind == "group" then #path else #path
			if depth == 0 then
				return nil
			end
			return {
				trunk = function(): number
					local cur = now:get() :: Item?
					return if cur then trunk_at(cur.path or {}, #(cur.path or {})) else 0
				end,
				last = function(): boolean
					local cur = now:get() :: Item?
					return cur == nil or cur.last == true
				end,
				through = function(): { number }
					local cur = now:get() :: Item?
					if cur and cur.through and cur.path and #cur.path >= 1 then
						return { trunk_at(cur.path, 1) }
					end
					return {}
				end,
			}
		end
	end
	local function pager(now: State<any>, id: string): Node
		local function whole(): boolean
			local it = now:get() :: Item?
			return it ~= nil and it.whole == true
		end
		return SessionRow.Pager {
			id = id,
			whole = whole,
			more = function(): number
				local it = now:get() :: Item?
				return if it then it.n or 0 else 0
			end,
			on_click = function()
				local it = now:peek() :: Item?
				if it then
					props.on_expand(it.gkey, not whole())
				end
			end,
			harness = harness,
			tree = tree_of(now),
		}
	end
	local function row(first: Item?, _index: State<number>, now: State<any>): Node
		if type(first) ~= "table" then
			return ui.div {}
		end
		local gkey = first.gkey
		if first.kind == "group" then
			local g = first.group :: LaneGroup
			local on_new = props.on_new
			local plus: Node? = nil
			if on_new and not g.cloud then
				local label = if props.new_label then props.new_label(g) else g.name
				plus = IconButton {
					id = `{props.list}-new-{gkey}`,
					icon = "plus",
					label = label,
					tooltip = label,
					size = "sm",
					tone = "quiet",
					on_click = function()
						local it = now:peek() :: Item?
						if not (it and it.group) then
							return
						end
						local groups = table.clone(it.path or {})
						table.insert(groups, it.group :: LaneGroup)
						on_new(groups)
					end,
				}
			end
			return ui.div {
				w_full = true,
				h = M.LANE_H,
				SessionRow.Header {
					trail = plus,
					tree = tree_of(now),
					gap = M.LANE_H - SessionRow.SLOT,
					leads = if g.kind == "project" then function(): boolean
						return on("project_icon")
					end else nil,
					name = function(): string
						local it = now:get() :: Item
						return if it.group then it.group.name else ""
					end,
					lead = function(badge: () -> any): Node
						if g.kind == "project" then
							return SessionRow.tile(ui.text {
								string.upper(string.sub(g.name, 1, 1)),
								text_size = "$font.size.xs",
								weight = "$font.weight.semibold",
							}, badge, g.hue or "gray", g.src, g.emoji, g.project)
						end
						return SessionRow.tile(Icon { name = if g.here then "laptop" elseif g.cloud then "cloud" else "remote-server", size = 12 }, badge)
					end,
					count = function(): number
						return (now:get() :: Item).n or 0
					end,
					open = function(): boolean
						return (props.group_open :: (string) -> boolean)(gkey)
					end,
					on_toggle = function()
						(props.on_group_toggle :: (string) -> ())(gkey)
					end,
					pressing = function(): any
						return (now:get() :: Item).pressing
					end,
				},
			}
		elseif first.kind == "pager" then
			return ui.div { w_full = true, h = M.LANE_H, pager(now, `{props.list}-pager-{gkey}`) }
		end
		local function lane(): Lane
			return (now:get() :: Item).lane :: Lane
		end
		local tip = props.tooltip
		if props.ports and props.colony then
			-- A port in the colony: a fishing tentacle let down from the stem
			-- beside it, waiting for a catch.
			local function open() props.on_open(lane()) end
			return ContextMenu {
				w_full = true, label = function(): string return props.name(lane()) end,
				items = function(): { any } return if props.menu then props.menu(lane()) or {} else {} end,
				M.Member {
					h = M.PORT_ROW,
					kind = function(): string return "tentacle" end,
					lane = props.colony,
					y = 2,
					seed = #tostring(lane().id or ""),
					row = ui.column {
						id = `breakwater-{lane().id}`, class = "panel-home-lane",
						role = "button", label = function(): string return props.name(lane()) end,
						grow = 1, basis = 0, min_w = 0, h_full = true,
						pl = ui.raw(8, "a member's words past its hover's lead"), pr = "$space.2", pt = ui.raw(6, "a port's name by its tentacle's top"),
						gap = ui.raw(2, "a port's name to its address"),
						rounded = ui.raw(5, "port row corner"), focusable = true, cursor = "pointer", focus = control.ring,
						hover = { bg = "$zeron.breakwater.hover" }, on_click = open,
						on_key = function(e: any): boolean?
							if (e.key == "Enter" or e.key == " ") and not (e.cmd or e.alt or e.ctrl) then
								open()
								return true
							end
							return nil
						end,
						tooltip = if tip then Tooltip { function(): string return tip(lane()) end } else nil,
						opacity = function(): number return if lane().faded then 0.5 else 1 end,
						ui.row {
							w_full = true, items = "center", gap = "$space.1",
							ui.text { function(): string return lane().title end, literal = true,
								grow = 1, min_w = 0, truncate = true, text_size = "$font.size.md", color = "$zeron.breakwater.body" },
							ui.text { function(): string return tostring(lane().corner or "") end, literal = true,
								shrink = 0, font = "$font.mono", text_size = "$font.size.sm", color = "$zeron.breakwater.accent" },
						},
						ui.text { function(): string return detail_of(lane()) end, literal = true,
							w_full = true, min_w = 0, truncate = true, text_size = "$font.size.xs", color = "$zeron.breakwater.quiet" },
					},
				},
			}
		end
		if props.ports then
			local function open() props.on_open(lane()) end
			return ContextMenu {
				w_full = true, label = function(): string return props.name(lane()) end,
				items = function(): { any } return if props.menu then props.menu(lane()) or {} else {} end,
				ui.row {
					id = `breakwater-{lane().id}`, class = "panel-home-lane",
					role = "button", label = function(): string return props.name(lane()) end,
					w_full = true, h = 40, px = ui.raw(2, "painted port inset"), gap = ui.raw(6, "port mark to service"), items = "start", pt = ui.raw(3, "port row leading"),
					rounded = ui.raw(5, "port row corner"), focusable = true, cursor = "pointer", focus = control.ring,
					hover = { bg = "$zeron.breakwater.hover" }, on_click = open,
					on_key = function(e: any): boolean?
						if (e.key == "Enter" or e.key == " ") and not (e.cmd or e.alt or e.ctrl) then
							open()
							return true
						end
						return nil
					end,
					tooltip = if tip then Tooltip { function(): string return tip(lane()) end } else nil,
					opacity = function(): number return if lane().faded then 0.5 else 1 end,
					Breakwater.mark("global", 18),
					ui.column {
						grow = 1, min_w = 0,
						ui.row {
							w_full = true, items = "center", gap = "$space.1",
							ui.text { function(): string return lane().title end, literal = true,
								grow = 1, min_w = 0, truncate = true, text_size = "$font.size.md", color = "$zeron.breakwater.body" },
							ui.text { function(): string return tostring(lane().corner or "") end, literal = true,
								shrink = 0, font = "$font.mono", text_size = "$font.size.sm", color = "$zeron.breakwater.accent" },
						},
						ui.text { function(): string return detail_of(lane()) end, literal = true,
							w_full = true, min_w = 0, truncate = true, text_size = "$font.size.xs", color = "$zeron.breakwater.quiet" },
					},
				},
			}
		end
		return ui.div {
			w_full = true,
			h = function(): number
				return item_h(now:get() :: Item)
			end,
			opacity = function(): number
				return if lane().faded then 0.5 else 1
			end,
			tooltip = if tip
				then Tooltip {
					function(): string
						return tip(lane())
					end,
				}
				else nil,
			tooltip_placement = if tip then require("@self/icon_button").placement("left") else nil,
			SessionRow.Row {
				compact = compact,
				detail = function(): string
					return detail_of(lane())
				end,
				branch = function(): boolean
					return on("branch") and lane().branch ~= nil
				end,
				title_lead = ui.presence(function(): string
					local p = lane().project
					return if p then `{p.name}\0{p.hue or ""}\0{p.src or ""}\0{p.emoji or ""}` else ""
				end, function(_key: string): Node
					local p = lane().project
					if not p then
						return ui.div {}
					end
					return Tile { label = p.name, hue = p.hue, src = p.src, emoji = p.emoji, size = 16, project = p.id }
				end),
				title_lead_shown = function(): boolean
					return on("project_icon") and lane().project ~= nil and not SessionRow.groups_by(organize(), "project")
				end,
				class = "panel-home-lane",
				-- (Blue Sea Dragon: a glyph a mark stands for, its mark: a port's
				-- jelly.)
				lead = if props.icon
					then ui.presence(function(): string
						return (props.icon :: (Lane) -> Icon.Name?)(lane()) or "global"
					end, function(name: string): Node
						local kind = PanelMarks.for_icon(name)
						if kind then
							return PanelMarks.Mark { kind = kind, size = 15 }
						end
						return ui.div { color = "$text.tertiary", Icon { name = name :: Icon.Name, size = 14 } }
					end, { shrink = 0 })
					else nil,
				cur = function(): SessionRow.Session
					return as_session(lane())
				end,
				name = function(): string
					return props.name(lane())
				end,
				on_click = function()
					props.on_open((now:peek() :: Item).lane :: Lane)
				end,
				harness = harness,
				tree = tree_of(now),
				gap = M.LANE_H - SessionRow.SLOT,
				menu = if props.menu
					then function(): { any }?
						return (props.menu :: (Lane) -> { any }?)(lane())
					end
					else nil,
				action = if props.on_archive
					then SessionRow.corner_button("ds.sidebar.archive", "archive-minimalistic", function()
						(props.on_archive :: (Lane) -> ())(lane())
					end)
					else nil,
			},
		}
	end
	local options = props.options
	local menu_open = ui.use_state(false)
	local hovered = ui.use_state(false)
	local open_at: ((x: number, y: number) -> boolean)? = nil
	local dots_ref = ui.ref()
	local dots: Node? = nil
	if options then
		dots = IconButton {
			id = `{props.id}-options`,
			ref = dots_ref,
			icon = "more-horizontal",
			label = locale.t("ds.sidebar.section_options"),
			tooltip = locale.s("ds.sidebar.section_options"),
			size = "sm",
			tone = "quiet",
			lit = menu_open,
			on_click = function()
				local el, at = dots_ref:peek(), open_at
				if not (el and at) then
					return
				end
				local menu_w = (ui.theme.get("zeron.menu.width") :: number?) or 232
				local x, y, w, h = el.x or 0, el.y or 0, el.width or 0, el.height or 0
				at(x + w - menu_w, y + h + 4)
			end,
		}
	end
	local colony_stem: Node? = nil
	if props.colony then
		local colony_lane = props.colony
		colony_stem = M.ColonyStem {
			lane = colony_lane,
			first = function(): number
				return 24 + ((ui.theme.get("zeron.list.gap") :: number?) or 2) + 2
			end,
			step = function(): number
				return M.PORT_ROW
			end,
			count = function(): number
				if not props.open() then
					return 0
				end
				local n = 0
				for _, it in drawn:get() do
					if it.kind == "lane" then n += 1 end
				end
				return n
			end,
		}
	end
	local part = ui.column {
		id = props.id,
		class = "panel-home-fold",
		w_full = true,
		gap = "$zeron.list.gap",
		colony_stem or ui.div { absolute = true, w = 0, h = 0 },
		if props.ports then ui.column {
			w_full = true, gap = if props.colony then 0 else ui.raw(6, "rule above Ports"),
			ui.div { h = if props.colony then 0 else 1, w_full = true, bg = "$zeron.breakwater.edge", aria_hidden = true },
			ui.row {
				id = `{props.id}-head`, role = "button", label = props.label, expanded = props.open,
				w_full = true, h = 24, pr = "$space.1", items = "center", rounded = "$radius.sm", cursor = "pointer",
				pl = if props.colony then ui.raw(M.TEXT_X, "the members' words' column") else nil,
				focusable = true, focus = control.ring, hover = { bg = "$zeron.breakwater.hover" },
				on_click = props.on_toggle,
				on_key = function(e: any): boolean?
					if (e.key == "Enter" or e.key == " ") and not (e.cmd or e.alt or e.ctrl) then
						props.on_toggle()
						return true
					end
					return nil
				end,
				ui.text { props.label, grow = 1, font = "$font.sans",
					text_size = if props.colony then "$font.size.sm" else "$font.size.md",
					weight = if props.colony then "$font.weight.medium" else "$font.weight.semibold",
					color = if props.colony then "$zeron.breakwater.quiet" else "$zeron.breakwater.title" },
				ui.presence(function(): string return if props.open() then "alt-arrow-down" else "alt-arrow-right" end,
					function(name: string): Node return ui.div { color = "$zeron.breakwater.quiet", Icon { name = name :: any, size = 12 } } end),
			},
		} else SessionRow.Section {
			title = props.label :: any,
			open = props.open,
			on_toggle = props.on_toggle,
			count = function(): number
				return #all:get()
			end,
			trail = dots,
			trail_shown = if dots
				then function(): boolean
					return hovered:get() or menu_open:get()
				end
				else nil,
			frame = {
				id = `{props.id}-head`,
				w_full = true,
				role = "button",
				label = props.label,
				expanded = props.open,
				focusable = true,
				focus = control.ring,
				rounded = M.inner(4),
				on_hover = if options
					then function(inside: boolean)
						hovered:set(inside)
					end
					else nil,
				on_key = function(e: any): boolean?
					if (e.key == "Enter" or e.key == " ") and not (e.cmd or e.ctrl or e.alt) then
						props.on_toggle()
						return true
					end
					return nil
				end,
			},
		},
		SessionRow.Fold {
			open = props.open,
			h = function(): number
				return list_h() + (if solo_state:get() then M.LANE_H else 0)
			end,
			body = ui.column {
				w_full = true,
				gap = 0,
				ui.div {
					w_full = true,
					overflow = "hidden",
					h = list_h,
					ui.list {
						id = props.list,
						data = drawn,
						key = function(it: Item): string
							return it.key
						end,
						row = row,
						height = M.LANE_H,
						heights = function(): { number }
							return heights:get()
						end,
						w_full = true,
						virtualize = "ancestor",
					},
				},
				ui.show(function(): boolean
					return solo_state:get() ~= nil
				end, pager(solo_state, `{props.list}-pager`)),
			},
		},
	}
	if not options then
		return part
	end
	return ContextMenu {
		label = locale.t("ds.sidebar.section_options"),
		open = menu_open,
		w_full = true,
		hook = function(at: (x: number, y: number) -> boolean)
			open_at = at
		end,
		items = function(): { ContextMenu.Entry }?
			return options()
		end,
		part,
	}
end

M.PAD_PT = PAD_PT

return M
