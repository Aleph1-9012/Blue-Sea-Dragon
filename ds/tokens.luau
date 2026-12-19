local M = {}

function M.setup()
	ui.theme.tokens { palette = require("@self/palette") }
	-- Native editor and plugin menus use the same solid ink as Blue Sea Dragon's menus.
	ui.theme.tokens {
		menu = { bg = "{zeron.menu.solid}", hover = "{hover}" },
		zeron = {
			space = { hair = 2, tight = 6, snug = 10 },
			-- Blue Sea Dragon. The ink (ds/blue_dragon/ink): the painting's seven blues,
			-- palest to darkest, and its peach. These are for any theme the
			-- person wears over the template; its own two (themes/*.json) give
			-- their own. Here every step from t4 on keeps 3:1 on a dark ground
			-- and a light one alike, so a fan's tips never vanish.
			ink = {
				t0 = "#e8eff9",
				t1 = "#cddef5",
				t2 = "#96bcef",
				t3 = "#6b9bef",
				t4 = "#5b8de8",
				t5 = "#4a7be0",
				t6 = "#3d6fe0",
				peach = "#f4b880",
				-- The violet snail's shell (the panel's side-chat mark) and a
				-- jelly's horseshoes, mixed into the blues.
				violet = "#8f82e8",
				-- A blue that stands out over the glass: inline code, links,
				-- and the transcript's rail (saturated, between t2 and t3).
				vivid = "#5590ee",
			},
			-- The template's controls (ds/blue_dragon/dragon) and the composer: its label
			-- strip's wash, and Send's arrow on its pale hub, lit and at rest.
			dragon = {
				strip = "alpha({text.primary}, 0.025)",
				send_ink = "#0e216c",
				send_rest = "#6f86b5",
			},
			dropdown = { chip = { ink = "{text.tertiary}", ink_hover = "{text.secondary}", detail = "{text.disabled}" } },
			inset = {
				gap = 4,
				radius = "{radius.xl}",
				bg = "{surface.raised}",
				edge = "{border.subtle}",
				edge_hover = "{border.strong}",
				dim = "alpha({background}, 0.4)",
				dim_hover = "alpha({background}, 0.2)",
				pane_dim = "alpha({background}, 0.3)",
				focus_edge = "{border.subtle}",
				drop = "alpha({accent}, 0.14)",
				drop_edge = "alpha({accent}, 0.7)",
			},
			panel = { tint = "{zeron.inset.bg}" },
			sidebar = { tint = "{zeron.inset.bg}", solid = "{zeron.inset.bg}" },
			list = { gap = 2 },
			icon_button = {
				sm = 22,
				md = 24,
				lg = 28,
				glyph = { sm = 14, md = 16, lg = 16 },
				radius = "{radius.lg}",
			},
			bar = { hover = "{hover}", pressed = "{pressed}", ink = "{text.secondary}" },
			tab = { w = 112, gap = 3, size = 11.5, selected = "{zeron.selected.flat.bg}", hover = "{hover}" },
			tree = "alpha({text.primary}, 0.12)",
			title = "alpha({text.primary}, 0.85)",
			edge = "{border.subtle}",
			highlight = "0 0 0 0 #00000000",
			lift = "{shadow.sm}",
			well = { edge = "{border.subtle}", inset = "0 0 0 0 #00000000" },
			selected = {
				bg = "{selection.item}",
				ring = "{border}",
				highlight = "0 0 0 0 #00000000",
				lift = "0 0 0 0 #00000000",
				flat = { bg = "{selection.item}" },
			},
			menu = {
				tint = "{surface.overlay}",
				solid = "{surface.overlay}",
				shadow = "{shadow.lg}",
				selected = "{zeron.selected.flat.bg}",
				danger = "alpha({danger}, 0.14)",
				row = 28,
				heading = 24,
				glyph = { box = 18, size = 16 },
				width = 232,
				launcher = { width = 440, min_width = 320, tab = 24, time = 40, key = 18 },
				blur = 16,
			},
			island = {
				radius = 12,
				inset = 6,
				pad = 4,
				control = 24,
				gap = 2,
				group = 8,
				tint = "{zeron.menu.tint}",
				blur = 20,
				shadow = "{shadow.sm}",
			},
			composer = {
				tint = "{surface.raised}",
				solid = "{surface.overlay}",
				edge = "{border}",
				shadow = "{shadow.lg}",
				-- (Blue Sea Dragon: a paper card has no glass to be its depth; it
				-- keeps its lift under either material.)
				rest = "{zeron.composer.shadow}",
				-- Blue Sea Dragon: a paper card's corner, not a pill's (its controls
				-- keep the pill's placement: ds/composer's CONTROL_CORNER).
				radius = 14,
				text = 14,
				line = 22,
				caret = "{accent}",
				caret_width = 2,
				chip = {
					h = 40,
					glyph = 18,
					hollow = 2,
					cross = "{pressed}",
					thumb = 56,
					max = 214,
					gap = "{space.2}",
					inset = 16,
					top = 16,
					below = 12,
					bg = "{zeron.secondary.bg}",
					edge = "{border}",
					scrim = "#00000073",
					scrim_ink = "#ffffff",
				},
				tray = {
					tint = "{zeron.menu.tint}",
					solid = "{zeron.menu.solid}",
					edge = "{border}",
					blur = "{zeron.menu.blur}",
					radius = 12,
					step = 16,
					tuck = 10,
					header = 32,
					row = 32,
					body = 216,
				},
				deck = {
					inset = 10,
					tab = 30,
					thumb = "{zeron.menu.selected}",
				},
				option = { h = 36, key = 20, ring = "{accent}" },
				token = { trigger = "{text.tertiary}", file = "{text.primary}", action = "{accent}", weight = 500 },
				voice = { h = 28, ink = "{accent}", bg = "{zeron.secondary.bg}" },
			},
			glyph = { stroke = 1.1667 },
			code = { wash = "{zeron.secondary.bg}" },
			editor = {
				size = 13,
				line = 20,
				current = "alpha({text.primary}, 0.03)",
				bracket = "alpha({text.primary}, 0.14)",
				match = "alpha({warning}, 0.16)",
				match_current = "alpha({warning}, 0.55)",
				reveal = "alpha({accent}, 0.22)",
				selection = "alpha({accent}, 0.28)",
				fold = "alpha({text.primary}, 0.08)",
				status = 26,
			},
			match = { ink = "{text.primary}", wash = "alpha({accent}, 0.2)" },
			palette = { tint = "{surface.overlay}", solid = "{zeron.menu.solid}" },
			visual = {
				text = {
					xs = { size = 12, line = 16 },
					sm = { size = 13, line = 20 },
					body = { size = "{zeron.prose.size}", line = "{zeron.prose.line}" },
					lg = { size = 16, line = 24 },
					xl = { size = "{zeron.prose.h2.size}", line = "{zeron.prose.h2.line}" },
					xxl = { size = "{zeron.prose.h1.size}", line = "{zeron.prose.h1.line}" },
				},
				series = {
					teal = "{palette.teal.500}",
					amber = "{palette.amber.500}",
					rose = "{palette.rose.500}",
					violet = "{palette.violet.500}",
					lime = "{palette.lime.500}",
					sky = "{palette.sky.500}",
				},
			},
			prose = {
				size = 15,
				line = 24,
				h1 = { size = 22, line = 30 },
				h2 = { size = 18, line = 26 },
				h3 = { size = 15, line = 24 },
				small = { size = 14, line = 20 },
				code = {
					size = 13,
					line = 20,
					inline = 13.5,
					bg = "alpha({text.primary}, 0.04)",
					edge = "{border.subtle}",
				},
				measure = 660,
				bubble = { bg = "{zeron.secondary.bg}", radius = 16 },
				thumb = { w = 120, h = 84, radius = 10 },
				picture = {
					w = 660,
					h = 420,
					place = 1.6,
					radius = 12,
					min = 64,
					tall = 0.5,
					wide = 5,
					tray = { inset = 4, row = 300 },
					control = { inset = 6 },
					thumb = { w = 240, h = 160 },
				},
			},
			effort = {
				none = "#8b8b93",
				minimal = "#8a9fa5",
				low = "#7d9bb8",
				medium = "#8d86d8",
				high = "#b47ec2",
				xhigh = "#cda34d",
				max = "#d9845a",
			},
			pr = { open = "{success}", merged = "{accent}", closed = "{danger}", draft = "{text.tertiary}" },
			git = {
				modified = "{warning}",
				added = "{success}",
				untracked = "{success}",
				renamed = "{accent}",
				deleted = "{danger}",
				conflict = "{danger}",
			},
			drop = { scrim = "#00000066" },
			files = {
				guide = "alpha({text.primary}, 0.24)",
				drop = "alpha({accent}, 0.14)",
				checker = "alpha({text.primary}, 0.06)",
				head = 40,
				stack = 48,
				tree = 288,
				view = 360,
				light = 1,
				dark = 0,
			},
			status = {
				working = "{info}",
				connecting = "{info}",
				waiting = "{text.tertiary}",
				input = "{accent}",
				approval = "{warning}",
				plan = "{accent}",
				done = "{success}",
				failed = "{danger}",
				limited = "{warning}",
				dot = {
					working = "{info}",
					connecting = "{info}",
					waiting = "{text.tertiary}",
					input = "{accent}",
					approval = "{warning}",
					plan = "{accent}",
					done = "{success}",
					failed = "{danger}",
					limited = "{warning}",
				},
			},
			slider = { track = "{surface.sunken}", tint = 0.14, ring = 0.3 },
			segmented = { thumb = "{zeron.selected.flat.bg}" },
			switch = {
				track = "{surface.sunken}",
				on = "{accent}",
				knob = "#ffffff",
				knob_lift = "{shadow.sm}",
			},
			primary = { bg = "{text.primary}", hover = "{text.primary}", active = "{text.primary}", text = "{background}" },
			secondary = { bg = "{hover}", hover = "{pressed}", active = "{pressed}" },
			accent = { active = "{accent.hover}" },
			destructive = { bg = "{danger}", hover = "{danger}", active = "{danger}", text = "#ffffff" },
			focus = { ring = "{focus.ring}", width = 2, offset = 1, error = "alpha({danger}, 0.5)" },
			disabled = 0.4,
			field = {
				bg = "{surface.sunken}",
				hover = "{surface.sunken}",
				edge = "{border}",
				edge_hover = "{border.strong}",
				edge_focus = "alpha({accent}, 0.7)",
				edge_error = "alpha({danger}, 0.7)",
				placeholder = "{text.tertiary}",
				glass = "{zeron.field.bg}",
				glass_hover = "{zeron.field.hover}",
				line = 20,
			},
			check = { bg = "{zeron.field.bg}", edge = "{border.strong}", on = "{accent}", mark = "{accent.text}" },
			tone = {
				neutral = { ink = "{text.secondary}", wash = "{zeron.secondary.bg}", edge = "{border}" },
				accent = { ink = "{accent}", wash = "alpha({accent}, 0.14)", edge = "alpha({accent}, 0.3)" },
				info = { ink = "{info}", wash = "alpha({info}, 0.12)", edge = "alpha({info}, 0.28)" },
				success = { ink = "{success}", wash = "alpha({success}, 0.12)", edge = "alpha({success}, 0.28)" },
				warning = { ink = "{warning}", wash = "alpha({warning}, 0.12)", edge = "alpha({warning}, 0.28)" },
				danger = { ink = "{danger}", wash = "alpha({danger}, 0.12)", edge = "alpha({danger}, 0.28)" },
			},
			badge = { wash = 0.12, ink = 0.9, lit = { wash = 0.22, ink = 1 } },
			review = { approved = "{success}", changes = "{danger}", commented = "{text.secondary}", pending = "{warning}" },
			checks = { passing = "{success}", failing = "{danger}", running = "{warning}" },
			diff = {
				added = "{success}",
				removed = "{danger}",
				comment_wash = "alpha({accent}, 0.14)",
				sticky = { tint = "alpha({background}, 0.12)", solid = "{popover.bg}", blur = 24 },
			},
			dialog = {
				tint = "{surface.overlay}",
				solid = "{zeron.menu.solid}",
				shadow = "{shadow.lg}",
				stage = "0 0 0 0 #00000000",
				radius = 16,
				scrim = "{backdrop}",
				sm = 380,
				md = 460,
				lg = 560,
				sheet = 400,
			},
			toast = { width = 340 },
			lightbox = { inset = 40, foot = 72, island_inset = 16, blur = 24, scrim = "{backdrop}", shadow = "{zeron.dialog.stage}" },
			settings = {
				measure = 640,
				row = 52,
				control = 240,
				card = "{surface.base}",
				tint = "{zeron.settings.card}",
				note = "{zeron.settings.card}",
				comment = "{zeron.settings.card}",
				edge = "{border.subtle}",
				rule = "{border.subtle}",
			},
			hero = { measure = 440 },
			form = { measure = 360, list = 480 },
			option = { bg = "{surface.base}", edge = "{border}", ring = "{accent}" },
			display = { size = 40, line = 46 },
			window = "{surface.base}",
			wall = {
				scrim = "alpha({zeron.window}, 0)",
				veil = "alpha({zeron.window}, 0.56)",
				shadow = "{zeron.card.shadow}",
			},
			card = {
				paper = "#f1efe8",
				ink = "#161616",
				muted = "#55534e",
				faint = "#9a978e",
				violet = "#5a46c8",
				rule = "#16161633",
				light = "#ffffff",
				pill = "#16161680",
				edge = "#0000001f",
				caption = "{text.tertiary}",
				mono = "{font.mono}",
				size = { name = 34, tagline = 12, number = 12, mark = 16, tag = 11, caption = 11, badge = 10 },
				shadow = "0 24 48 0 #0000004d",
				radius = 16,
				glow = 0.5,
			},
			mark = { bg = "#ffffff", border = "#ffffffcc" },
			scene = {
				words = "#ffffff",
				pill = {
					tint = "#ffffff",
					hover = "#ededed",
					active = "#e2e2e2",
					edge = "#ffffff",
					ink = "#0a0a0a",
					blur = 18,
				},
			},
			syntax = {
				text = "{text.primary}",
				keyword = "{accent}",
				string = "{success}",
				escape = "{warning}",
				regex = "{info}",
				number = "{warning}",
				constant = "{warning}",
				comment = "{text.tertiary}",
				["function"] = "{info}",
				macro = "{accent}",
				type = "{info}",
				variable = "{danger}",
				property = "{text.primary}",
				attribute = "{warning}",
				label = "{danger}",
				operator = "{text.secondary}",
				punctuation = "{text.tertiary}",
				tag = "{danger}",
				heading = "{accent}",
				link = "{info}",
				url = "{text.tertiary}",
				emphasis = "{text.primary}",
				strong = "{text.primary}",
				quote = "{text.secondary}",
				inserted = "{success}",
				deleted = "{danger}",
				hunk = "{accent}",
				meta = "{text.secondary}",
			},
		},
	}
	ui.theme.tokens {
		zeron = {
			prose = {
				marker = "{text.tertiary}",
				quote_rail = "{border.strong}",
				code_wash = "{zeron.code.wash}",
			},
			accented = {
				ink = "{accent}",
				find = "alpha({accent}, 0.18)",
				find_current = "alpha({accent}, 0.45)",
				rail = "alpha({accent}, 0.6)",
				code_wash = "alpha({accent}, 0.12)",
			},
		},
	}
	-- A chip in a message (a file, a chat, a skill or a command mentioned:
	-- ds/markdown), as Zeron's shipping app paints one (composer/chip.rs
	-- `paint_chip`): a pill of the text's ink at 9% (white on dark, black
	-- on light: theme.rs `ink(0.09)`), its icon on a well of its own, a
	-- point in from the pill's edge, white on light and black on dark, at
	-- 16% over the solid window; a glyph in the muted ink (a file's icon
	-- in its own colours).
	ui.effect(function()
		local kind = ui.theme.kind()
		local dark = not (kind == "light" or kind == "high-contrast-light")
		ui.theme.tokens {
			zeron = {
				-- Breakwater uses the inks of the graphite or paper print.
				breakwater = {
					title = if dark then "#e4eaf4" else "#23344b",
					body = if dark then "#c9d2df" else "#324a62",
					quiet = if dark then "#a0adbd" else "#52667b",
					edge = if dark then "#23303a" else "#d8ddd7",
					accent = if dark then "#90b7f6" else "#315c94",
					hover = if dark then "#305c993d" else "#6284ae23",
				},
				chip = {
					bg = if dark then "#ffffff17" else "#00000017",
					well = if dark then "#00000029" else "#ffffff29",
					glyph = "{text.secondary}",
				},
				-- Blue Sea Dragon: inline code's and links' ink (and the rest
				-- "Accent colour throughout" inks) over the glass. The
				-- accent itself is too deep a blue to read over the
				-- wallpaper there, so a dark scheme takes the template's
				-- vivid blue; a light one keeps the accent.
				accented = { ink = if dark then "{zeron.ink.vivid}" else "{accent}" },
			},
		}
	end)
	ui.theme.load("ds/themes/zeron-dark.json")
	ui.theme.load("ds/themes/zeron-light.json")
	local palettes = require("@self/palettes")
	local ok, own = pcall(require, "@app/theme")
	if ok then
		ui.effect(function()
			palettes.wear(palettes.slots(own), palettes.template_tokens(own))
		end)
	else
		palettes.wear(nil)
	end
	ui.theme.follow_system(palettes.scheme)
	ui.effect(function()
		local kind = ui.theme.kind()
		local dark = not (kind == "light" or kind == "high-contrast-light")
		ui.theme.tokens {
			zeron = {
				inset = {
					bg = if dark then "alpha({text.primary}, 0.035)" else "alpha({background}, 0.55)",
					active = if dark then "alpha({text.primary}, 0.06)" else "alpha({background}, 0.85)",
					inactive = if dark then "alpha({text.primary}, 0.035)" else "alpha({background}, 0.55)",
					dim = "#00000000",
					dim_hover = "#00000000",
					pane_dim = "#00000000",
				},
			},
		}
	end)
	local control = require("@self/control")
	local ok, corner = pcall(ui.shared, "window.corner_radius", nil :: number?)
	if ok then
		ui.effect(function()
			local radius = (corner :: any):get()
			if type(radius) ~= "number" then
				return
			end
			local gap = (ui.theme.get("zeron.inset.gap") :: number?) or 4
			local card = math.max(0, radius - gap)
			ui.theme.tokens {
				zeron = {
					inset = { radius = card, inner_radius = math.max(0, card - 1) },
				},
			}
		end)
	end
	ui.effect(function()
		-- (Blue Sea Dragon: the card's corner is small enough that nesting
		-- leaves a chip none; it keeps the small radius.)
		local chip = math.max(control.nest("$zeron.composer.radius", 1, "$zeron.composer.chip.inset"), 6)
		local option = control.nest("$zeron.composer.radius", 1, control.nest("$zeron.composer.chip.inset", 8))
		local tray_row = control.nest("$zeron.composer.tray.radius", 1, "$space.1")
		ui.theme.tokens {
			zeron = {
				menu = { row_radius = control.nest("$radius.lg", 1, "$space.1") },
				inset = { inner_radius = control.nest("$zeron.inset.radius", 1) },
				tag = { remove_radius = control.nest("$radius.md", 3) },
				composer = {
					chip = { radius = chip },
					option = { radius = option, key_radius = control.nest(option, "$space.2") },
					tray = { row_radius = tray_row, thumb_radius = control.nest(tray_row, "$space.1") },
				},
			},
		}
	end)
end

return M
