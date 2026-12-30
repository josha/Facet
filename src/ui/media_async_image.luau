--!strict
local Engine = require("./engine_types")
local Types = require("./types")
local Media = require("./media_types")
local ComposeTypes = require("../vendor/compose/src/core")
local ControlTypes = require("./control_types")
local MediaProps = require("./media_props")
local MediaShared = require("./media_shared")
local memo = require("./media_memo")

local ASYNC_IMAGE_KEYS = table.freeze({
	"image",
	"source",
	"resource",
	"loader",
	"onStatus",
	"failureLabel",
	"placeholder",
	"dimmed",
	"imageProperties",
})
local NO_KEYS: { string } = {}
table.freeze(NO_KEYS)

return function(ctx: Types.Context, UI: ControlTypes.Controls, shared: MediaShared.Shared)
	local Host, Compose = ctx.Host, ctx.Compose
	local types, read = ctx.types, ctx.read
	local E, D2 = types.Enum, types.UDim2
	local bind = shared.bind
	UI.AsyncImage = ctx.construct("AsyncImage", function(spec: MediaProps.AsyncImageProps): Frame
		local state = Compose.cell<<Media.ImageState>>("loading")
		local loaded = Compose.cell("")
		local failure = Compose.cell<<unknown>>(nil)
		local rootOptions =
			ctx.props(spec, ASYNC_IMAGE_KEYS, { BackgroundTransparency = 1, Size = D2.fromOffset(48, 48) })
		local imageProperties: Engine.ImageLabelProps = spec.imageProperties or {}
		local imageOptions: Engine.ImageLabelProps = ctx.props(imageProperties, NO_KEYS, {
			Name = "Image",
			Size = D2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = loaded,
			ImageTransparency = function(use: ComposeTypes.Use)
				return if read(spec.dimmed, use) then 0.35 else 0
			end,
			Visible = function(use: ComposeTypes.Use)
				return use(state) == "ready"
			end,
		})
		local image = Host.ImageLabel(imageOptions)
		local placeholder: Engine.FrameProps = {
			Name = "Placeholder",
			Size = D2.fromScale(1, 1),
			BackgroundTransparency = if spec.placeholder then 1 else 0,
			Visible = function(use: ComposeTypes.Use)
				return use(state) ~= "ready"
			end,
		}
		local custom = spec.placeholder
		if custom then
			placeholder[#placeholder + 1] = Compose.show(function(use: ComposeTypes.Use)
				return use(state) ~= "ready"
			end, function()
				return custom(state)
			end)
		end
		if spec.failureLabel ~= nil then
			placeholder[#placeholder + 1] = Compose.show(function(use: ComposeTypes.Use)
				return use(state) == "failed"
			end, function()
				return ctx.text({ Text = bind<<string>>(spec.failureLabel, ""), Size = D2.fromScale(1, 1) })
			end)
		end
		local node = Host.Frame(placeholder)
		rootOptions[#rootOptions + 1] = image
		rootOptions[#rootOptions + 1] = if spec.placeholder then node else ctx.styled(node, "skeleton")
		local root = Host.Frame(rootOptions)
		local generation, cancel: (() -> ())? = 0, nil
		Compose.cleanup(function()
			generation += 1
			if cancel then
				cancel()
			end
		end)
		if spec.resource then
			local resource = spec.resource()
			Compose.watch(function(use: ComposeTypes.Use)
				state:set(read<<Media.ImageState>>(assert(resource.state or resource.status), use))
				loaded:set(read<<string?>>(resource.value, use) or "")
			end)
		else
			Compose.watch(function(use: ComposeTypes.Use)
				local source = read<<string?>>(spec.source or spec.image, use) or ""
				generation += 1
				local ticket = generation
				if cancel then
					cancel()
					cancel = nil
				end
				state:set("loading")
				failure:set(nil)
				loaded:set(source)
				local function resolve(value: string?)
					if ticket == generation then
						loaded:set(value or source)
						state:set("ready")
					end
				end
				local function reject(reason: unknown)
					if ticket == generation then
						failure:set(reason)
						state:set("failed")
					end
				end
				if source == "" then
					reject("empty content")
				elseif spec.loader then
					local ok, teardown = pcall(spec.loader, source, resolve, reject)
					if ok then
						cancel = teardown
					elseif ticket == generation then
						reject(teardown)
					end
				elseif memo.probe(ctx, source) then
					resolve(source)
				elseif ctx.config.services and ctx.config.services.ContentProvider and task then
					local contentProvider = ctx.config.services.ContentProvider
					if memo.knows(ctx, source) then
						resolve(source)
					end
					local thread = task.defer(function()
						local succeeded, reason = pcall(function()
							contentProvider:PreloadAsync({ image }, function(_, fetchStatus)
								if ticket == generation then
									memo.settle(ctx, source, fetchStatus)
								end
								if fetchStatus == E.AssetFetchStatus.Success then
									resolve(source)
								else
									reject(tostring(fetchStatus))
								end
							end)
						end)
						if not succeeded then
							reject(reason)
						end
					end)
					cancel = function()
						if coroutine.status(thread) ~= "dead" then
							task.cancel(thread)
						end
					end
				else
					resolve(source)
				end
			end)
		end
		local onStatus = spec.onStatus
		if onStatus then
			Compose.watch(function(use: ComposeTypes.Use)
				onStatus(use(state), use(failure))
			end)
		end
		return root
	end)
end
