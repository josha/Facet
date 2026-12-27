return {
  version = 5,
  dependencies = {
    compose = "compose@v0.11.0",
  },
  devDependencies = {
    verify = "verify@v0.25.2",
  },
  packages = {
    ["compose@v0.11.0"] = {
      installPath = "@pkg/compose--github-a04f32d297dd9cf9c6e1182bab94cee63dc6e2138951f625c4f86ec371008fee@51ac5f9fbf92fc2403bc0d5676c92b5999c2920cd521c818cd5f56c3e8cfe940/.",
      name = "compose",
      rev = "v0.11.0",
      source = "https://github.com/voidmeld/compose",
      sourceKind = "github",
      dependencies = {},
    },
    ["verify@v0.25.2"] = {
      installPath = "@pkg/verify--github-9b95307317cbb8ffea90a54d89adef426bcfff213e68a31456b46de292b7e2b6@f6cdd55e1819f47cd35aaa98462897d5e17401f30a40a4315c1dec8280977aa1/.",
      name = "verify",
      rev = "v0.25.2",
      source = "https://github.com/voidmeld/verify",
      sourceKind = "github",
      dependencies = {},
    },
  },
}
