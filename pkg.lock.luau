return {
  version = 5,
  dependencies = {
    compose = "compose@v0.15.1",
  },
  devDependencies = {
    verify = "verify@v0.34.0",
  },
  packages = {
    ["compose@v0.15.1"] = {
      installPath = "@pkg/compose--github-a04f32d297dd9cf9c6e1182bab94cee63dc6e2138951f625c4f86ec371008fee@b71337a994211e21365c0c0c555e0f09facc7c0196e71d42a8c2fc030257e7a1/.",
      name = "compose",
      rev = "v0.15.1",
      source = "https://github.com/voidmeld/compose",
      sourceKind = "github",
      dependencies = {},
    },
    ["verify@v0.34.0"] = {
      installPath = "@pkg/verify--github-9b95307317cbb8ffea90a54d89adef426bcfff213e68a31456b46de292b7e2b6@34d02fa244bccca557828a1ddacca04ca371483aa0b6ba9ff6fd0562f96df589/.",
      name = "verify",
      rev = "v0.34.0",
      source = "https://github.com/voidmeld/verify",
      sourceKind = "github",
      dependencies = {},
    },
  },
}
