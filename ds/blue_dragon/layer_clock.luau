--!strict
-- One clock for every animated layer. A layer's own (`layer_clock`) starts
-- at 0 when its node is built and stands still while it's out of sight, so
-- each layer adds an offset param: the shared time when it was built, caught
-- up by however long it was hidden. A layer built later (a new chat's panel
-- page) then starts where the rest are, from its first frame.
--
--   local offset, seen = clocked()
--   layer_clock = true, on_visible = seen,
--   layer_params = function() return { { offset:get(), ... } } end
local EPOCH = ui.now()

return function(): (State<number>, (visible: boolean) -> ())
	local offset = ui.use_state((ui.now() - EPOCH) / 1000)
	local hidden: number? = nil
	return offset, function(visible: boolean)
		if not visible then
			hidden = ui.now()
		elseif hidden then
			offset:set(offset:peek() + (ui.now() - hidden) / 1000)
			hidden = nil
		end
	end
end
