local M = {}

M.MODEL = "codex/gpt-6.2-sol"

type Options = { [string]: string }

function M.selection(fast: State<boolean>, options: State<Options>)
	return {
		get = function(): string
			local picked = options:get()
			if picked and picked.serviceTier == "ultrafast" then
				return "ultrafast"
			end
			return if fast:get() then "fast" else "standard"
		end,
		set = function(_, tier: string)
			local picked = table.clone(options:peek() or {})
			picked.serviceTier = tier
			ui.batch(function()
				options:set(picked)
				fast:set(tier == "fast")
			end)
		end,
	}
end

-- Zeron 0.3.39 merges the boolean fast flag last. Even false replaces the
-- explicit service tier. Follow-up requests can contain only changed fields.
function M.request(req: { [string]: any }, session: { [string]: any }?): { [string]: any }
	local current = if session and session.id == req.session then session else nil
	local model = req.model or (current and current.model)
	local previous = current and current.options and current.options.serviceTier
	if model == M.MODEL then
		local tier = req.options and req.options.serviceTier
		if not tier and req.fast == nil and not req.model and previous and previous ~= "default" then
			return req
		end
		local fast = if req.fast ~= nil then req.fast else current and current.fast
		-- Zeron drops "default", letting Codex inherit a profile's paid tier.
		-- Explicit "standard" clears that override in Codex 0.180.
		local out = table.clone(req)
		out.fast = nil
		out.options = table.clone(req.options or (current and not req.model and current.options) or {})
		out.options.serviceTier = if tier == "ultrafast" or tier == "standard" or tier == "fast" then tier
			elseif fast then "fast" else "standard"
		return out
	end

	-- A model-only change otherwise keeps the previous session's service tier.
	if req.model and current and current.model == M.MODEL and (previous == "ultrafast" or previous == "standard") then
		local out = table.clone(req)
		out.fast = req.fast == true
		out.options = table.clone(req.options or {})
		out.options.serviceTier = nil
		return out
	end
	return req
end

return M
