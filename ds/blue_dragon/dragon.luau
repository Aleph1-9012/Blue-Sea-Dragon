-- The composer's own controls. Their marks are the ink's (./ink: blots
-- made the way the painting is made, drawn live), never the painting itself.
--
--   quiet(props)        A control as the painting's page has them: a bare
--                       glyph in the ink's secondary, small corners; under
--                       the pointer a wash. (+, the microphone, dictation's
--                       way out.)
--   send(props, lit)    Send, one button whatever its state, so a press held
--                       on it (dictation's) isn't lost as it lights. As the
--                       painting's cerata: a pale hub flecked dark. At rest
--                       (nothing to send) the hub alone, its arrow dim.
--                       Lit: fingers grow out of the hub root to tip, dark
--                       at their tips, swaying out of phase as in water,
--                       the arrow navy; under the pointer the hub spreads.
--   stop(props)         Stop, while an agent works: hub and fingers, always
--                       out, a navy square on it.
--
-- Each control takes Button's props as they are (label, on_click,
-- disabled, on_press, its glyph as a child), so what it does is unchanged.

local Art = require("./art")
local Ink = require("./ink")
local motion = require("@ds/motion")
-- The composer's control: what its layout places.
local CONTROL = require("./sea").CONTROL

local M = {}
-- Water moving a node while it can be seen.
local function sway(props: { [any]: any }, params: { [string]: any }): Node
	return ui.show(motion.reduced, function(): Node
		return ui.div(props)
	end, function(): Node
		local settings = table.clone(params)
		settings.alternate, settings.loop = true, true
		settings.ease = settings.ease or "inOutSine"
		local animated = table.clone(props)
		animated.on_visible = function(visible: boolean, el: Element)
			if visible then
				anime.animate(el, table.clone(settings))
			else
				anime.utils.remove(el)
			end
		end
		return ui.div(animated)
	end)
end

-- A mark's box, centred on the button, `size` points.
local function centred(size: number, child: Node): { [any]: any }
	local off = (CONTROL - size) / 2
	return {
		absolute = true,
		left = ui.raw(off, "centred on the control"),
		top = ui.raw(off, "centred on the control"),
		w = ui.raw(size, "the mark's box"),
		h = ui.raw(size, "the mark's box"),
		pointer_events = "none",
		child,
	}
end

-- The fan's box: its fingers reach 21.5 points from the middle, inside the
-- 8 between the control and the card's edge or the next control.
local FAN = 44
-- The hub's: the pale middle the fingers grow from.
local HUB = 20

-- The fan: two canvases of alternate fingers, swaying out of phase. `land`
-- grows them from the hub, root to tip, all together.
local function Fan(id: string, land: any): { Node }
	local out = {}
	for i, blots in Ink.fan_halves(id, 13, 0.36, 0.98, 1.3) do
		out[i] = ui.show(function(): boolean
			return land:get() > 0
		end, function(): Node
			local fingers = Ink.canvas({ w_full = true, h_full = true, land = function(): number
				return land:get()
			end }, blots)
			return sway(centred(FAN, fingers), {
				rotate = if i == 1 then { -4, 4 } else { 5, -3 },
				duration = if i == 1 then 2700 else 3300,
			})
		end)
	end
	return out
end

-- Send's ink: the fan grown out by `lit()`, the hub spread under the pointer.
local function marks(id: string, lit: () -> boolean, hover: () -> boolean): Node
	local land = Ink.follow(lit, 1, 0, 380, "out(2)")
	local grow = Ink.follow(hover, 1.1, 1, 220)
	local fan = Fan(`{id}-fan`, land)
	-- Under the glyph: the fan, and over its roots the hub, there always
	-- (at rest it's the glyph that dims, not the hub), spreading under the
	-- pointer.
	local contents = { w_full = true, h_full = true, relative = true }
	contents[1] = fan[1]
	contents[2] = fan[2]
	contents[3] = ui.div(centred(HUB, Ink.canvas({
		w_full = true,
		h_full = true,
		grow = function(): number
			return grow:get()
		end,
	}, Ink.disc_blots(`{id}-hub`, 26, 2.2))))
	return ui.div(contents)
end

local recipe = ui.variants {
	base = {
		items = "center",
		justify = "center",
		cursor = "pointer",
		w = CONTROL,
		h = CONTROL,
		px = 0,
		shrink = 0,
	},
	variants = {
		tone = {
			-- (Bare: the dragon's body is the composer's ink. Its edge
			-- stays, clear, so the glyph sits where it did.)
			quiet = {
				rounded = "$radius.md",
				bg = "#00000000",
				border = 1,
				border_color = "#00000000",
				color = "$text.secondary",
				hover = { bg = "$hover", color = "$text.primary" },
				active = { bg = "$pressed", color = "$text.primary" },
				disabled = { opacity = 0.45 },
			},
			-- (Its marks are canvases in it; its ink follows `lit`.)
			ink = {
				rounded = "$radius.full",
				bg = "#00000000",
			},
		},
	},
	defaults = { tone = "quiet" },
}

-- Button's props, less what only Button reads, and its children apart.
local function split(props: { [any]: any }): ({ [any]: any }, { any })
	local p = table.clone(props)
	p.tone, p.size, p.shape, p.icon, p.busy = nil, nil, nil, nil, nil
	local children = {}
	for i, child in ipairs(props) do
		children[i] = child
		p[i] = nil
	end
	return p, children
end

function M.quiet(props: { [any]: any }): Node
	local p, children = split(props)
	p.variants = recipe { tone = "quiet" }
	for i, child in children do
		p[i] = child
	end
	return ui.button(p)
end

local function inked(props: { [any]: any }, lit: () -> boolean, id: string, glyph_lit: string, glyph_rest: string): Node
	local hovered = ui.use_state(false)
	local p, children = split(props)
	p.variants = recipe { tone = "ink" }
	p.relative = true
	p.color = function(): string
		return if lit() then glyph_lit else glyph_rest
	end
	local given = props.on_hover
	p.on_hover = function(inside: boolean)
		hovered:set(inside)
		if given then
			given(inside)
		end
	end
	p[1] = Art.paint(Art.fill(), function(): Node
		return marks(id, lit, function(): boolean return hovered:get() end)
	end)
	-- The glyph over them all: placed as they are (a node in the flow
	-- draws under its placed siblings), centred on the control.
	local glyph: { [any]: any } = {
		absolute = true,
		left = 0,
		top = 0,
		w = CONTROL,
		h = CONTROL,
		items = "center",
		justify = "center",
		pointer_events = "none",
		color = p.color,
	}
	for i, child in children do
		glyph[i] = child
	end
	p[2] = ui.div(glyph)
	return ui.button(p)
end

function M.send(props: { [any]: any }, lit: () -> boolean): Node
	return inked(props, lit, "send", "$zeron.dragon.send_ink", "$zeron.dragon.send_rest")
end

local function always(): boolean
	return true
end

function M.stop(props: { [any]: any }): Node
	local p = table.clone(props)
	p[1] = ui.div { w = 9, h = 9, rounded = ui.raw(2, "the stop glyph's corner"), bg = "$zeron.dragon.send_ink" }
	return inked(p, always, "stop", "$zeron.dragon.send_ink", "$zeron.dragon.send_ink")
end

return M
