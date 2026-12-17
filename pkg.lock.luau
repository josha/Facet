return {
  version = 5,
  dependencies = {
    compose = "compose@v0.8.10",
  },
  devDependencies = {
    verify = "verify@v0.18.1",
  },
  packages = {
    ["compose@v0.8.10"] = {
      installPath = "@pkg/compose--github-a04f32d297dd9cf9c6e1182bab94cee63dc6e2138951f625c4f86ec371008fee@31cf14fcf5afaeb07272b9e51b1d630591620e5b193dad63c86c11ce67948742/.",
      name = "compose",
      rev = "v0.8.10",
      source = "https://github.com/voidmeld/compose",
      sourceKind = "github",
      dependencies = {},
    },
    ["verify@v0.18.1"] = {
      installPath = "@pkg/verify--github-9b95307317cbb8ffea90a54d89adef426bcfff213e68a31456b46de292b7e2b6@ee59b49a20845cc966966353074c4aa2e4d42985858e4921dd255dab13a47d05/.",
      name = "verify",
      rev = "v0.18.1",
      source = "https://github.com/voidmeld/verify",
      sourceKind = "github",
      dependencies = {},
    },
  },
}
