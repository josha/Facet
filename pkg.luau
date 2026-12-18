--!strict

return {
	package = {
		name = "josha/facet",
		version = "0.22.22",
		content_root = "src",
		files = { "**" },
		metadata = {
			description = "Roblox UI controls built on Compose and native engine APIs.",
			license = "MIT",
			repository = "https://github.com/josha/Facet",
		},
		dependencies = {
			compose = {
				sourceKind = "github",
				source = "https://github.com/voidmeld/compose",
				rev = "v0.8.12",
			},
		},
		dev_dependencies = {
			verify = {
				sourceKind = "github",
				source = "https://github.com/voidmeld/verify",
				rev = "v0.18.2",
			},
		},
	},
}
