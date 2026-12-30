--!strict

type Tint = { role: string, blend: number }

local CELL_TINT: { [string]: Tint } = {

	idle = { role = "contentSecondary", blend = 0.2 },

	legal = { role = "accent", blend = 0.3 },

	centre = { role = "accent", blend = 0.3 },

	pending = { role = "accent", blend = 0.6 },

	committed = { role = "contentSecondary", blend = 0.5 },
}

local CELL_SURFACE: { [string]: string } = {
	idle = "plain",
	legal = "plain",
	centre = "plain",
	pending = "chip",
	committed = "raised",
}

local CELL_MARK: { [string]: string } = {
	idle = "",
	legal = "+",
	centre = "★",
	pending = "~",
	committed = "",
}

return { tint = CELL_TINT, surface = CELL_SURFACE, mark = CELL_MARK }
