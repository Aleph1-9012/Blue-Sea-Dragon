-- Blue Sea Dragon uses solid window and popup surfaces.
local M = {}

-- Zeron exposes these states to its settings and design-system callers.
M.frosted = ui.persist("frosted", true)
M.blur = ui.shared("window.blur", nil :: number?)

function M.see_through(): boolean
	return false
end

function M.menus_see_through(): boolean
	return false
end

function M.glass_theme(): { [string]: any }?
	return nil
end

function M.solid_theme(): { [string]: any }?
	local out: { [string]: any } = {
		["zeron.island.tint"] = "$zeron.menu.solid",
		["zeron.island.blur"] = 0,
	}
	if ui.theme.get("zeron.solid.secondary") ~= nil then
		out["text.secondary"] = "$zeron.solid.secondary"
		out["text.tertiary"] = "$zeron.solid.tertiary"
	end
	return out
end

function M.pick(_tint: string, solid: string): () -> string
	return function(): string
		return solid
	end
end

return M
