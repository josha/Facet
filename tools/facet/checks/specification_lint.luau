--!strict
local Consumer = require("@verify/src/consumer")
local create = require("@verify/src/checks/specification-lint")

local hostSpecs = table.clone(Consumer.roblox.hostVariantSuffixes)
for _, file in
	{
		"/tests/dialog_bounds.verify.luau",
		"/tests/docs_examples.verify.luau",
		"/tests/live_drivers.verify.luau",
		"/tests/lute/after_layout_dispose.verify.luau",
		"/tests/lute/ambient.verify.luau",
		"/tests/native_gallery.verify.luau",
		"/tests/native_gallery_shell.verify.luau",
		"/tests/native_perf_runner.verify.luau",
		"/tests/native_text_measure.verify.luau",
		"/tests/tools/commands.verify.luau",
		"/tests/tools/docs_nodes.verify.luau",
	}
do
	table.insert(hostSpecs, file)
	table.insert(hostSpecs, (string.gsub(file, "/", "\\")))
end
return create({
	name = "Facet",
	hostGlobals = Consumer.roblox.hostGlobals,
	externalMutationMembers = Consumer.roblox.externalMutationMembers,
	hostVariantSuffixes = hostSpecs,
}, false)
