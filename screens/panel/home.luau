--!strict
-- The right panel opens on the project's shortcuts, Run actions and ports.
-- Side chats and subagents appear below them in the same scroll view.
--
--   Home.Page { key, session, open_kind, open_action,
--               showing }
--   Home.key(e)   a key nothing else took (the panel's, the window's): the
--                 home's letter, while it shows and no text field has the
--                 keyboard. Whether it took it.
--
-- A letter the home has no row for is passed on, for plugins' rows:
-- `panel_key`, provided on the page, a state of `{ key, n }` (`n` moves
-- with each press).

local ds = require("@ds")
local locale = require("@ds/locale")
local PanelHome = require("@ds/panel_home")
local Icon = require("@ds/icon")
local Tooltip = require("@ds/tooltip")
local sessions = require("@account/sessions")
local boundary = require("@app/screens/shell/boundary")
local store = require("@app/screens/chat/store")
local api = require("@app/screens/panel/home_api")
local Previews = require("@app/screens/panel/previews")
-- Blue Sea Dragon: the panel's ink marks, its tabs (a run action's), the chats'
-- forks under way, their states' words and their agents' names.
local PanelMarks = require("@ds/blue_dragon/panel_marks")
local Breakwater = require("@ds/blue_dragon/breakwater")
local MoonJelly = require("@ds/blue_dragon/jellyfish")
local CrabTag = require("@ds/blue_dragon/crab_tag")
-- Blue Sea Dragon: the page is one colony: a crab on
-- driftwood heads it, the openers ride its bells, the lanes hang off it.
local Colony = require("@ds/blue_dragon/colony")
local HarnessArt = require("@ds/blue_dragon/harness_art")
local panel_state = require("@app/screens/panel/state")
local chat_lanes = require("@app/screens/chat/lanes")
local status = require("@ds/status")
local agents = require("@account/agents")
local ContextMenu = require("@ds/context_menu")
local lanes_seen = require("@app/screens/panel/lanes_seen")

local M = {}

type Live = { letters: { [string]: () -> () }, showing: () -> boolean, pass: (letter: string) -> () }
local live: Live? = nil

local passed = ui.state("panel_home_key", { key = "", n = 0 } :: { key: string, n: number })
-- Switching chats builds a new page in the same panel. It starts at the last
-- page's measures, or its first frame lays out at a guess and the jelly, the
-- colony's stem and the bottom gap jump once it measures.
local measured = { w = 380, h = 0, bells = 0 }

function M.key(e: any): boolean
	local now = live
	if not now or e.editing or e.cmd or e.ctrl or e.alt or e.meta or e["repeat"] then
		return false
	end
	local k = e.key
	if type(k) ~= "string" or #k ~= 1 or not string.match(k, "%a") then
		return false
	end
	if not now.showing() then
		return false
	end
	local letter = string.upper(k)
	local run = now.letters[letter]
	if run then
		run()
		return true
	end
	now.pass(letter)
	return false
end

local folds = ui.persist("panel_home_folds", {} :: { [string]: boolean })
local working_first = ui.persist("panel_home_working_first", false)
local whole = ui.state("panel_home_whole", {} :: { [string]: boolean })

local actions_by = ui.state("panel_home_actions", {} :: { [string]: any })

local ACTION_ICONS = { "play", "test", "lint", "configure", "build", "debug" }

local function trim(s: string?): string
	return string.match(s or "", "^%s*(.-)%s*$") or ""
end

local function chat_of(id: string?): sessions.Chat?
	if not id then
		return nil
	end
	for _, c in sessions.now:get().chats do
		if c.id == id then
			return c
		end
	end
	return nil
end
local function device_of(id: string?): sessions.Device?
	for _, d in sessions.devices:get() do
		if d.id == id then
			return d
		end
	end
	return nil
end
local function project_of(id: string?): sessions.Project?
	if not id then
		return nil
	end
	for _, p in sessions.projects:get() do
		if p.id == id then
			return p
		end
	end
	return nil
end

export type Props = {
	key: string,
	session: string?,
	open_kind: (kind: string) -> (),
	open_action: (title: string, run: { [string]: any }) -> (),
	new_side_chat: ((session: string, at: { project: string?, device: string? }?) -> ())?,
	fork: ((session: string) -> ())?,
	side: ((session: string) -> { any })?,
	subagents: (() -> { any })?,
	open_side: ((session: string, child: any) -> ())?,
	open_subagent: ((session: string, sub: any) -> ())?,
	open_url: ((session: string, url: string) -> ())?,
	showing: () -> boolean,
}


type Place = {
	chat: () -> sessions.Chat?,
	device: () -> sessions.Device?,
	project: () -> sessions.Project?,
	branch: () -> string,
	away: () -> boolean,
	elsewhere: () -> boolean,
	branch_info: State<any>,
}

local function place_of(sid: string): Place
	local function chat(): sessions.Chat?
		return chat_of(sid)
	end
	local function device(): sessions.Device?
		local c = chat()
		return if c then device_of(c.device) else nil
	end
	local function project(): sessions.Project?
		local c = chat()
		return if c then project_of(c.project) else nil
	end
	local function branch(): string
		local c = chat()
		return trim(if c then c.branch else nil)
	end
	local function away(): boolean
		local d = device()
		return d ~= nil and not d.here and d.online == false
	end
	-- (This computer goes unsaid: another machine's name leads the line.)
	local function elsewhere(): boolean
		local d = device()
		return d ~= nil and not d.here
	end

	local branch_info = ui.state(`panel_home_branch.{sid}`, nil :: any)
	ui.effect(function()
		local c = chat()
		local now = if c and branch() ~= "" then { session = sid } else nil
		local was = branch_info:peek()
		if ui.json.encode(was) ~= ui.json.encode(now) then
			branch_info:set(now)
		end
	end)
	return {
		chat = chat, device = device, project = project, branch = branch,
		away = away, elsewhere = elsewhere, branch_info = branch_info,
	}
end

local function info(sid: string, width: State<number>): Node
	local at = place_of(sid)
	local device, project, branch, away, elsewhere = at.device, at.project, at.branch, at.away, at.elsewhere
	local branch_info = at.branch_info

	-- Blue Sea Dragon: where it runs, one quiet line: the project › its branch,
	-- and at its end what the branch adds over its base (the Git plugin's
	-- +N −M, in the branch's slot); another machine's name before them.
	local function sep(): Node
		return ui.text { "›", shrink = 0, text_size = "$font.size.sm", color = "$text.disabled" }
	end
	local GAP = ui.raw(5, "the place line's words to their separators")
	return ui.column {
		id = "panel-home-info",
		w_full = true,
		gap = "$zeron.list.gap",
		ui.row {
			id = "panel-home-place",
			w_full = true,
			h = 29,
			px = ui.raw(2, "project line inset"),
			gap = "$space.3",
			items = "center",
			color = "$zeron.breakwater.quiet",
			ui.show(elsewhere, ui.row {
				id = "panel-home-device",
				shrink = 1,
				min_w = 0,
				gap = GAP,
				items = "center",
				ui.text {
					function(): string
						local d = device()
						return if d then d.name else locale.s("panel.home.unknown_device")
					end,
					literal = true,
					min_w = 0,
					truncate = true,
					text_size = "$font.size.sm",
				},
				sep(),
			}),
			ui.text {
				function(): string
					local p = project()
					return if p then p.name else locale.s("panel.home.no_project")
				end,
				id = "panel-home-project",
				color = "$zeron.breakwater.title",
				font = "$font.sans", weight = "$font.weight.semibold",
				literal = true,
				shrink = 1,
				min_w = 0,
				truncate = true,
				text_size = function(): any return ui.raw(if width:get() <= 305 then 20 else 23, "Breakwater project title") end,
				tooltip = Tooltip {
					function(): string
						local p = project()
						return if p then p.path else ""
					end,
				},
			},
			ui.show(function(): boolean
				return branch() ~= ""
			end, ui.row {
				shrink = 1,
				min_w = 0,
				gap = GAP,
				items = "center",
				Breakwater.mark("git-branch", 15),
				ui.text {
					branch,
					id = "panel-home-branch",
					literal = true,
					min_w = 0,
					truncate = true,
					text_size = "$font.size.sm",
					tooltip = Tooltip { branch },
				},
			}),
			ui.div { grow = 1, min_w = 0 },
			ui.show(function(): boolean
				return branch() ~= ""
			end, ui.row {
				-- Plugins' part of the line (the Git plugin's +N −M): a slot no
				-- plugin can offer, under Zeron's own name, given the branch.
				id = "panel-home-branch-slot",
				shrink = 0,
				items = "center",
				provide = { panel_branch = branch_info },
				ui.slot("zeron.panel.branch", { direction = "row", items = "center" }),
			}),
			ui.show(away, ui.div {
				role = "img",
				shrink = 0,
				label = locale.t("panel.home.away"),
				tooltip = Tooltip { locale.t("panel.home.away") },
				color = "$warning",
				Icon { name = "wifi-off", size = 14 },
			}),
		},
		-- Plugins' rows of their own under the branch (GitHub's pull
		-- request), given the branch: no room of its own while empty (a row
		-- added brings its own gap over it), so nothing moves.
		ui.column {
			id = "panel-home-details",
			w_full = true,
			provide = { panel_details = branch_info },
			ui.slot("zeron.panel.details", { w_full = true }),
		},
	}
end

-- The project uses the clear band above the crab. Its branch and any remote
-- device share a narrower column beside the claws. Plugin details sit below the wood.
local HEAD_H = 150

local function colony_info(sid: string, width: State<number>): Node
	local at = place_of(sid)
	local device, project, branch, away, elsewhere = at.device, at.project, at.branch, at.away, at.elsewhere
	local branch_info = at.branch_info
	local function block(): number
		return math.min(width:get(), 600)
	end
	local function inset(): number
		return PanelHome.inset(width:get())
	end
	local function crab_scale(): number
		return Colony.crab_scale(block())
	end
	local counts_size = ui.use_state({ w = 0, h = 0 })
	local project_width = ui.use_state(0)
	local branch_wraps = ui.use_state(false)
	local function counts_right(): number
		return math.max(0, Colony.crab_right(block()) - inset() - counts_size:get().w / 2)
	end
	local function on_wood(): boolean
		local w, k = counts_size:get().w, crab_scale()
		if w > 111 * k or (block() < 285 and branch_wraps:get()) then return true end
		-- A wide title can reach over the claws when the crab stands at full height.
		local left = block() - 2 * inset() - counts_right() - w
		return k > 0.90 and 35 + project_width:get() > left
	end
	-- The words' column ends short of the crab's leftmost leg (the art
	-- places the crab so, stepping it down in a narrow panel).
	local function words_w(): number
		local w = block()
		local k = crab_scale()
		return math.min(math.max(0, w - 2 * inset() - 4), math.max(40, w - 14 - 182 * k - 6 - inset() - 2))
	end
	local function branch_w(): number
		local w = block()
		-- At its smallest scale the crab sits below both lines of branch text.
		local clear = math.clamp((284 - w) / 6, 0, 1)
		local beside = words_w()
		return beside + clear * (math.max(0, w - 2 * inset() - 4) - beside)
	end
	-- A long branch name breaks at its separators.
	local function branch_words(): string
		return (string.gsub(branch(), "([/%-_.])", "%1\u{200B}"))
	end
	local function project_name(): string
		local p = project()
		return if p then p.name else locale.s("panel.home.no_project")
	end
	local function mark(glyph: Node): Node
		return ui.row { w = 25, shrink = 0, items = "center", justify = "center", aria_hidden = true, glyph }
	end
	local icon = ui.computed(function(): any
		local p = project()
		return if p and p.icon and (p.icon.image or p.icon.emoji)
			then require("@app/screens/shell/project_look").of(p) else nil
	end)
	local project_mark = ui.show(function(): boolean
		local look = icon:get()
		return look ~= nil and look.src ~= nil
	end, function(): Node
		return ui.image { w = 17, h = 17, fit = "contain", src = function(): string
			local look = icon:get()
			return if look then look.src or "" else ""
		end }
	end, ui.text {
		function(): string
			local look = icon:get()
			if look and look.emoji then return look.emoji end
			local p = project()
			return if p then string.upper(string.match(p.name, "^" .. utf8.charpattern) or "") else ""
		end,
		literal = true, text_size = "$font.size.sm", weight = "$font.weight.semibold",
		color = "#eaf3ff",
	})
	return ui.column {
		id = "panel-home-info",
		w_full = true,
		Colony.Head({
			absolute = true,
			left = function(): number
				return -inset()
			end,
			w = block,
			top = ui.raw(-22, "the block's top padding: the crab's claws reach up into it"),
			bottom = ui.raw(-14, "the stem on through the gap below"),
		}),
		ui.div { w_full = true, h = HEAD_H },
		ui.column {
			id = "panel-home-place",
			absolute = true, left = 2, right = 2, top = -6, gap = "$space.1",
			HarnessArt.ProjectTrail({ absolute = true, left = 0, top = -10, w = 30,
				h = function(): number return if branch() ~= "" then 82 else 36 end }),
			ui.row {
				w_full = true, h = 32, items = "center", gap = "$space.2",
				mark(ui.show(function(): boolean return project() ~= nil end, project_mark,
					ui.div { color = "#eaf3ff", Icon { name = "folder-with-files", size = 13 } })),
				ui.text {
					project_name, id = "panel-home-project", literal = true,
					on_resize = function(s: Size) project_width:set(s.w) end,
					grow = 1, min_w = 0, truncate = true,
					font = "$font.sans", weight = "$font.weight.semibold", color = "$zeron.breakwater.title",
					text_size = function(): any return ui.raw(if width:get() <= 305 then 22 else 26, "project title above the crab") end,
					tooltip = Tooltip { function(): string
						local p = project()
						if not p then return "" end
						return if p.path and p.path ~= "" then p.name .. "\n" .. p.path else p.name
					end },
				},
			},
			ui.show(function(): boolean return branch() ~= "" end, ui.row {
				w = branch_w, min_w = 0, items = "start", gap = "$space.2",
				mark(HarnessArt.ActionMark("branch")),
				ui.text {
					branch_words, id = "panel-home-branch", label = branch, literal = true, min_w = 0, grow = 1,
					on_resize = function(s: Size) branch_wraps:set(s.h > 24) end,
					wrap = true, lines = 2, font = "$font.mono", text_size = "$font.size.sm",
					color = "$zeron.breakwater.accent", tooltip = Tooltip { branch },
				},
			}),
			ui.show(elsewhere, ui.row {
				id = "panel-home-device", w = words_w, min_w = 0, items = "center", gap = "$space.2",
				color = "$zeron.breakwater.quiet",
				mark(Icon { name = "laptop", size = 13 }),
				ui.text {
					function(): string
						local d = device()
						return if d then d.name else locale.s("panel.home.unknown_device")
					end,
					literal = true, min_w = 0, shrink = 1, truncate = true, text_size = "$font.size.xs",
				},
				ui.show(away, ui.div {
					role = "img", shrink = 0, label = locale.t("panel.home.away"),
					tooltip = Tooltip { locale.t("panel.home.away") }, color = "$warning",
					Icon { name = "wifi-off", size = 13 },
				}),
			}),
		},
		ui.row {
			id = "panel-home-foot",
			w_full = true,
			items = "start",
			gap = "$space.2",
			-- Plugins' rows of their own under the branch (GitHub's pull
			-- request), given the branch: no room while empty.
			ui.column {
				id = "panel-home-details",
				grow = 1,
				basis = 0,
				min_w = 0,
				provide = { panel_details = branch_info },
				ui.slot("zeron.panel.details", { w_full = true }),
			},
			-- The original footprint keeps PR rows and the painted stem in place.
			ui.show(function(): boolean return branch() ~= "" end, ui.div {
				aria_hidden = true, pointer_events = "none", shrink = 0,
				w = function(): number
					local width = counts_size:get().w
					return if width > 0 and on_wood() then width + counts_right() else width
				end,
				h = function(): number return counts_size:get().h end,
			}),
		},
		ui.show(function(): boolean return branch() ~= "" end, ui.row {
			id = "panel-home-branch-slot",
			absolute = true, items = "center",
			right = counts_right,
			top = function(): number
				-- Grip height in the painted header, less its 22-point top inset.
				if on_wood() then return HEAD_H end
				return 159.2 - 22 - 109 * crab_scale() - counts_size:get().h / 2
			end,
			on_resize = function(size: Size)
				local last = counts_size:peek()
				if last.w ~= size.w or last.h ~= size.h then
					counts_size:set({ w = size.w, h = size.h })
				end
			end,
			provide = { panel_branch = branch_info },
			theme = { ["space.1"] = 10, ["font.size.xs"] = 12 },
			CrabTag(counts_size, crab_scale, on_wood),
			ui.slot("zeron.panel.branch", { direction = "row", items = "center" }),
		}),
	}
end


-- In the colony: the stem straight down a part with no members, on
-- through the gap under it.
local function straight_stem(lane: () -> number): Node
	local function zero(): number
		return 0
	end
	return PanelHome.ColonyStem {
		lane = lane,
		first = zero,
		step = function(): number
			return 1
		end,
		count = zero,
	}
end
-- A part shown while `shown` says: in the colony, while it's hidden, the
-- stem still runs through where it would be, so it never breaks.
local function colony_part(lane: (() -> number)?, shown: () -> boolean, node: Node): Node
	if not lane then
		return ui.show(shown, node)
	end
	return ui.column {
		w_full = true,
		ui.show(function(): boolean
			return not shown()
		end, straight_stem(lane)),
		ui.show(shown, node),
	}
end

-- (`colony`: in the colony, its members' stem line: each action a
-- feeding polyp hanging off the stem, its name beside.)
local function actions(props: Props, sid: string, colony: (() -> number)?): Node
	local function context(): { space: string, device: string, slot: string }?
		local c = chat_of(sid)
		if not c then
			return nil
		end
		local p = project_of(c.project)
		if not p or p.device ~= c.device then
			return nil
		end
		return { space = p.id, device = c.device, slot = `{c.device}|{p.id}` }
	end
	local ctx = ui.computed(function(): string?
		local c = context()
		return if c then c.slot else nil
	end)
	local function now(): any
		local slot = ctx:get()
		return if slot then actions_by:get()[slot] else nil
	end
	local function load(c: { space: string, device: string, slot: string })
		local was = actions_by:peek()[c.slot]
		actions_by:set_key(c.slot, { state = "loading", snapshot = if was then was.snapshot else nil })
		api.actions(c.space, c.device):after(function(snapshot: any)
			actions_by:set_key(c.slot, { state = "ready", snapshot = snapshot })
		end, function(err: any)
			local m = if type(err) == "table" and err.message then tostring(err.message) else tostring(err)
			local before = actions_by:peek()[c.slot]
			actions_by:set_key(c.slot, {
				state = if m == "unsupported" then "unsupported" else "failed",
				message = m,
				snapshot = if before then before.snapshot else nil,
			})
		end)
	end
	ui.effect(function()
		local slot = ctx:get()
		if not slot or actions_by:peek()[slot] then
			return
		end
		local c = context()
		if c then
			load(c)
		end
	end)

	local editing = ui.use_state(false)
	local deleting = ui.use_state(false)
	local edit_id = ui.use_state(nil :: string?)
	local name = ui.use_state("")
	local command = ui.use_state("")
	local icon = ui.use_state("play")
	local setup = ui.use_state(false)
	local problem = ui.use_state(nil :: string?)
	local saving = ui.use_state(false)
	local function edit(a: any?)
		edit_id:set(if a then a.id else nil)
		name:set(if a then a.name or "" else "")
		command:set(if a then a.command or "" else "")
		icon:set(if a and a.icon then a.icon else "play")
		setup:set(a ~= nil and a.setup == true)
		problem:set(nil)
		saving:set(false)
		editing:set(true)
	end
	local function save()
		local c = context()
		if not c or saving:peek() then
			return
		end
		local n, cmd = trim(name:peek()), trim(command:peek())
		local why: string? = nil
		if n == "" then
			why = "name"
		elseif utf8.len(n) and (utf8.len(n) :: number) > 80 then
			why = "name_long"
		elseif cmd == "" then
			why = "command"
		elseif #cmd > 16 * 1024 then
			why = "command_long"
		end
		if why then
			problem:set(locale.s(`panel.home.editor.err_{why}`))
			return
		end
		saving:set(true)
		problem:set(nil)
		api.save_action(c.space, c.device, { id = edit_id:peek(), name = n, command = cmd, icon = icon:peek(), setup = setup:peek() }):after(function(snapshot: any)
			actions_by:set_key(c.slot, { state = "ready", snapshot = snapshot })
			saving:set(false)
			editing:set(false)
		end, function(err: any)
			saving:set(false)
			problem:set(if type(err) == "table" and err.message then tostring(err.message) else tostring(err))
		end)
	end
	local function delete()
		local c = context()
		local id = edit_id:peek()
		if not c or not id then
			return
		end
		saving:set(true)
		api.delete_action(c.space, c.device, id):after(function(snapshot: any)
			actions_by:set_key(c.slot, { state = "ready", snapshot = snapshot })
			saving:set(false)
			editing:set(false)
		end, function(err: any)
			saving:set(false)
			problem:set(if type(err) == "table" and err.message then tostring(err.message) else tostring(err))
		end)
	end
	local function run(a: any)
		local c = context()
		local s = now()
		if not c or not s or s.state ~= "ready" then
			return
		end
		props.open_action(a.name, { space = c.space, device = c.device, chat = sid, action = a.id })
	end

	local list = ui.computed(function(): { any }
		local s = now()
		local snap = if s then s.snapshot else nil
		return if snap then snap.actions or {} else {}
	end)
	local imports = ui.computed(function(): { any }
		local s = now()
		local snap = if s then s.snapshot else nil
		return if snap then snap.importable or {} else {}
	end)
	local function can_run(): boolean
		local s = now()
		return s ~= nil and s.state == "ready"
	end
	-- Blue Sea Dragon: each action a chip on one wrapping row: the run fin, its
	-- name, and "Running" while its terminal tab is open (a press then
	-- brings that tab to the front). Edit (on the part's title) turns the
	-- chips to editing them, with Add action among them.
	local editing_runs = ui.use_state(false)
	local function running_tab(id: string?): string?
		if not id then
			return nil
		end
		for _, t in panel_state.of(props.key).tabs do
			if t.kind == "terminal" and type(t.run) == "table" and t.run.action == id then
				return t.id
			end
		end
		return nil
	end
	local CHIP_H = 30
	local function chip(p: { [string]: any }): Node
		local box: { [any]: any } = {
			class = p.class,
			id = p.id,
			h = CHIP_H,
			shrink = 0,
			max_w = ui.raw(240, "a run chip's longest, its name fading past it"),
			pl = ui.raw(5, "the fin's canvas is its pad wider than its box"),
			pr = ui.raw(11, "a run chip's words to its edge"),
			gap = ui.raw(5, "a run chip's fin to its name, past the canvas's pad"),
			items = "center",
			rounded = PanelHome.inner(2),
			bg = if p.id == "panel-home-add-action" then "#00000000" else "$zeron.panel.chip",
			color = p.color or "$text.secondary",
			hover = { bg = "$hover", color = "$text.primary" },
			focus = require("@ds/control").ring,
			role = "button",
			label = p.label,
			focusable = true,
			cursor = p.cursor or "pointer",
			opacity = p.opacity,
			tooltip = p.tooltip,
			tooltip_placement = require("@ds/icon_button").placement("bottom"),
			on_hover = p.on_hover,
			on_click = p.on_click,
			on_key = function(e: any): boolean?
				if (e.key == "Enter" or e.key == " ") and not (e.cmd or e.ctrl or e.alt) then
					p.on_click()
					return true
				end
				return nil
			end,
		}
		-- (Its fin mark: in the colony the member is its mark.)
		if p.mark and not colony then
			table.insert(box, p.mark)
		end
		for _, n in p.kids do
			table.insert(box, n)
		end
		if not colony then
			return ui.row(box)
		end
		box.h, box.max_w, box.h_full = nil, nil, true
		box.grow, box.basis, box.min_w = 1, 0, 0
		box.pl, box.pr = ui.raw(8, "a member's words past its hover's lead"), "$space.2"
		box.gap = "$space.2"
		box.bg = "#00000000"
		box.hover = { bg = "$zeron.breakwater.hover", color = "$text.primary" }
		return PanelHome.Member {
			h = PanelHome.RUN_ROW,
			kind = p.member,
			lane = colony,
			y = PanelHome.NODE_Y,
			seed = p.seed,
			row = ui.row(box),
		}
	end
	local function action_row(_a: any, _i: State<number>, a: State<any>): Node
		local hovered = ui.use_state(false)
		local function live(): boolean
			return running_tab(a:get().id) ~= nil
		end
		return chip {
			class = "panel-home-action",
			member = function(): string
				return if live() then "polyp.run" else "polyp.idle"
			end,
			seed = #tostring(a:peek().id or ""),
			color = if colony then "$text.primary" else nil,
			label = function(): string
				return locale.s(if editing_runs:get() then "panel.home.edit_named" else "panel.home.run_named", { name = a:get().name })
			end,
			tooltip = Tooltip {
				function(): string
					local now_a = a:get()
					return if type(now_a.command) == "string" and now_a.command ~= "" then now_a.command else now_a.name
				end,
			},
			cursor = function(): string
				return if can_run() or editing_runs:get() then "pointer" else "default"
			end,
			opacity = function(): number
				return if can_run() or editing_runs:get() then 1 else 0.5
			end,
			on_hover = function(inside: boolean)
				hovered:set(inside)
			end,
			on_click = function()
				if editing_runs:peek() then
					edit(a:peek())
					return
				end
				local open = running_tab(a:peek().id)
				if open then
					panel_state.activate(props.key, open)
				else
					run(a:peek())
				end
			end,
			mark = PanelMarks.Mark {
				kind = "run",
				size = 16,
				state = function(): string?
					return if live() then "work" else nil
				end,
				hover = function(): boolean
					return hovered:get()
				end,
			},
			kids = {
				ui.text {
					function(): string
						local now_a = a:get()
						return if now_a.setup then locale.s("panel.home.setup_suffix", { name = now_a.name }) else now_a.name
					end,
					literal = true,
					min_w = 0,
					shrink = 1,
					truncate = true,
					text_size = "$font.size.md",
				},
				ui.show(function(): boolean
					return live() and not editing_runs:get()
				end, ui.text { "Running", literal = true, shrink = 0, text_size = "$font.size.xs", color = "$zeron.ink.t2" }),
				ui.show(function(): boolean
					return editing_runs:get()
				end, ui.div { shrink = 0, color = "$text.tertiary", Icon { name = "settings-minimalistic", size = 12 } }),
			},
		}
	end
	local function import_row(_d: any, _i: State<number>, d: State<any>): Node
		local function bring()
			local now_d = d:peek()
			edit({ name = now_d.name, command = now_d.command, icon = now_d.icon, setup = now_d.setup })
		end
		return chip {
			class = "panel-home-import",
			member = function(): string
				return "polyp.add"
			end,
			seed = #tostring(d:peek().name or ""),
			color = "$text.tertiary",
			label = function(): string
				return locale.s("panel.home.import_named", { name = d:get().name })
			end,
			on_click = bring,
			mark = PanelMarks.Mark { kind = "run", size = 16 },
			kids = {
				ui.text {
					function(): string
						return d:get().name
					end,
					literal = true,
					min_w = 0,
					shrink = 1,
					truncate = true,
					text_size = "$font.size.md",
				},
				ui.text { locale.t("panel.home.import"), shrink = 0, text_size = "$font.size.xs", color = "$text.tertiary" },
			},
		}
	end
	local function note(text: () -> string): Node
		return ui.text {
			text,
			literal = true,
			w_full = true,
			pl = if colony then ui.raw(PanelHome.TEXT_X, "the members' words' column") else "$space.2",
			pr = "$space.2",
			py = "$space.1",
			wrap = true,
			text_size = "$font.size.sm",
			color = "$text.tertiary",
		}
	end

	local function icon_choice(n: string): Node
		local function on(): boolean
			return icon:get() == n
		end
		return ui.button {
			class = "panel-home-icon-choice",
			role = "radio",
			label = locale.t(`panel.home.editor.icon_{n}`),
			tooltip = locale.s(`panel.home.editor.icon_{n}`),
			checked = on,
			w = 34,
			h = 34,
			items = "center",
			justify = "center",
			rounded = "$radius.lg",
			cursor = "pointer",
			bg = function(): string
				return if on() then "$zeron.selected.flat.bg" else "#00000000"
			end,
			color = function(): string
				return if on() then "$text.primary" else "$text.secondary"
			end,
			hover = { bg = "$hover", color = "$text.primary" },
			focus = require("@ds/control").ring,
			on_click = function()
				icon:set(n)
			end,
			Icon { name = `action-{n}` :: any, size = 16 },
		}
	end
	local icons: { Node } = {}
	for _, n in ACTION_ICONS do
		table.insert(icons, icon_choice(n))
	end

	local editor = ds.Dialog {
		open = editing,
		size = "md",
		title = function(): string
			return locale.s(if edit_id:get() then "panel.home.editor.edit_title" else "panel.home.editor.add_title")
		end,
		confirm = {
			label = function(): string
				return locale.s(if saving:get() then "panel.home.editor.saving" else "panel.home.editor.save")
			end,
			keep_open = true,
			on_click = save,
		},
		ds.TextField { value = name, label = locale.t("panel.home.editor.name"), w_full = true, autofocus = true },
		ds.TextArea { value = command, label = locale.t("panel.home.editor.command"), rows = 3, max_rows = 8, w_full = true, font = "$font.mono" },
		ui.column {
			w_full = true,
			gap = "$space.2",
			ui.text { locale.t("panel.home.editor.icon"), text_size = "$font.size.sm", weight = "$font.weight.medium", color = "$text.secondary" },
			ui.row { id = "panel-home-icons", role = "radiogroup", label = locale.t("panel.home.editor.icon"), gap = "$space.1", table.unpack(icons) },
		},
		ds.Checkbox { value = setup, label = locale.t("panel.home.editor.setup") },
		ui.show(function(): boolean
			return problem:get() ~= nil
		end, ui.text {
			function(): string
				return problem:get() or ""
			end,
			id = "panel-home-editor-problem",
			literal = true,
			wrap = true,
			text_size = "$font.size.sm",
			color = "$danger",
		}),
		ui.show(function(): boolean
			return edit_id:get() ~= nil
		end, ui.row {
			w_full = true,
			ds.Button {
				locale.t("panel.home.editor.delete"),
				tone = "ghost",
				size = "sm",
				color = "$danger",
				on_click = function()
					deleting:set(true)
				end,
			},
		}),
	}
	local confirm_delete = ds.Dialog {
		open = deleting,
		tone = "danger",
		title = locale.t("panel.home.editor.delete_title") :: any,
		body = function(): string
			return locale.s("panel.home.editor.delete_body", { name = trim(name:get()) })
		end,
		confirm = { label = locale.t("panel.home.editor.delete_confirm") :: any, on_click = delete },
	}

	-- Its title's Edit: the chips turn to editing them (and back, Done).
	local edit_toggle = ui.button {
		id = "panel-home-actions-edit",
		label = function(): string
			return if editing_runs:get() then "Done" else locale.s("common.edit")
		end,
		h = 22,
		px = "$space.2",
		rounded = PanelHome.inner(3),
		text_size = "$font.size.sm",
		color = "$text.tertiary",
		bg = "#00000000",
		hover = { bg = "$hover", color = "$text.secondary" },
		focus = require("@ds/control").ring,
		on_click = function()
			editing_runs:set(not editing_runs:peek())
		end,
		ui.text {
			function(): string
				return if editing_runs:get() then "Done" else locale.s("common.edit")
			end,
			literal = true,
		},
	}
	local CHIP_GAP = if colony then 0 else ui.raw(4, "run chips' gap, on their line and between lines")
	local function adding(): boolean
		local s = now()
		return editing_runs:get() or (s ~= nil and s.state == "ready" and #list:get() == 0)
	end
	local colony_stem: Node = if colony
		then PanelHome.ColonyStem {
			lane = colony,
			first = function(): number
				return 24 + ((ui.theme.get("zeron.list.gap") :: number?) or 2) + PanelHome.NODE_Y
			end,
			step = function(): number
				return PanelHome.RUN_ROW
			end,
			count = function(): number
				return #list:get() + #imports:get() + (if adding() then 1 else 0)
			end,
		}
		else ui.div { absolute = true, w = 0, h = 0 }
	-- (In the colony its rows come straight under its title, the stem's
	-- nodes counted from there: what it's loading or why it failed below.)
	local heading = PanelHome.Heading {
		colony = colony ~= nil,
		label = "Run",
		trail = ui.show(function(): boolean
			local s = now()
			return s ~= nil and s.state == "ready"
		end, edit_toggle),
	}
	local loading_note = ui.show(function(): boolean
		local s = now()
		return (s == nil or s.state == "loading") and #list:get() == 0
	end, note(function(): string
		return locale.s("panel.home.actions_loading")
	end))
	local failed_note = ui.show(function(): boolean
		local s = now()
		return s ~= nil and s.state == "failed"
	end, ui.column {
		w_full = true,
		gap = "$zeron.list.gap",
		note(function(): string
			local s = now()
			return if s and s.message then s.message else ""
		end),
		PanelHome.Row {
			id = "panel-home-actions-retry",
			icon = "refresh",
			label = locale.t("panel.home.retry"),
			tone = "muted",
			on_click = function()
				local c = context()
				if c then
					load(c)
				end
			end,
		},
	})
	local rows = ui.column {
		id = "panel-home-action-chips",
		w_full = true,
		px = if colony then 0 else "$space.1",
		gap = CHIP_GAP,
		ui.each(list, action_row, {
			key = function(a: any): string
				return a.id
			end,
			direction = if colony then "column" else "row",
			wrap = colony == nil,
			w_full = true,
			gap = CHIP_GAP,
		}),
		ui.each(imports, import_row, {
			key = function(d: any): string
				return d.name
			end,
			direction = if colony then "column" else "row",
			wrap = colony == nil,
			w_full = true,
			gap = CHIP_GAP,
		}),
		-- Add action: while editing, or with none yet.
		ui.show(adding, ui.row {
			w_full = true,
			chip {
				id = "panel-home-add-action",
				member = function(): string
					return "polyp.add"
				end,
				seed = 3,
				color = "$text.tertiary",
				label = locale.t("panel.home.add_action"),
				on_click = function()
					edit(nil)
				end,
				kids = {
					ui.row { w = if colony then 14 else 20, h = 20, shrink = 0, items = "center", justify = "center", Icon { name = "plus", size = 14 } },
					ui.text { locale.t("panel.home.add_action"), min_w = 0, shrink = 1, truncate = true, text_size = "$font.size.md" },
				},
			},
		}),
	}
	local issue_note = ui.show(function(): boolean
		local s = now()
		return s ~= nil and s.snapshot ~= nil and s.snapshot.issue ~= nil
	end, note(function(): string
		local s = now()
		return if s and s.snapshot and s.snapshot.issue then s.snapshot.issue else ""
	end))
	local column: { [any]: any } = { id = "panel-home-actions", w_full = true, gap = "$zeron.list.gap", colony_stem, heading }
	for _, n in (if colony then { rows, loading_note, failed_note } else { loading_note, failed_note, rows }) do
		table.insert(column, n)
	end
	table.insert(column, issue_note)
	table.insert(column, ui.div { hook = false, editor, confirm_delete })
	return colony_part(colony, function(): boolean
		local s = now()
		return ctx:get() ~= nil and not (s and s.state == "unsupported")
	end, ui.column(column))
end


-- (`colony`: in the colony, its members' stem line: each port a fishing
-- tentacle let down from the stem, each chat a swimmer off it.)
local function lanes(props: Props, sid: string, colony: (() -> number)?): (Node, Node)
	local function fold(part: string): () -> boolean
		return function(): boolean
			return folds:get()[`{sid}/{part}`] ~= true
		end
	end
	local function toggle(part: string): () -> ()
		return function()
			local k = `{sid}/{part}`
			folds:set_key(k, if folds:peek()[k] == true then nil else true)
		end
	end
	local function shown_whole(part: string): (key: string) -> boolean
		return function(key: string): boolean
			return whole:get()[`{sid}/{part}/{key}`] == true
		end
	end
	local function show_whole(part: string): (key: string, on: boolean) -> ()
		return function(key: string, on: boolean)
			whole:set_key(`{sid}/{part}/{key}`, if on then true else nil)
		end
	end
	local function remote_device_name(id: string?): string?
		local device = device_of(id)
		if device then
			return if device.cloud or device.platform == "cloud" or device.here == false then device.name else nil
		end
		if id == "cloud" or (id and string.sub(id, 1, 6) == "cloud-") then
			return locale.s("settings.projects.cloud")
		end
		return nil
	end
	local function showing(id: string, status: string?, at: number?): string?
		if (status == "done" or status == "failed") and not lanes_seen.unseen({ id = id, status = status, at = at }) then
			return nil
		end
		return status
	end
	local side = ui.computed(function(): { any }
		local out = {}
		for _, c in (if props.side then props.side(sid) else {}) do
			table.insert(out, {
				id = c.id,
				title = c.title,
				status = showing(c.id, c.status, c.updated),
				agent = c.agent,
				at = c.updated,
				child = c,
				remote_device = remote_device_name(c.device),
			})
		end
		return out
	end)
	local subs = ui.computed(function(): { any }
		local s = store.session:get()
		if not s or s.id ~= sid or not props.subagents then
			return {}
		end
		-- Use the session's harness when a subagent has no agent of its own.
		local parent = chat_of(sid)
		local harness = if parent then parent.agent else nil
		local out = {}
		for _, a in props.subagents() do
			table.insert(out, {
				id = a.ref,
				title = a.title,
				status = showing(a.ref, a.status, a.at),
				agent = a.agent or harness,
				at = a.at,
				sub = a,
			})
		end
		return out
	end)
	local function side_menu(l: any): { any }?
		local sidebar: any = boundary.load("@app/screens/shell/sidebar")
		if sidebar and sidebar.session_menu then
			return sidebar.session_menu(l.id)
		end
		return nil
	end
	local function unread(): { any }
		local out = {}
		for _, list in { side:get(), subs:get() } do
			for _, l in list do
				if l.status == "done" or l.status == "failed" then
					table.insert(out, { id = l.id, at = l.at })
				end
			end
		end
		return out
	end
	local function lanes_options(): { any }
		local waiting = unread()
		return {
			{
				label = locale.s("panel.home.working_first"),
				icon = "status-working",
				checked = function(): boolean
					return working_first:get()
				end,
				keep_open = true,
				on_select = function()
					working_first:set(not working_first:peek())
				end,
			},
			{ separator = true },
			{
				label = locale.s("panel.home.mark_all_read"),
				icon = "check-circle",
				disabled = #waiting == 0,
				on_select = function()
					lanes_seen.mark_all(waiting)
				end,
			},
		}
	end
	ui.effect(function()
		if props.showing() then
			ui.on_cleanup(Previews.use(sid))
		end
	end)
	local held = Previews.hold(function(): string?
		return sid
	end)
	local ports = ui.computed(function(): { any }
		local out = {}
		for _, sv in held() do
			local host = string.match(sv.url or "", "^%a+://([^/]+)") or ""
			local name = if sv.name and sv.name ~= "" then sv.name else host
			local process = if type(sv.process) == "string" and sv.process ~= "" then sv.process else nil
			table.insert(out, {
				id = `port:{sv.id}:{sv.port}`,
				title = process or name,
				corner = `:{sv.port}`,
				detail = if sv.remote and sv.device and sv.device ~= "" then `{sv.device} · {host}` else host,
				url = sv.url,
				faded = sv.closed == true,
				command = if type(sv.command) == "string" and sv.command ~= "" then sv.command else nil,
				closed = sv.closed == true,
			})
		end
		return out
	end)
	local function port_tip(l: any): string
		local says = l.command or l.url or l.title
		return if l.closed then `{locale.s("panel.home.port_closed")}\n{says}` else says
	end
	local function port_menu(l: any): { any }?
		local url = l.url
		if type(url) ~= "string" or url == "" then
			return nil
		end
		return M.port_menu(url, function()
			if props.open_url then
				props.open_url(sid, url)
			end
		end)
	end
	local trouble = ui.computed(function(): string?
		for _, l in ports:get() do
			if not l.closed then
				return Previews.trouble(sid)
			end
		end
		return nil
	end)
	-- Blue Sea Dragon: the chats, listed as conversations: each its mark (a side
	-- chat's bubble, a fork's branch, a subagent's egg), its title, what it's
	-- doing (or when it last moved) and a line saying what it is. Side chats
	-- and forks first, newest first; then the main chat's subagents, which
	-- report to it ("Main chat ·"). Those at work first with the part's
	-- Working first (its title's menu, with Mark all done as read).
	local function at_work(k: string?): boolean
		return k == "working" or k == "running" or k == "connecting" or k == "waiting"
	end
	local function agent_name(id: string?): string?
		if not id or id == "" then
			return nil
		end
		local now = agents.now:get()
		for _, a in (if type(now) == "table" then now.list or {} else {}) do
			if a.id == id then
				return a.name
			end
		end
		return nil
	end
	local chats = ui.computed(function(): { any }
		local out = {}
		local listed: { [string]: boolean } = {}
		local forking = chat_lanes.forks:get()
		for _, l in side:get() do
			listed[l.id] = true
			local c = l.child or {}
			local f = forking[l.id]
			table.insert(out, {
				id = l.id,
				kind = if f then "fork" elseif c.child_kind == "subagent" then "sub" else "side",
				fork = if f then f.state else nil,
				title = l.title,
				raw = c.status,
				status = l.status,
				at = l.at,
				agent = l.agent,
				remote_device = l.remote_device,
				lane = l,
				side = true,
			})
		end
		for _, l in subs:get() do
			-- (A subagent chat a Zeron chat started is a child already listed.)
			if not listed[l.id] then
				local a = l.sub or {}
				table.insert(out, {
					id = l.id,
					kind = "sub",
					title = l.title,
					raw = a.status,
					status = l.status,
					at = l.at,
					agent = l.agent,
					lane = l,
					side = false,
				})
			end
		end
		if working_first:get() then
			local busy, rest = {}, {}
			for _, r in out do
				table.insert(if at_work(r.raw) then busy else rest, r)
			end
			for _, r in rest do
				table.insert(busy, r)
			end
			out = busy
		end
		return out
	end)
	-- What it's doing, for its mark: at work, a reply not yet seen, or (a
	-- subagent's) done.
	local function mark_state(r: any): string?
		if at_work(r.raw) or r.fork == "forking" then
			return "work"
		end
		if r.kind == "sub" then
			if r.raw == "done" or r.raw == "failed" or r.raw == "completed" or (r.raw == nil and r.side) then
				return "done"
			end
			return nil
		end
		return if r.status == "done" then "new" else nil
	end
	-- Its corner: what it's doing, in its ink, else when it last moved.
	local function corner(r: any): (string, string)
		if r.fork == "forking" then
			return "Forking", "$zeron.ink.t2"
		elseif r.fork == "failed" then
			return "Didn't fork", "$danger"
		elseif at_work(r.raw) then
			return "Working", "$zeron.ink.t2"
		elseif r.status == "done" then
			return (if r.kind == "sub" then "Done" else "New reply"), "$zeron.ink.peach"
		elseif r.status == "failed" then
			return "Failed", "$danger"
		elseif r.status == "input" or r.status == "approval" then
			return "Needs you", "$zeron.ink.peach"
		end
		local t = r.at
		return (if type(t) == "number" then status.ago(status.since(t)) else ""), "$text.tertiary"
	end
	local function swimmer(r: any): string
		if r.fork == "forking" or at_work(r.raw) then
			return "swimmer.working"
		elseif r.fork == "failed" or r.status == "failed" or r.status == "input" or r.status == "approval" then
			return "swimmer.needs"
		end
		return "swimmer.done"
	end
	-- (In the colony, a swimmer's middle: off the stem, down its row; the
	-- chat's mark rides in its bell.)
	local SWIM_DX, SWIM_Y = -4, PanelHome.CHAT_ROW / 2
	local function about(r: any): string
		local bits = {}
		if r.kind == "sub" then
			table.insert(bits, "Subagent")
		elseif r.kind == "fork" then
			table.insert(bits, "Fork")
		else
			table.insert(bits, "Side chat")
		end
		local who = agent_name(r.agent)
		if who then
			table.insert(bits, who)
		end
		if r.remote_device then
			table.insert(bits, `on {r.remote_device}`)
		end
		return table.concat(bits, " · ")
	end
	local function chat_open(r: any)
		if r.side then
			if props.open_side then
				props.open_side(sid, r.lane.child)
			end
		elseif props.open_subagent then
			props.open_subagent(sid, r.lane.sub)
		end
	end
	-- Each row has two single lines. A visible row supplies their actual
	-- height, including the user's font metrics, to the offscreen rows.
	local row_height = ui.use_state(53)
	local function measure_row(size: { w: number, h: number })
		if size.h > 0 and math.abs(size.h - row_height:peek()) > 0.01 then
			row_height:set(size.h)
		end
	end
	local function chat_row(_r: any, _i: State<number>, r: State<any>): Node
		local hovered = ui.use_state(false)
		local function mark_of(kind: string): Node
			return PanelMarks.Mark {
				kind = kind,
				size = 22,
				state = function(): string?
					return mark_state(r:get())
				end,
				hover = function(): boolean
					return hovered:get()
				end,
			}
		end
		local mark = ui.presence(function(): string
			return r:get().kind
		end, mark_of, { shrink = 0 })
		local row: { [any]: any } = {
				class = "panel-home-chat",
				w_full = true,
				min_w = 0,
				shrink = 0,
				on_resize = measure_row,
				pt = ui.raw(5, "a chat's row over its mark, as its words' cap"),
				pb = ui.raw(8, "a chat's row under its second line"),
				pl = ui.raw(6, "the mark's canvas is its pad wider than its box"),
				pr = ui.raw(10, "a chat's corner to the row's edge"),
				gap = ui.raw(9, "a chat's mark to its words, past the canvas's pad"),
				items = "start",
				rounded = PanelHome.ROW_RADIUS,
				role = "button",
				focusable = true,
				cursor = "pointer",
				label = function(): string
					local now = r:get()
					return locale.s(if now.side then "panel.home.open_side" else "panel.home.open_subagent", { title = now.title })
				end,
				hover = { bg = "$hover" },
				focus = require("@ds/control").ring,
				on_hover = function(inside: boolean)
					hovered:set(inside)
				end,
				on_click = function()
					chat_open(r:peek())
				end,
				on_key = function(e: any): boolean?
					if (e.key == "Enter" or e.key == " ") and not (e.cmd or e.ctrl or e.alt) then
						chat_open(r:peek())
						return true
					end
					return nil
				end,
				mark,
				ui.column {
					grow = 1,
					min_w = 0,
					pt = ui.raw(2, "a chat's title on its mark's middle"),
					gap = ui.raw(2, "a chat's title to its second line"),
					ui.row {
						w_full = true,
						min_w = 0,
						gap = "$space.2",
						items = "center",
						ui.text {
							function(): string
								return r:get().title
							end,
							literal = true,
							grow = 1,
							min_w = 0,
							truncate = true,
							text_size = "$font.size.md",
							color = "$text.primary",
						},
						ui.text {
							function(): string
								local said = corner(r:get())
								return said
							end,
							literal = true,
							shrink = 0,
							tabular = true,
							text_size = "$font.size.xs",
							color = function(): string
								local _, ink = corner(r:get())
								return ink
							end,
						},
					},
					ui.row {
						w_full = true,
						min_w = 0,
						gap = ui.raw(4, "a chat's second line's lead to the rest"),
						items = "center",
						ui.show(function(): boolean
							return r:get().kind == "sub"
						end, ui.text {
							"Main chat ·",
							literal = true,
							shrink = 0,
							text_size = "$font.size.sm",
							color = "$text.secondary",
						}),
						ui.text {
							function(): string
								return about(r:get())
							end,
							literal = true,
							grow = 1,
							min_w = 0,
							truncate = true,
							text_size = "$font.size.sm",
							color = "$text.tertiary",
						},
					},
				},
		}
		local body: Node
		if colony then
			-- The chat's words beside its swimmer, its mark in the swimmer's
			-- bell (drawn over the art, out of the row).
			local lane = colony
			table.remove(row, table.find(row, mark) :: number)
			row.on_resize = nil
			row.pt, row.pb = nil, nil
			row.pl = ui.raw(8, "a member's words past its hover's lead")
			row.h_full, row.grow, row.basis, row.min_w, row.w_full = true, 1, 0, 0, nil
			row.items = "center"
			body = PanelHome.Member {
				h = PanelHome.CHAT_ROW,
				kind = function(): string
					return swimmer(r:get())
				end,
				lane = lane,
				y = SWIM_Y,
				dx = SWIM_DX,
				seed = #tostring(r:peek().id or ""),
				row = ui.row(row),
				over = ui.row {
					absolute = true,
					left = function(): number
						return lane() + SWIM_DX - 1 - 11
					end,
					top = SWIM_Y - 2 - 11,
					w = 22,
					h = 22,
					aria_hidden = true,
					mark,
				},
			}
		else
			body = ui.row(row)
		end
		return ContextMenu {
			label = function(): string
				return r:get().title
			end,
			ring = "$radius.lg",
			w_full = true,
			items = function(): { any }
				local now = r:peek()
				if now.side then
					return side_menu(now.lane) or {}
				end
				return M.subagent_menu(function()
					chat_open(now)
				end)
			end,
			body,
		}
	end
	local chats_part = colony_part(colony, function(): boolean
		return #chats:get() > 0
	end, ContextMenu {
		label = "Chats",
		w_full = true,
		items = lanes_options :: any,
		ui.column {
			id = "panel-home-chats",
			w_full = true,
			gap = "$zeron.list.gap",
			if colony
				then PanelHome.ColonyStem {
					lane = colony,
					first = function(): number
						return 24 + ((ui.theme.get("zeron.list.gap") :: number?) or 2) + SWIM_Y
					end,
					step = function(): number
						return PanelHome.CHAT_ROW + ((ui.theme.get("zeron.list.gap") :: number?) or 2)
					end,
					count = function(): number
						return #chats:get()
					end,
				}
				else ui.div { absolute = true, w = 0, h = 0 },
			PanelHome.Heading { label = "Chats", colony = colony ~= nil },
			ui.list {
				data = chats, key = "id", row = chat_row, w_full = true, virtualize = "ancestor",
				heights = function(): { number }
					local count = #chats:get()
					local height = if colony then PanelHome.CHAT_ROW else row_height:get()
					local gap = (ui.theme.get("zeron.list.gap") :: number?) or 2
					local rows = table.create(count, height + gap)
					if count > 0 then rows[count] = height end
					return rows
				end,
			},
		},
	})
	local ports_part = ui.column {
		id = "panel-home-lanes",
		w_full = true,
		gap = "$zeron.list.gap",
		-- (In the colony, with none, the stem straight on through.)
		if colony
			then ui.show(function(): boolean
				return #ports:get() == 0
			end, straight_stem(colony))
			else ui.div { absolute = true, w = 0, h = 0 },
		ui.show(function(): boolean
			return #ports:get() > 0
		end, PanelHome.Lanes {
			id = "panel-home-ports",
			list = "panel-home-port-list",
			ports = true,
			label = locale.t("panel.home.ports"),
			open = fold("ports"),
			on_toggle = toggle("ports"),
			expanded = shown_whole("ports"),
			on_expand = show_whole("ports"),
			flat = true,
			colony = colony,
			tooltip = port_tip,
			menu = port_menu,
			items = function(): { any }
				return ports:get()
			end,
			name = function(l: any): string
				return locale.s("panel.browser.start.open_preview", { name = l.title })
			end,
			on_open = function(l: any)
				if props.open_url and l.url then
					props.open_url(sid, l.url)
				end
			end,
		}),
		ui.show(function(): boolean
			return trouble:get() ~= nil
		end, ui.row {
			id = "panel-home-ports-trouble",
			role = "status",
			w_full = true,
			h = 24,
			pl = if colony then ui.raw(PanelHome.TEXT_X, "the members' words' column") else "$space.2",
			pr = "$space.2",
			items = "center",
			if colony then straight_stem(colony) else ui.div { absolute = true, w = 0, h = 0 },
			tooltip = Tooltip {
				function(): string
					return trouble:get() or ""
				end,
			},
			ui.text {
				locale.t("panel.home.previews_unavailable"),
				grow = 1,
				min_w = 0,
				truncate = true,
				text_size = "$font.size.sm",
				color = "$zeron.tone.warning.ink",
			},
		}),
	}
	return chats_part, ports_part
end

function M.port_menu(url: string, open: () -> ()): { any }
	return {
		{ label = locale.s("common.open"), icon = "global", on_select = open },
		{
			label = locale.s("panel.home.port_open_external"),
			icon = "arrow-up-right",
			on_select = function()
				require("@app/screens/panel/browser_api").open_externally(url)
			end,
		},
		{
			label = locale.s("panel.home.port_copy"),
			icon = "copy",
			on_select = function()
				ui.clipboard.write(url)
				ds.toast.show { title = locale.s("panel.home.port_copied"), tone = "success" }
			end,
		},
	}
end

function M.subagent_menu(open: () -> ()): { any }
	return { { label = locale.s("common.open"), icon = "side-chat", on_select = open } }
end


type Choice = { id: string, icon: Icon.Name, label: string, key: string, run: () -> () }

M.Page = ui.component(function(props: Props): Node
	local sid = props.session
	local width = ui.use_state(measured.w)
	local viewport_height = ui.use_state(measured.h)
	local choices: { Choice } = {
		{ id = "panel-open-browser", icon = "global", label = "Browser", key = "B", run = function()
			props.open_kind("browser")
		end },
		{ id = "panel-open-files", icon = "folder-with-files", label = "File", key = "F", run = function()
			props.open_kind("files")
		end },
		{ id = "panel-open-terminal", icon = "terminal", label = "Terminal", key = "T", run = function()
			props.open_kind("terminal")
		end },
	}
	if props.key == "no-project" then
		table.remove(choices, 2)
	end
	if sid and props.new_side_chat and props.fork then
		local new_side, fork = props.new_side_chat, props.fork
		table.insert(choices, { id = "panel-open-side-chat", icon = "side-chat", label = "Side chat", key = "S", run = function()
			new_side(sid)
		end })
		table.insert(choices, { id = "panel-open-fork", icon = "git-branch", label = "Fork", key = "K", run = function()
			fork(sid)
		end })
	end
	local letters: { [string]: () -> () } = {}
	for _, c in choices do letters[c.key] = c.run end
	-- Only a column-count change remounts the dock. Ordinary resizing just
	-- adjusts the cell widths, keeping focus and the plugin's keyboard subscription.
	local function grid_dock(): Node
		return ui.presence(function(): string
			return tostring(PanelHome.columns(width:get()))
		end, function(key: string): Node
			local columns = tonumber(key) :: number
			local rows: { Node } = {}
			local cells: { Node } = {}
			for _, c in choices do
				table.insert(cells, PanelHome.Choice { id = c.id, icon = c.icon, label = c.label, key = c.key, on_click = c.run })
				if #cells == columns then
					table.insert(rows, ui.row { w_full = true, gap = "$space.1", table.unpack(cells) })
					cells = {}
				end
			end
			table.insert(cells, ui.column {
				grow = 1, basis = 0, min_w = 0,
				ui.div { hook = "panel.empty", h = 0 },
			})
			table.insert(rows, ui.row { w_full = true, items = "start", gap = "$space.1", table.unpack(cells) })
			return ui.column {
				w_full = true, gap = "$space.1",
				provide = { breakwater_width = width, breakwater_count = #choices },
				table.unpack(rows),
			}
		end, { w_full = true })
	end
	-- The colony's openers: a bell each down the stem (PanelHome.Bell), then
	-- plugins' (`hook:panel.empty`: Git's Changes and History, each a bell's
	-- step, their column's gap taken out), then the bud where the next would
	-- grow and the stem's swing over to the members' line. The dock's art
	-- paints the stem and every bell: how many plugins added is read from
	-- their column's height.
	local plugin_bells = ui.use_state(measured.bells)
	local function colony_dock(): Node
		local function pane(): number
			return width:get()
		end
		local cells: { Node } = {}
		for i, c in choices do
			table.insert(cells, PanelHome.Bell {
				choice = { id = c.id, icon = c.icon, label = c.label, key = c.key, on_click = c.run },
				index = i - 1,
				pane = pane,
			})
		end
		return ui.column {
			id = "panel-home-open",
			w_full = true,
			provide = { breakwater_width = width, breakwater_count = #choices, colony_bells = true },
			Colony.Dock({
				absolute = true, left = 0, top = 0, w_full = true,
				bottom = ui.raw(-14, "the stem on through the gap below"),
			}, function(): any
				return { count = #choices + plugin_bells:get(), lane = PanelHome.LANE - PanelHome.inset(width:get()) }
			end),
			ui.div {
				id = "panel-home-bells",
				w_full = true,
				h = PanelHome.bell_y(#choices) - PanelHome.BELL_STEP / 2,
				table.unpack(cells),
			},
			ui.column {
				w_full = true,
				theme = { zeron = { list = { gap = 0 } } },
				on_resize = function(size: { w: number, h: number })
					local n = math.floor(size.h / PanelHome.BELL_STEP + 0.5)
					measured.bells = n
					if n ~= plugin_bells:peek() then plugin_bells:set(n) end
				end,
				ui.div { hook = "panel.empty", h = 0 },
			},
			ui.div { w_full = true, h = PanelHome.BELL_STEP / 2 + PanelHome.TURN },
		}
	end
	local mine: Live = {
		letters = letters,
		showing = props.showing,
		pass = function(letter: string)
			passed:set({ key = letter, n = passed:peek().n + 1 })
		end,
	}
	live = mine
	ui.on_cleanup(function()
		if live == mine then
			live = nil
		end
	end)

	local function pane(): number return width:get() end
	-- The page's parts: as a colony (a session's panel), or as Breakwater's
	-- grid and lists.
	local function block(colony: boolean): Node
		local parts: { Node } = {}
		local chats: Node? = nil
		local ports: Node? = nil
		local lane = if colony then function(): number
			return PanelHome.member_lane(width:get())
		end else nil
		if sid then
			table.insert(parts, if colony then colony_info(sid, width) else info(sid, width))
			chats, ports = lanes(props, sid, lane)
		end
		if colony then
			table.insert(parts, colony_dock())
		else
			table.insert(parts, ui.column {
				id = "panel-home-open", w_full = true, gap = ui.raw(3, "dock title to cells"),
				PanelHome.Heading { label = "Open here" }, grid_dock(),
			})
		end
		if sid then table.insert(parts, actions(props, sid, lane)) end
		if ports then table.insert(parts, ports) end
		if chats then table.insert(parts, chats) end
		if lane then table.insert(parts, PanelHome.ColonyTail(lane)) end
		return ui.column {
			id = "panel-home-block", w_full = true, max_w = 600, shrink = 0,
			grow = if colony then 1 else nil,
			px = function(): any return ui.raw(PanelHome.inset(pane()), "Breakwater page gutter") end,
			pt = ui.raw(22, "space below the tab strip"), pb = "$space.3", gap = ui.raw(14, "space between Breakwater sections"), table.unpack(parts),
		}
	end
	local function colony(): boolean
		return sid ~= nil
	end
	return ui.scroll {
		id = "panel-empty", role = "group", label = locale.t("panel.home.label"),
		w_full = true, grow = 1, min_h = 0, overscroll = "contain",
		provide = { session = sid, panel_key = passed },
		on_resize = function(size: { w: number, h: number })
			if size.w > 0 then measured.w = size.w end
			measured.h = size.h
			if size.w > 0 and math.abs(width:peek() - size.w) >= 0.25 then width:set(size.w) end
			if math.abs(viewport_height:peek() - size.h) >= 0.25 then viewport_height:set(size.h) end
		end,
		ui.column {
			w_full = true, min_h = function(): number return viewport_height:get() end,
			items = "center", justify = "between",
			ui.show(colony, function(): Node
				return ui.div {
					absolute = true, left = 0, right = 0, top = 0, bottom = 0,
					pointer_events = "none", aria_hidden = true,
					HarnessArt.Waterline({
						absolute = true, left = 4 - HarnessArt.WATER_W / 2,
						top = 0, bottom = 0, w = HarnessArt.WATER_W,
					}, { flip = true, capped = true }),
					HarnessArt.PanelRim({ absolute = true, left = 0, right = 0, top = 2, h = 73 }, pane),
				}
			end),
			ui.show(colony, function(): Node
				return block(true)
			end, function(): Node
				return block(false)
			end),
			MoonJelly(pane),
		},
	}
end)

return M
