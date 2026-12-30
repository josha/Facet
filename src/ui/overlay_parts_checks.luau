--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local Overlay = require("./overlay_types")
local freeze = require("./freeze")
local InputProps = require("./input_props")

type ButtonFactory = Types.Constructor<InputProps.ButtonPropsInput, TextButton>
export type UIControls = { Button: ButtonFactory }
export type ActionGroup = { frame: Frame, stacked: ComposeTypes.ReadOnlyValue<boolean> }
export type Room = {
	frame: ScrollingFrame,
	pinned: ComposeTypes.ReadOnlyValue<number>,
	tight: ComposeTypes.ReadOnlyValue<boolean>,
	bodyHeight: ComposeTypes.ReadOnlyValue<number>,
	overflowing: ComposeTypes.ReadOnlyValue<boolean>,
}

export type TailPanel = {
	node: GuiObject,
	scale: (ComposeTypes.Use) -> number,
	corner: (ComposeTypes.Use) -> Vector2,
	size: ComposeTypes.ReadOnlyValue<Vector2>,
	radius: (ComposeTypes.Use) -> number,
	role: string,
}

local MEDIA_KEYS = table.freeze({ "aspectRatio", "background", "height", "image", "scaleMode" })
local HERO_KEYS = table.freeze({ "aspectRatio", "background", "content", "height", "image", "scaleMode", "sticky" })
local ACTION_KEYS = table.freeze({ "busy", "enabled", "id", "label", "onActivate", "role" })
local DIALOG_ACTION_KEYS = table.freeze({ "busy", "enabled", "id", "keepOpen", "label", "onActivate", "role" })
local SCALE_MODES: { [string]: boolean } = freeze({ fit = true, crop = true, stretch = true })
local ROLES: { [string]: boolean } = freeze({ default = true, cancel = true, destructive = true })

local function positive(value: unknown): boolean
	return type(value) == "number" and value == value and value > 0 and value < math.huge
end

local SCRIM_MODES: { [string]: boolean } = freeze({ dark = true, light = true, none = true })

return function(asRecord: (unknown) -> { [string]: unknown }, asList: (unknown) -> { unknown })
	local checks = {}

	function checks.instance(value: unknown): boolean
		if typeof(value) == "Instance" then
			return true
		end
		return type(value) == "table" and type(asRecord(value).IsA) == "function"
	end

	function checks.readable(ctx: Types.Context, value: unknown): boolean
		return type(value) == "function" or ctx.Compose.isValue(value)
	end

	function checks.bound(ctx: Types.Context, value: unknown, kind: string): boolean
		return type(value) == kind or checks.readable(ctx, value)
	end

	function checks.known(where: string, value: { [string]: unknown }, keys: { string }, label: string)
		for key in value do
			if type(key) ~= "string" or not table.find(keys, key) then
				error(`Facet {where}: unknown {label} option '{tostring(key)}'`, 0)
			end
		end
	end

	local function checkShape(where: string, media: { [string]: unknown }, name: string)
		local ratio, height = media.aspectRatio, media.height
		if (ratio == nil) == (height == nil) then
			error(`Facet {where}: {name} takes exactly one of aspectRatio or height`, 0)
		end
		if ratio ~= nil and not positive(ratio) then
			error(`Facet {where}: {name}.aspectRatio must be a positive finite number`, 0)
		end
		if height ~= nil and not positive(height) and not (type(height) == "string" and height ~= "") then
			error(`Facet {where}: {name}.height must be positive finite pixels or a theme metric name`, 0)
		end
		if media.scaleMode ~= nil and (type(media.scaleMode) ~= "string" or not SCALE_MODES[media.scaleMode]) then
			error(`Facet {where}: {name}.scaleMode must be fit, crop or stretch`, 0)
		end
	end

	function checks.checkMedia(where: string, media: unknown)
		if media == nil then
			return
		end
		if type(media) ~= "table" then
			error(`Facet {where}: media must be a table with image and aspectRatio or height`, 0)
		end
		local fields = asRecord(media)
		checks.known(where, fields, MEDIA_KEYS, "media")
		if type(fields.image) ~= "string" or fields.image == "" then
			error(`Facet {where}: media.image must be an image source string`, 0)
		end
		checkShape(where, fields, "media")
	end

	function checks.checkHero(where: string, hero: unknown)
		if hero == nil then
			return
		end
		if type(hero) ~= "table" then
			error(`Facet {where}: hero must be a table with image or content`, 0)
		end
		local fields = asRecord(hero)
		checks.known(where, fields, HERO_KEYS, "hero")
		if (fields.image == nil) == (fields.content == nil) then
			error(`Facet {where}: hero takes exactly one of image or content`, 0)
		end
		if fields.image ~= nil and (type(fields.image) ~= "string" or fields.image == "") then
			error(`Facet {where}: hero.image must be an image source string`, 0)
		end
		if fields.content ~= nil then
			if not checks.instance(fields.content) and type(fields.content) ~= "function" then
				error(`Facet {where}: hero.content must be an Instance or a content factory`, 0)
			end
			if fields.scaleMode ~= nil then
				error(`Facet {where}: hero.scaleMode applies to an image only`, 0)
			end
		end
		if fields.sticky ~= nil and type(fields.sticky) ~= "boolean" then
			error(`Facet {where}: hero.sticky must be a boolean`, 0)
		end
		checkShape(where, fields, "hero")
	end

	function checks.checkScrim(where: string, value: unknown)
		if value == nil or type(value) == "boolean" then
			return
		end
		if type(value) == "string" and SCRIM_MODES[value] then
			return
		end
		error(`Facet {where}: scrim must be a boolean, "dark", "light" or "none"`, 0)
	end

	local function checkActionList(
		ctx: Types.Context,
		where: string,
		actions: unknown,
		max: number,
		reserved: { string }?,
		closes: boolean?
	): number
		if actions == nil then
			return 0
		end
		local list = if type(actions) == "table" then asList(actions) else nil
		if list == nil or #list > max then
			error(`Facet {where}: actions must be a list of at most {max} actions`, 0)
		end
		local seen: { [string]: boolean } = {}
		local defaults, cancels = 0, 0
		for _, entry in list do
			if type(entry) ~= "table" then
				error(`Facet {where}: each action must be a table with id, label and onActivate`, 0)
			end
			local action = asRecord(entry)
			checks.known(where, action, if closes then DIALOG_ACTION_KEYS else ACTION_KEYS, "action")
			if action.keepOpen ~= nil and type(action.keepOpen) ~= "boolean" then
				error(`Facet {where}: action keepOpen must be a boolean`, 0)
			end
			local id = action.id
			if type(id) ~= "string" or id == "" or seen[id] or string.find(id, "/", 1, true) then
				error(`Facet {where}: every action needs a unique string id without '/'`, 0)
			end
			if reserved and table.find(reserved, id) then
				error(`Facet {where}: action id '{id}' is reserved for a built-in button`, 0)
			end
			seen[id] = true
			if not checks.bound(ctx, action.label, "string") then
				error(`Facet {where}: action '{id}' needs a string label or a bound one`, 0)
			end
			for _, key in { "enabled", "busy" } do
				if action[key] ~= nil and not checks.bound(ctx, action[key], "boolean") then
					error(`Facet {where}: action '{id}' {key} must be a boolean or a bound one`, 0)
				end
			end
			if action.role ~= nil and (type(action.role) ~= "string" or not ROLES[action.role]) then
				error(`Facet {where}: action '{id}' role must be default, cancel or destructive`, 0)
			end
			if action.role == "default" then
				defaults += 1
			elseif action.role == "cancel" then
				cancels += 1
			end
			if type(action.onActivate) ~= "function" then
				error(`Facet {where}: action '{id}' needs an onActivate function`, 0)
			end
		end
		if defaults > 1 or cancels > 1 then
			error(`Facet {where}: only one action may take each of role default and role cancel`, 0)
		end
		return #list
	end

	function checks.checkActions(
		ctx: Types.Context,
		where: string,
		actions: unknown,
		max: number,
		reserved: { string }?,
		closes: boolean?
	): number
		if actions == nil then
			return 0
		end
		local current: unknown = if checks.readable(ctx, actions) then ctx.read<<unknown>>(actions) else actions
		return checkActionList(ctx, where, current, max, reserved, closes)
	end

	function checks.readActions(
		ctx: Types.Context,
		where: string,
		actions: Types.Input<{ read [number]: Overlay.Action }?>?,
		max: number,
		use: ComposeTypes.Use?,
		reserved: { string }?,
		closes: boolean?
	): { Overlay.Action }
		if actions == nil then
			return {}
		end
		local current = ctx.read<<{ read [number]: Overlay.Action }?>>(actions, use)
		if current == nil then
			return {}
		end
		checkActionList(ctx, where, current, max, reserved, closes)
		local copy: { Overlay.Action } = {}
		for i = 1, #current do
			copy[i] = current[i]
		end
		return copy
	end

	function checks.checkPreset(ctx: Types.Context, where: string, key: string, value: unknown, names: { string })
		if
			value ~= nil
			and not checks.readable(ctx, value)
			and (type(value) ~= "string" or not table.find(names, value))
		then
			error(`Facet {where}: {key} must be {table.concat(names, ", ")} or a readable of one`, 0)
		end
	end

	return checks
end
