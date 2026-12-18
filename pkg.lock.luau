return {
  version = 5,
  dependencies = {
    compose = "compose@v0.8.12",
  },
  devDependencies = {
    verify = "verify@v0.18.2",
  },
  packages = {
    ["compose@v0.8.12"] = {
      installPath = "@pkg/compose--github-a04f32d297dd9cf9c6e1182bab94cee63dc6e2138951f625c4f86ec371008fee@39fd93d1d086c48d7aeac26b3f3f0e96f9861d6c7b00a7df70abf093f2a57871/.",
      name = "compose",
      rev = "v0.8.12",
      source = "https://github.com/voidmeld/compose",
      sourceKind = "github",
      dependencies = {},
    },
    ["verify@v0.18.2"] = {
      installPath = "@pkg/verify--github-9b95307317cbb8ffea90a54d89adef426bcfff213e68a31456b46de292b7e2b6@86802c634b39888e895bcb8485dc94c815cdb41e6573375af50abb8637b0ad38/.",
      name = "verify",
      rev = "v0.18.2",
      source = "https://github.com/voidmeld/verify",
      sourceKind = "github",
      dependencies = {},
    },
  },
}
