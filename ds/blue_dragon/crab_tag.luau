--!strict
-- The crab's abalone tag on the panel home. The Git plugin draws the type
-- and owns the button above this painting.
local Art = require("./art")

return function(size: State<Size>, scale: () -> number, on_wood: () -> boolean): Node
	return ui.show(function(): boolean
		local s = size:get()
		return s.w > 0 and s.h > 0
	end, function(): Node
		return ui.div {
			id = "blue-dragon-abalone-tag",
			absolute = true, left = 0, top = 0, right = 0, bottom = 0,
			pointer_events = "none", aria_hidden = true,
			ui.canvas {
				absolute = true, left = -38, right = -38, top = -12, bottom = -13,
				pointer_events = "none",
				draw = function(c, w)
					local s = size:get()
					local paper = Art.paper()
					local wood = on_wood()
					for _, side in { -1, 1 } do
						local eye = w / 2 + side * s.w * 0.45
						local y = 12 + s.h * (if side < 0 then 0.53 else 0.44)
						local grip = if wood then eye + side * 4 else w / 2 + side * 57 * scale()
						local grip_y = if wood then 3 else 12 + s.h / 2 + 8 * scale()
						local cord = ui.path():move(eye, y):quad((eye + grip) / 2, y + (if wood then -4 else 4), grip, grip_y)
						c:stroke(cord, if paper then "#766959" else "#685e5e", 1.5)
						c:stroke(cord, if paper then "#b09c79" else "#c9b69a", 0.7)
						c:circle(grip, grip_y, 1.1, if paper then "#7a6557" else "#cdbb9f")
					end
				end,
			},
			ui.image {
				absolute = true, left = 0, top = 0,
				w = function(): number return size:get().w end,
				h = function(): number return size:get().h end,
				fit = "fill", pointer_events = "none",
				src = function(): string
					return if Art.paper() then "assets/blue-dragon/crab/abalone-paper.png" else "assets/blue-dragon/crab/abalone-ink.png"
				end,
			},
		}
	end)
end
