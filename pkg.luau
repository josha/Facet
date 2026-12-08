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
				rev = "a45a71b7ad5e661d873b8237c52ba2781898196e",
			},
			verify = {
				sourceKind = "github",
				source = "https://github.com/voidmeld/verify",
				rev = "1685fa877bc483f8f9a4164d41cfa94682abd15f",
			},
		},
	},
}
