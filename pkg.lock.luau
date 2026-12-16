return {
  version = 5,
  dependencies = {
    compose = "compose@v0.8.6",
  },
  devDependencies = {
    verify = "verify@v0.18.0",
  },
  packages = {
    ["compose@v0.8.6"] = {
      installPath = "@pkg/compose--github-a04f32d297dd9cf9c6e1182bab94cee63dc6e2138951f625c4f86ec371008fee@b5513db40d80a4a1b02303b74ba7a61f10f16dd93cf6aef3e59593710148cfe8/.",
      name = "compose",
      rev = "v0.8.6",
      source = "https://github.com/voidmeld/compose",
      sourceKind = "github",
      dependencies = {},
    },
    ["verify@v0.18.0"] = {
      installPath = "@pkg/verify--github-9b95307317cbb8ffea90a54d89adef426bcfff213e68a31456b46de292b7e2b6@77453cb7435a1abb6a62f207b81b94f72b7890f19131f7b8778c84a61ddb9e80/.",
      name = "verify",
      rev = "v0.18.0",
      source = "https://github.com/voidmeld/verify",
      sourceKind = "github",
      dependencies = {},
    },
  },
}
