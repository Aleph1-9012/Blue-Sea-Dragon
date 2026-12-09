--!strict
-- Breakwater's seven dock marks, painted: graphite on ink, paper on paper.
local Art = require("./art")
local encoded = require("./harness_paint/breakwater_marks")
local M = {}

local marks: { [string]: number } = {
	global = 0, ["folder-with-files"] = 1, terminal = 2, ["side-chat"] = 3,
	["git-branch"] = 4, ["file-diff"] = 5, ["git-commit"] = 6,
}

-- The sheet, decoded once in each VM that draws a mark (the window's, and
-- a plugin's for the openers it adds); nothing until it's decoded.
local sheet: State<any>? = nil
local function bitmap(): any
	if sheet == nil then
		local decoded = ui.state("blue_dragon.breakwater_marks", nil :: any)
		sheet = decoded
		ui.decode_image(encoded):after(function(b: any)
			decoded:set(b)
		end, function(why: any)
			warn("Blue Sea Dragon could not decode its dock marks: " .. tostring(why))
		end)
	end
	return (sheet :: State<any>):get()
end

-- The mark for Zeron's icon `name`, or nil when it has none painted.
function M.mark(name: string, size: number): Node?
	local column = marks[name]
	if column == nil then return nil end
	return Art.paint(Art.square(size), function(): Node
		return ui.div {
			w = size, h = size, shrink = 0, overflow = "hidden",
			pointer_events = "none", aria_hidden = true,
			ui.image {
				src = bitmap, fit = "fill", absolute = true,
				w = size * 7, h = size * 2, left = -column * size,
				top = function(): number return if Art.paper() then -size else 0 end,
				pointer_events = "none", aria_hidden = true,
			},
		}
	end)
end

return M
