local Usage = require("@self/blue_dragon/usage")
-- How full a model's context is, as the composer's air bubble shows it and
-- its card says it (Zeron's crates/ui/src/context_usage.rs): what the agent
-- reports (tokens in it, the window's size, either missing), how full that
-- is, the ink it reads in (the text's own, amber from three quarters, red
-- from nine tenths), and the card itself.
--
--   context_usage.fraction(u)  0 to 1, or nil while it can't be said
--   context_usage.lines(u)     the card's two lines, as Zeron writes them
--   context_usage.ink(f)       the figure's ink at `f`
--   Bubble { fraction, usage } the air bubble (Blue Sea Dragon), ink filling it
--   Card { usage = fn }        the card (ds/hover_card's): the bubble large,
--                              "Context window" and how full, the lines
--                              (followed as the usage changes)

local locale = require("@self/locale")
local HoverCard = require("@self/hover_card")

export type Usage = { tokens: number?, window: number? }

local M = {}

function M.grouped(n: number): string
	local digits = string.format("%d", math.max(0, math.floor(n + 0.5)))
	local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	return (string.gsub(out, "^,", ""))
end

function M.fraction(u: Usage?): number?
	if u and u.tokens and u.window and u.window > 0 then
		return math.clamp(u.tokens / u.window, 0, 1)
	end
	return nil
end

function M.lines(u: Usage?): (string, string?)
	local tokens = if u then u.tokens else nil
	local window = if u then u.window else nil
	if tokens and window and window > 0 then
		return locale.s("ds.composer.context.of", { used = M.grouped(tokens), window = M.grouped(window) }),
			locale.s("ds.composer.context.left", { n = M.grouped(math.max(window - tokens, 0)) })
	elseif tokens then
		return locale.s("ds.composer.context.used_only", { n = M.grouped(tokens) }), locale.s("ds.composer.context.no_limit")
	elseif window and window > 0 then
		return locale.s("ds.composer.context.capacity", { n = M.grouped(window) }), locale.s("ds.composer.context.waiting")
	end
	return locale.s("ds.composer.context.unreported"), nil
end

function M.ink(f: number): string
	return if f >= 0.9 then "$danger" elseif f >= 0.75 then "$warning" else "$text.secondary"
end

local function mode_of(u: Usage?): number
	if u and u.tokens and u.window and u.window > 0 then
		return 0
	elseif u and u.tokens then
		return 1
	elseif u and u.window and u.window > 0 then
		return 2
	end
	return 3
end

function M.Ring(p)
	return Usage.Ring { fraction = p.fraction, ink = p.ink or M.ink }
end
function M.Bubble(p)
	return Usage.Bubble {
		size = p.size, moving = p.moving, fraction = p.fraction,
		mode = function(): number return if p.usage then mode_of(p.usage()) else 0 end,
		hover = function(): boolean return p.hover ~= nil and p.hover() end,
	}
end

function M.usage_ink(f: number): string
	return if f >= 0.95 then "$danger" elseif f >= 0.8 then "$warning" else "$accent"
end

-- The card: a hover card (ds/hover_card: the menus' glass, framed once).
-- Blue Sea Dragon: the air bubble large at its head, its ink moving while the
-- card shows, beside "Context window" and how full (large, in the
-- bubble's warning ink from three quarters); then the lines. The figures
-- are tabular, so they don't jitter as they count.
function M.Card(props: { usage: () -> Usage? }): Node
	local usage = props.usage
	local function fraction(): number?
		return M.fraction(usage())
	end
	local function known(): boolean
		return fraction() ~= nil
	end
	return HoverCard.Card {
		id = "composer-context-card",
		w = 260,
		p = "$space.1",
		gap = 0,
		ui.row {
			pl = ui.raw(6, "the bubble's rim sits in from the card's edge as its ink does"),
			pr = "$space.2",
			pt = "$space.2",
			pb = ui.raw(6, "the head's foot, a little under its top: the bubble sits low"),
			gap = "$space.3",
			items = "center",
			M.Bubble {
				fraction = function(): number
					return fraction() or 0
				end,
				usage = usage,
				size = 68,
				moving = true,
			},
			ui.column {
				gap = ui.raw(2, "the heading close over its figure"),
				ui.text {
					locale.t("ds.composer.context.heading"),
					text_size = "$font.size.xs",
					color = "$text.tertiary",
				},
				ui.show(known, ui.text {
					function(): string
						return locale.s("ds.composer.context.percent", { n = math.floor((fraction() or 0) * 100 + 0.5) })
					end,
					tabular = true,
					text_size = ui.raw(22, "how full, the card's one large figure"),
					weight = "$font.weight.medium",
					color = function(): string
						local f = fraction() or 0
						return if f >= 0.75 then M.ink(f) else "$text.primary"
					end,
				}),
			},
		},
		ui.column {
			px = "$space.2",
			pt = ui.raw(2, "the lines close under the head"),
			pb = "$space.2",
			gap = ui.raw(2, "the two lines as one note"),
			ui.text {
				function(): string
					return (M.lines(usage()))
				end,
				id = "composer-context-used",
				tabular = true,
				text_size = "$font.size.sm",
				line_height = "$font.line.sm",
				color = "$text.secondary",
			},
			ui.show(function(): boolean
				local _, second = M.lines(usage())
				return second ~= nil
			end, ui.text {
				function(): string
					local _, second = M.lines(usage())
					return second or ""
				end,
				id = "composer-context-left",
				tabular = true,
				text_size = "$font.size.sm",
				line_height = "$font.line.sm",
				color = "$text.tertiary",
			}),
		},
	}
end

return M
