return {
  version = 5,
  dependencies = {},
  devDependencies = {
    compose = "compose@v0.5.1",
    verify = "verify@v0.15.0",
  },
  packages = {
    ["compose@v0.5.1"] = {
      installPath = "@pkg/compose--github-a04f32d297dd9cf9c6e1182bab94cee63dc6e2138951f625c4f86ec371008fee@422b56331f7827e0f68e37702308220f3b6879a2acfff605a6e00bbdd475d271/.",
      name = "compose",
      rev = "v0.5.1",
      source = "https://github.com/voidmeld/compose",
      sourceKind = "github",
      dependencies = {},
    },
    ["verify@v0.15.0"] = {
      installPath = "@pkg/verify--github-9b95307317cbb8ffea90a54d89adef426bcfff213e68a31456b46de292b7e2b6@4ea9ba558c8e2af88efb19a9629e3ce8de3cd7ec6d49607c00ff11bd6b2a3269/.",
      name = "verify",
      rev = "v0.15.0",
      source = "https://github.com/voidmeld/verify",
      sourceKind = "github",
      dependencies = {},
    },
  },
}
