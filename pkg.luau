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
				rev = "ef68ab70769314453b163cc8f36f0140809cc784",
			},
			verify = {
				sourceKind = "github",
				source = "https://github.com/voidmeld/verify",
				rev = "9580268aca00c4369a494846d15a91e5be97740f",
			},
		},
	},
}
