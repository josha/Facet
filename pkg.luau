--!strict

return {
	package = {
		name = "josha/facet",
		version = "0.13.2",
		content_root = "src",
		files = { "**" },
		metadata = {
			description = "Roblox UI controls built on Compose and native engine APIs.",
			license = "MIT",
			repository = "https://github.com/josha/Facet",
		},
		dependencies = {},
		dev_dependencies = {
			compose = {
				sourceKind = "github",
				source = "https://github.com/voidmeld/compose",
				rev = "v0.3.2",
			},
			verify = {
				sourceKind = "github",
				source = "https://github.com/voidmeld/verify",
				rev = "v0.11.0",
			},
		},
	},
}
