return {
  version = 5,
  dependencies = {
    compose = "compose@v0.15.2",
  },
  devDependencies = {
    verify = "verify@v0.35.0",
  },
  packages = {
    ["compose@v0.15.2"] = {
      installPath = "@pkg/compose--github-a04f32d297dd9cf9c6e1182bab94cee63dc6e2138951f625c4f86ec371008fee@b1ac741c8794cd8c90802a4ad47b19d6e395e31239eef46576bcd89db3d64cbc/.",
      name = "compose",
      rev = "v0.15.2",
      source = "https://github.com/voidmeld/compose",
      sourceKind = "github",
      dependencies = {},
    },
    ["verify@v0.35.0"] = {
      installPath = "@pkg/verify--github-9b95307317cbb8ffea90a54d89adef426bcfff213e68a31456b46de292b7e2b6@c657986df9186235958a15d2abb0620fba605ae7b053625cc653cb51adcd6aae/.",
      name = "verify",
      rev = "v0.35.0",
      source = "https://github.com/voidmeld/verify",
      sourceKind = "github",
      dependencies = {},
    },
  },
}
