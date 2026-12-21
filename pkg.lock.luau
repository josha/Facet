return {
  version = 5,
  dependencies = {
    compose = "compose@v0.9.0",
  },
  devDependencies = {
    verify = "verify@v0.20.0",
  },
  packages = {
    ["compose@v0.9.0"] = {
      installPath = "@pkg/compose--github-a04f32d297dd9cf9c6e1182bab94cee63dc6e2138951f625c4f86ec371008fee@804154a299a822408d869b0fb3ddf8f067488e71b1fc705dcf6aeb1e17959e15/.",
      name = "compose",
      rev = "v0.9.0",
      source = "https://github.com/voidmeld/compose",
      sourceKind = "github",
      dependencies = {},
    },
    ["verify@v0.20.0"] = {
      installPath = "@pkg/verify--github-9b95307317cbb8ffea90a54d89adef426bcfff213e68a31456b46de292b7e2b6@f8385526da05bdcc76869d8c973d0903aa37865660439f9dd95d9dfc95e48c96/.",
      name = "verify",
      rev = "v0.20.0",
      source = "https://github.com/voidmeld/verify",
      sourceKind = "github",
      dependencies = {},
    },
  },
}
