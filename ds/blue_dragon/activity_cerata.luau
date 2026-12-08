-- Activity's Cerata: a painted fan beside each chat, spread by its age,
-- and the timeline's tail under the list.
local Art = require("./art")
local FadeText = require("@ds/fade_text")
local layer_shader = require("./atlas_shader")("paint")
local paint_bitmap = require("./paint_bitmap")
local paint = require("./harness_paint/activity_cerata")

local bitmap = paint_bitmap(function()
	return paint
end)
local shader: any = nil
local function ready(): boolean
	return bitmap() ~= nil
end

-- Static art. Selection, theme and layout change the sampled rectangle. No frame timer.
local SOURCE = [[
fn layer(input: LayerInput) -> vec4<f32> {
	let rect = input.params[0];
	var uv = clamp(input.p / max(input.size, vec2(1.0)), vec2(0.0), vec2(1.0));
	// Keep a fan at its painted height. Only its vertical strand extends.
	let fan_height = input.params[1].x;
	if (fan_height > 0.0 && input.size.y > fan_height) {
		let inset = 0.5 * (input.size.y - fan_height);
		uv.y = clamp(input.p.y - inset, 0.5, fan_height - 0.5) / fan_height;
	}
	return zgx_paint(rect.xy + uv * rect.zw);
}
]]
local function painted(box: { [any]: any }, name: string | () -> string, themed: boolean?, fan_height: number?): Node
	return ui.show(ready, function(): Node
		if shader == nil then
			shader = layer_shader(SOURCE, { images = { paint = bitmap() } })
		end
		box.pointer_events = "none"
		box.aria_hidden = true
		box.layer_shader = shader
		box.layer_params = function(): { { number } }
			local key = if type(name) == "function" then name() else name
			if themed then
				key = (if Art.paper() then "light/" else "dark/") .. key
			end
			return { paint.rects[key], { fan_height or 0, 0, 0, 0 } }
		end
		return ui.div(box)
	end)
end

local M = {}

local function sprite(box: { [any]: any }, name: string | () -> string, themed: boolean?, fan_height: number?): Node
	return Art.paint(box, function(): Node
		return painted(Art.fill(), name, themed, fan_height)
	end)
end

-- Adjacent rows touch so the strand runs through the whole list.
local FAN_HEIGHT = 39
M.TAIL_HEIGHT = 17
function M.gutter(width: number): number
	return math.clamp(49 + (width - 280) / 4, 49, 64)
end
function M.row_height(compact: boolean): number
	return if compact then 32 else 50
end

local FANS: { [string]: { number } } = {
	today = { 1, 2 }, week = { 2, 3, 2 }, earlier = { 3, 4, 3, 4, 3, 4, 4 },
}
local DAY = 86400
local function midnight(stamp: number): number
	-- Luau's os.time(table) interprets the table as UTC. Work back from
	-- the local clock instead, including days when its UTC offset changes.
	stamp = math.floor(stamp)
	local d = os.date("*t", stamp) :: any
	local start = stamp - (d.hour * 3600 + d.min * 60 + d.sec)
	local date = os.date("%Y-%m-%d", stamp)
	if os.date("%Y-%m-%d", start) == date and os.date("%Y-%m-%d", start - 1) ~= date then return start end
	local lo, hi = stamp - 2 * DAY, stamp
	while hi - lo > 1 do
		local mid = math.floor((lo + hi) / 2)
		if os.date("%Y-%m-%d", mid) == date then hi = mid else lo = mid end
	end
	return hi
end

-- The fans taper with age. Recheck them at local midnight while Activity is visible.
function M.day_clock(enabled: () -> boolean): State<number>
	local day = ui.use_state(midnight(os.time()))
	ui.effect(function()
		if not enabled() then return end
		local previous = day:get()
		local now = os.time()
		local today = midnight(now)
		if today ~= previous then
			day:set(today)
			return
		end
		local tomorrow = midnight(today + DAY + DAY / 2)
		ui.after(math.max(1, tomorrow - now) * 1000, function()
			day:set(midnight(os.time()))
		end)
	end)
	return day
end

type DateValue = number | string
type Chat = { id: string, time: DateValue?, created: DateValue?, rank: number?, status: string? }
local UNITS: { [string]: number } = { s = 1, m = 60, h = 3600, d = DAY, w = 7 * DAY }
local function stamp(value: DateValue?, now: number): number?
	if type(value) == "number" then return if value > 0 then value else nil end
	if type(value) ~= "string" then return nil end
	local text = string.lower(value)
	if text == "now" or text == "just now" then return now end
	local n, unit = string.match(text, "^%s*(%d+)%s*([smhdw])%s*$")
	return if n and unit then now - (tonumber(n) :: number) * UNITS[unit] else nil
end

local function fan_age(s: Chat, now: number, today: number, week: number): string
	local at = stamp(s.time, now) or stamp(s.created, now) or 0
	-- The shell ranks an awakened chat by its latest move or wake.
	if s.status == "woke" and s.rank then at = math.max(at, s.rank) end
	if at >= today then return "today" end
	return if at >= week then "week" else "earlier"
end

-- Only the fan's spread follows its age. The input order is the shell's
-- single activity ranking, including chats that have just woken.
function M.frames(sessions: { Chat }, today: number): { number }
	local now = os.time()
	local week = midnight(today - 6 * DAY + DAY / 2)
	local used: { [string]: number } = { today = 0, week = 0, earlier = 0 }
	local frames = table.create(#sessions)
	for i, session in sessions do
		local age = fan_age(session, now, today, week)
		local pattern = FANS[age]
		frames[i] = pattern[used[age] % #pattern + 1]
		used[age] += 1
	end
	return frames
end

type Project = { id: string }
export type Context = { project: Project? }

-- When every chat belongs to the same project, the project tile is redundant.
function M.context(list: { Chat }, projects: { [string]: Project }): Context
	local first = list[1]
	local project = if first then projects[first.id] else nil
	if project then
		for _, chat in list do
			local other = projects[chat.id]
			if not other or other.id ~= project.id then return { project = nil } end
		end
	end
	return { project = project }
end

local function cobalt(): string
	return if Art.paper() then "#234d9c" else "#a6c7fa"
end

function M.Title(name: () -> string, selected: () -> boolean): Node
	return FadeText { name, grow = 1, text_size = "$font.size.md", weight = "$font.weight.medium",
		color = function() return if selected() then cobalt() else "$text.primary" end }
end

function M.PaintRow(props: { frame: () -> number, width: () -> number, selected: () -> boolean, hovered: State<boolean> }): Node
	local function fan(): string
		return "fan" .. tostring(props.frame()) .. (if props.selected() then "-open" else "")
	end
	return ui.div {
		class = "cerata-activity-paint", absolute = true, left = 0, right = 0, top = 0, bottom = 0,
		pointer_events = "none", aria_hidden = true,
		sprite({ absolute = true, left = 0, top = 0, bottom = 0, w = function(): number return M.gutter(props.width()) end,
			opacity = function(): number return if props.selected() or props.hovered:get() then 1 else .88 end }, fan, true, FAN_HEIGHT),
	}
end

function M.Tail(width: () -> number): Node
	return ui.div {
		class = "cerata-timeline-foot", w_full = true, h = M.TAIL_HEIGHT, relative = true, pointer_events = "none", aria_hidden = true,
		sprite({ absolute = true, left = 0, top = 0, bottom = 0, w = function(): number return M.gutter(width()) end }, "tail"),
	}
end

return M
