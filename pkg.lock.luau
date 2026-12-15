return {
  version = 5,
  dependencies = {
    compose = "compose@v0.7.4",
  },
  devDependencies = {
    verify = "verify@v0.15.0",
  },
  packages = {
    ["compose@v0.7.4"] = {
      installPath = "@pkg/compose--github-a04f32d297dd9cf9c6e1182bab94cee63dc6e2138951f625c4f86ec371008fee@c9651207b7ef66c5823dbab5ce5ea7306ff9cdadb34ed4241eb263ccff1c58a4/.",
      name = "compose",
      rev = "v0.7.4",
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
