return {
  version = 5,
  dependencies = {
    compose = "compose@v0.9.1",
  },
  devDependencies = {
    verify = "verify@v0.21.1",
  },
  packages = {
    ["compose@v0.9.1"] = {
      installPath = "@pkg/compose--github-a04f32d297dd9cf9c6e1182bab94cee63dc6e2138951f625c4f86ec371008fee@75e7e1677206ba6e5652b4b4fc450aeb9690c3034c5db9f0e9818cabc4207447/.",
      name = "compose",
      rev = "v0.9.1",
      source = "https://github.com/voidmeld/compose",
      sourceKind = "github",
      dependencies = {},
    },
    ["verify@v0.21.1"] = {
      installPath = "@pkg/verify--github-9b95307317cbb8ffea90a54d89adef426bcfff213e68a31456b46de292b7e2b6@73481d44b1ca591cbcc26dc901d53c942b4bc5abe585b736977be658396bfd60/.",
      name = "verify",
      rev = "v0.21.1",
      source = "https://github.com/voidmeld/verify",
      sourceKind = "github",
      dependencies = {},
    },
  },
}
