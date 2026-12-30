--!strict
local Facet = require("../src")
local sceneProperties: { [string]: { [string]: Facet.DesignLiteral } } = {
	Part = {
		Color = "#123456",
		Transparency = 0.4,
		Anchored = true,
		CanCollide = false,
		CastShadow = false,
		Reflectance = 0.2,
		MaterialVariant = "OakFloor",
		Shape = "Ball",
	},
	PointLight = { Color = "#123456", Brightness = 3, Range = 24, Shadows = true, Enabled = false },
	SurfaceLight = {
		Color = "#123456",
		Brightness = 3,
		Range = 24,
		Shadows = true,
		Enabled = false,
		Face = "Top",
		Angle = 75,
	},
	Decal = { Texture = "rbxassetid://123", Color3 = "#123456", Transparency = 0.4, Face = "Front", ZIndex = 2 },
	Texture = {
		Texture = "rbxassetid://123",
		Color3 = "#123456",
		Transparency = 0.4,
		Face = "Top",
		ZIndex = 2,
		StudsPerTileU = 3,
		StudsPerTileV = 4,
		OffsetStudsU = 1,
		OffsetStudsV = 2,
	},
}

return {
	sceneProperties = sceneProperties,
}
