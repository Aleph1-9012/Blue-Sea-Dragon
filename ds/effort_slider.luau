-- A reasoning-effort slider, after Ask's (its model picker's Reasoning bar,
-- Ask.app's kit/slider.luau). Pressed, the thumb is under the pointer and
-- follows it as it drags, the level under it shown; let go, the value is
-- that level and the thumb settles on it. With focus, ←/→ (and Home/End)
-- step it.
--
-- Blue Sea Dragon: the track is the dragon's body lying along it (ds/blue_dragon/sea's
-- draw_track), its head the thumb. Each level is a station where a pair of
-- cerata grows as the head passes; the stations ahead are buds on a faint
-- wake, the one under the pointer lit. Pressed on the head, it's carried
-- from where it was taken; pressed elsewhere, the head goes to the station
-- under the pointer. Its header is one line: the title, the level's name
-- (rolling as it changes), the caller's control at its right.
--
-- `EffortSlider { value = effort, levels = { { value = "low", label = "Low" }, … },
-- title = "Reasoning" }`. `levels` may be a function (the levels of a model
-- that changes): the slider follows them in place.

local motion = require("@self/motion")
local RollText = require("@self/roll_text")
local locale = require("@self/locale")
local Sea = require("@self/blue_dragon/sea")

export type Level = { value: string, label: string }
export type Props = {
	visible: (() -> boolean)?,
	value: State<string?>,
	levels: { Level } | () -> { Level },
	on_change: ((value: string) -> ())?,
	-- A header over the track: this title, the level's name beside it
	-- (rolling as it changes), and the caller's control at its right (a
	-- toggle: Fast mode).
	title: (string | Message)?,
	accessory: Node?,
	label: Label?,
	keys: boolean?,
}

local T = Sea.TRACK
-- How near the head a press carries it rather than sending it to a station.
local GRAB = 16

return ui.component(function(props: Props): Node
	local given = props.levels
	local function levels(): { Level }
		return if type(given) == "function" then given() else given
	end
	local function count(): number
		return #levels()
	end
	local track = ui.ref()
	local hover = ui.use_state(-1)
	local pressed = ui.use_state(false)
	-- The level a drag is over, until it's let go (nil: no drag): the
	-- header and the track follow it as the head crosses the levels, and
	-- the value is set once, as it's let go (setting it is the composer's
	-- pick and the model chip's label: none of that on each step of a drag).
	local live = ui.use_state(nil :: number?)

	local function index(): number
		local dragged = live:get()
		if dragged then
			return dragged
		end
		local v = props.value:get()
		for i, l in levels() do
			if l.value == v then
				return i
			end
		end
		return 1
	end
	local function width(): number
		return track.width or 0
	end
	local function measured(): boolean
		return width() > T.inset * 2
	end
	local function frac(i: number): number
		local n = count()
		return if n > 1 then (i - 1) / (n - 1) else 0
	end
	local function nearest(f: number): number
		local n = count()
		return math.clamp(math.floor(f * (n - 1) + 0.5) + 1, 1, n)
	end
	-- The station at fraction `f` (one level alone: the middle).
	local function spot(f: number): number
		if count() <= 1 then
			return width() / 2
		end
		return T.inset + f * (width() - T.inset * 2)
	end
	local function fraction_at(x: number): number
		local span = width() - T.inset * 2
		return if span > 0 then math.clamp((x - T.inset) / span, 0, 1) else 0
	end
	local function at(e: any): number
		return frac(nearest(fraction_at(e.local_x or 0)))
	end
	local function tap()
		pcall(ui.invoke, "haptic.step")
	end
	local function set(i: number, quiet: boolean?)
		local l = levels()[i]
		if not l or l.value == props.value:peek() then
			return
		end
		if props.on_change then
			props.on_change(l.value)
		else
			props.value:set(l.value)
		end
		if not quiet then
			tap()
		end
	end

	-- Where the head's station is, as drawn: held, under the pointer (less
	-- where it was taken), set the moment the pointer moves; let go, it
	-- settles on its level, and a level changed otherwise (the keys,
	-- another model) eases it there.
	local pos = ui.use_state(0)
	local settling: any = nil
	local function put(x: number, ease: boolean)
		if settling then
			settling:cancel()
			settling = nil
		end
		if not ease or motion.reduced_now() or math.abs(pos:peek() - x) < 0.5 then
			pos:set(x)
			return
		end
		settling = anime.animate(pos, { value = x, duration = 220, ease = "out(3)" })
	end
	-- (On its level at once as the track is first measured: the slider
	-- opens with its head in place.)
	local placed = false
	ui.effect(function()
		if pressed:get() or not measured() then
			return
		end
		put(spot(frac(index())), placed)
		placed = true
	end)
	-- Where the head was taken, from its station (0: not on the head).
	local grab = 0
	local function under(e: any): number
		return math.clamp((e.local_x or 0) - grab, spot(0), spot(1))
	end
	-- Held: the head where the pointer is, the level under it live.
	local function follow(e: any)
		local x = under(e)
		put(x, false)
		local i = nearest(fraction_at(x))
		if i ~= index() then
			live:set(i)
			tap()
		end
	end
	-- Let go: the level it was over taken, as the head settles on it.
	local function let_go()
		local i = live:peek()
		ui.batch(function()
			pressed:set(false)
			live:set(nil)
			if i then
				set(i, true)
			end
		end)
	end

	-- The track's clock: its cerata sway and its body ripples while it
	-- shows (it's in an open panel), still when motion is reduced.
	local function near(): number
		local h = hover:get()
		return if h >= 0 then nearest(h) - 1 else -1
	end

	local keys = props.keys ~= false
	local groove = ui.div {
		ref = track,
		w_full = true,
		h = T.h,
		shrink = 0,
		relative = true,
		rounded = "$radius.md",
		cursor = "pointer",
		label = props.label or props.title or locale.t("ds.effort_slider.reasoning"),
		focusable = keys,
		on_hover = function(inside: boolean)
			if not inside then
				hover:set(-1)
			end
		end,
		on_press = function(e)
			local x = e.local_x or 0
			grab = if math.abs(x - (pos:peek() + T.lead)) < GRAB then x - pos:peek() else 0
			pressed:set(true)
			follow(e)
		end,
		on_pointer_move = function(e)
			hover:set(at(e))
			if pressed:peek() then
				follow(e)
			end
		end,
		on_release = let_go,
		on_key = if keys
			then function(e)
				local i = index()
				if e.key == "ArrowLeft" or e.key == "ArrowDown" then
					set(math.max(1, i - 1))
				elseif e.key == "ArrowRight" or e.key == "ArrowUp" then
					set(math.min(count(), i + 1))
				elseif e.key == "Home" then
					set(1)
				elseif e.key == "End" then
					set(count())
				else
					return false
				end
				return true
			end
			else nil,
		-- Drawn once the track has its width: built before it, the head
		-- sprang from a stand-in width to its place each time it opened.
		ui.show(
			measured,
			function()
				return Sea.EffortTrack({ w_full = true, h = T.h }, function()
					return { count = count(), position = pos:get(), near = near(), visible = props.visible == nil or props.visible() }
				end)
			end
		),
	}

	if not props.title then
		return groove
	end
	-- The header: the title, the level's name beside it (rolling as it
	-- changes), the caller's control at the right.
	return ui.column {
		w_full = true,
		gap = "$zeron.space.hair",
		ui.row {
			w_full = true,
			h = ui.raw(26, "the header's line, the Fast switch's height and a little"),
			-- Inset as a menu row's text is in its row.
			px = "$space.2",
			items = "center",
			gap = "$space.2",
			ui.text {
				props.title,
				shrink = 0,
				text_size = "$font.size.sm",
				color = "$text.tertiary",
			},
			RollText {
				function(): string
					local l = levels()[index()]
					return if l then l.label else ""
				end,
				grow = 1,
				min_w = 0,
				text_size = "$font.size.sm",
				weight = "$font.weight.medium",
				color = "$text.primary",
			},
			props.accessory,
		},
		groove,
	}
end)
