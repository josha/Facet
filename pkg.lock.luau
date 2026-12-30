return {
  version = 5,
  dependencies = {
    compose = "compose@v0.14.1",
  },
  devDependencies = {
    verify = "verify@v0.32.1",
  },
  packages = {
    ["compose@v0.14.1"] = {
      installPath = "@pkg/compose--github-a04f32d297dd9cf9c6e1182bab94cee63dc6e2138951f625c4f86ec371008fee@984ebe4e31d95a18d72a5531f7235c48f6c17976622a980393aa2fffdcee4803/.",
      name = "compose",
      rev = "v0.14.1",
      source = "https://github.com/voidmeld/compose",
      sourceKind = "github",
      dependencies = {},
    },
    ["verify@v0.32.1"] = {
      installPath = "@pkg/verify--github-9b95307317cbb8ffea90a54d89adef426bcfff213e68a31456b46de292b7e2b6@5da0cfbca5148c4c3c755742f6258a332c80e7a4257e202b0e61526047567f85/.",
      name = "verify",
      rev = "v0.32.1",
      source = "https://github.com/voidmeld/verify",
      sourceKind = "github",
      dependencies = {},
    },
  },
}
