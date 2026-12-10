return {
  version = 5,
  dependencies = {},
  devDependencies = {
    compose = "compose@v0.3.0",
    verify = "verify@9580268aca00c4369a494846d15a91e5be97740f",
  },
  packages = {
    ["compose@v0.3.0"] = {
      installPath = "@pkg/compose--github-a04f32d297dd9cf9c6e1182bab94cee63dc6e2138951f625c4f86ec371008fee@6dca183548532e4d8cb4cd774c3dad26684a6b3dead4825f79f9ee8fc20a599b/.",
      name = "compose",
      rev = "v0.3.0",
      source = "https://github.com/voidmeld/compose",
      sourceKind = "github",
      dependencies = {},
    },
    ["verify@9580268aca00c4369a494846d15a91e5be97740f"] = {
      installPath = "@pkg/verify--github-9b95307317cbb8ffea90a54d89adef426bcfff213e68a31456b46de292b7e2b6@93b11686d7d3ad635e474ecfd40c37391b899542cd799461995cab3bd683d001/.",
      name = "verify",
      rev = "9580268aca00c4369a494846d15a91e5be97740f",
      source = "https://github.com/voidmeld/verify",
      sourceKind = "github",
      dependencies = {},
    },
  },
}
