--!strict
-- What every Blue Sea Dragon painting shares: the box it sits in, and which
-- paint (paper or ink) the theme calls for.
local M = {}

function M.fill(): { [string]: any }
	return { absolute = true, left = 0, top = 0, right = 0, bottom = 0 }
end

function M.square(size: number): { [string]: any }
	return { w = size, h = size, shrink = 0 }
end

-- Light themes are painted on paper, dark ones in ink.
function M.paper(): boolean
	local _ = ui.theme.current:get()
	local kind = ui.theme.kind()
	return kind == "light" or kind == "high-contrast-light"
end

local Painting = ui.component(function(p): Node
	local box = table.clone(p.box)
	box.pointer_events, box.aria_hidden = "none", true
	box[1] = p.draw()
	return ui.div(box)
end)

-- `draw()` in `box`, out of the pointer's way and the screen reader's.
-- It runs in a component of its own, so the state it keeps lives as long as
-- the painting does.
function M.paint(box: { [any]: any }, draw: () -> Node?): Node
	return Painting { box = box, draw = draw }
end

return M
