return {
  version = 5,
  dependencies = {
    compose = "compose@v0.8.8",
  },
  devDependencies = {
    verify = "verify@v0.18.0",
  },
  packages = {
    ["compose@v0.8.8"] = {
      installPath = "@pkg/compose--github-a04f32d297dd9cf9c6e1182bab94cee63dc6e2138951f625c4f86ec371008fee@af71af9ffc03b20fd8adbb5a4c1e68d1d9f0bce0306b1b750ba0771e523975d7/.",
      name = "compose",
      rev = "v0.8.8",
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
