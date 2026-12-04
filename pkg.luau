--!strict

return {
	package = {
		name = "josha/facet",
		version = "0.12.0",
		files = {
			"/src/**",
			"/tools/**",
			"/docs/**",
			"/skills/**",
			"/.luaurc",
			"/README.md",
			"/CHANGELOG.md",
			"/LICENSE",
			"/THIRD_PARTY_NOTICES.md",
		},
		metadata = {
			description = "Roblox UI controls built on Compose and native engine APIs.",
			license = "MIT",
			repository = "https://github.com/josha/Facet",
			exports = {
				Facet = "src",
			},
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
				rev = "df26a386e0f40501dd030821542486537af9ac94",
			},
		},
	},
}
