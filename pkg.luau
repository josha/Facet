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
				rev = "07d63b3705eb82cbed810c2cd6077029d86cc565",
			},
			verify = {
				sourceKind = "github",
				source = "https://github.com/voidmeld/verify",
				rev = "07e48d9cdf46ec4d19eb34d5078dd63dba6c2031",
			},
		},
	},
}
