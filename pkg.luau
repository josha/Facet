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
				rev = "2a6887419ee84d786cccf977b01c1352c8bfb559",
			},
			verify = {
				sourceKind = "github",
				source = "https://github.com/voidmeld/verify",
				rev = "049ace64ba0a002f0cdabdbcf1d8cd564967aa18",
			},
		},
	},
}
