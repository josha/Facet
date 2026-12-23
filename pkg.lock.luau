return {
  version = 5,
  dependencies = {
    compose = "compose@v0.10.2",
  },
  devDependencies = {
    verify = "verify@v0.22.3",
  },
  packages = {
    ["compose@v0.10.2"] = {
      installPath = "@pkg/compose--github-a04f32d297dd9cf9c6e1182bab94cee63dc6e2138951f625c4f86ec371008fee@4a89056fffea03340c0e79741e018f5c3079b86fce4dd478c37acf6166264088/.",
      name = "compose",
      rev = "v0.10.2",
      source = "https://github.com/voidmeld/compose",
      sourceKind = "github",
      dependencies = {},
    },
    ["verify@v0.22.3"] = {
      installPath = "@pkg/verify--github-9b95307317cbb8ffea90a54d89adef426bcfff213e68a31456b46de292b7e2b6@5d9c940cba10ece4892b10abba5fb3ea9791030037ba1c18c2be02e31a845414/.",
      name = "verify",
      rev = "v0.22.3",
      source = "https://github.com/voidmeld/verify",
      sourceKind = "github",
      dependencies = {},
    },
  },
}
