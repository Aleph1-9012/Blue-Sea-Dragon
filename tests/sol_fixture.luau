local ds = require("@ds")
local Picker = require("@ds/model_picker")
local Sol = require("@ds/blue_dragon/sol_speed")
ds.setup()

local model = ui.state("model", Sol.MODEL)
local fast = ui.state("fast", false)
local fold = ui.state("fold", 0)
local options = ui.state("options", { other = "keep" })
local levels = { { value = "high", label = "High" }, { value = "ultra", label = "Ultra" } }
local sent = ui.state("sent", "")
ui.command {
	id = "send",
	title = "Check request",
	run = function()
		local req = Sol.request({ model = model:peek(), fast = fast:peek(), options = options:peek() }, nil)
		sent:set(`{req.options.serviceTier or "-"}|{tostring(req.fast)}|{req.options.other}`)
	end,
}
ui.command {
	id = "follow_up",
	title = "Check follow-ups",
	run = function()
		local active = { id = "a", model = Sol.MODEL, options = { serviceTier = "ultrafast" } }
		local same = { session = "a", text = "Again" }
		assert(Sol.request(same, active) == same)
		local change = { session = "a", fast = false, options = { serviceTier = "ultrafast" } }
		local outgoing = Sol.request(change, active)
		assert(outgoing.fast == nil and outgoing.options.serviceTier == "ultrafast")
		assert(change.fast == false)
		local leave = Sol.request({ session = "a", model = "codex/gpt-6.3-astra" }, active)
		assert(leave.fast == false and leave.options.serviceTier == nil)
		local other = { session = "b", fast = true }
		assert(Sol.request(other, active) == other)
		local legacy = { id = "a", model = Sol.MODEL, options = { serviceTier = "default", other = "keep" } }
		local standard = Sol.request(same, legacy)
		assert(standard.options.serviceTier == "standard" and standard.options.other == "keep")
	end,
}
return ui.column {
	w_full = true, h_full = true, items = "center", justify = "center",
	Picker {
		sea = true,
		fold = function() return fold:get() end,
		model = model,
		effort = ui.state("effort", "high"),
		options = options,
		fast = fast,
		harnesses = { { id = "codex", label = "Codex", mark = "codex" } },
		models = {
			{ value = Sol.MODEL, label = "GPT-6.2-Sol", harness = "codex", fast = true, efforts = levels },
			{ value = "codex/gpt-6.3-astra", label = "GPT-6.3-Astra", harness = "codex", fast = true, efforts = levels },
		},
	},
}
