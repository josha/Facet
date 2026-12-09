--!strict

return {
	package = {
		name = "josha/facet",
		version = "0.12.0",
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
				rev = "204fb4fe984f892d1b5d854eb20fd5f08415928c",
			},
			verify = {
				sourceKind = "github",
				source = "https://github.com/voidmeld/verify",
				rev = "f1d5f7686ba1d5fd6616d3e6338ceb0291526275",
			},
		},
	},
}
