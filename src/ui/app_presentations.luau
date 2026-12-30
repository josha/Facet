--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local ControlTypes = require("./control_types")
local Overlay = require("./overlay_types")
local AppTypes = require("./app_types")
local freeze = require("./freeze")

type Mount = (component: AppTypes.Component, target: (Instance | AppTypes.MountOptions)?) -> (() -> (), ScreenGui)
type Build = (spec: { [unknown]: unknown }) -> Instance

local TOAST_FIELDS: { [string]: boolean } = {
	icon = true,
	action = true,
	closeButton = true,
	isPresented = true,
	onPresentedChange = true,
	key = true,
	priority = true,
	duration = true,
	readFloor = true,
	reading = true,
	position = true,
	width = true,
	fade = true,
}

local TOAST_STATUS_ICONS: { [string]: string } = freeze({
	info = "status.info",
	success = "status.success",
	warning = "status.warning",
	error = "status.error",
	danger = "status.error",
})

local function anchored(
	Compose: Types.ComposeModule,
	UI: ControlTypes.Controls,
	mount: Mount,
	popover: Build,
	component: (ControlTypes.Controls) -> Instance,
	options: AppTypes.AnchoredOptions
): (() -> (), ScreenGui)
	assert(type(component) == "function", "Facet app.presentAnchored: expected a component function")
	assert(type(options) == "table" and options.source ~= nil, "Facet app.presentAnchored: options.source is required")
	local open = Compose.cell(true)
	local release: () -> () = function() end
	local released = false
	local spec: { [unknown]: unknown } = {}
	local given: unknown = options
	assert(type(given) == "table")
	for key, value in given do
		spec[key] = value
	end
	spec.compact = "popover"
	spec.isPresented = open
	spec.onPresentedChange = function(value: boolean)
		open:set(value)
	end
	spec.onDismiss = function(reason: Overlay.PopoverDismissReason)
		if options.onDismiss then
			options.onDismiss(reason)
		end
		if not released then
			released = true
			release()
		end
	end
	spec.content = function(): Instance
		return component(UI)
	end
	spec.Name = "Anchored"
	local stop, screen = mount(function(): ComposeTypes.Child
		return popover(spec)
	end)
	release = stop
	local function close()
		if not released then
			released = true
			stop()
		end
	end
	return close, screen
end

local function toastPresenter(
	UI: ControlTypes.Controls,
	runtime: Types.Runtime,
	mount: Mount,
	folder: () -> Instance,
	toast: Build,
	settings: AppTypes.AppOptions
): (component: AppTypes.ToastInput, options: AppTypes.ToastOptions?) -> AppTypes.Toast
	local toasts = 0
	local toastLayer: ScreenGui? = nil
	return function(component: AppTypes.ToastInput, options: AppTypes.ToastOptions?): AppTypes.Toast
		assert(
			type(component) == "function" or type(component) == "string" or type(component) == "table",
			"Facet app.presentToast: expected a component function, message string, or toast options table"
		)
		local spec: { [unknown]: unknown } = {}
		local supplied: unknown = options or {}
		assert(type(supplied) == "table")
		for key, value in supplied do
			spec[key] = value
		end
		local userDismiss: ((Overlay.ToastDismissReason) -> ())? = if options then options.onDismiss else nil
		if type(component) == "string" then
			spec.message = component
		elseif type(component) == "table" then
			local message = component.message
			if message == nil then
				message = if component.text ~= nil then component.text else component.title
			end
			if message ~= nil then
				spec.message = message
			end
			local given: unknown = component
			assert(type(given) == "table")
			for key, value in given do
				if type(key) == "string" and TOAST_FIELDS[key] then
					spec[key] = value
				end
			end
			if component.position == nil and (component.edge == "top" or component.edge == "bottom") then
				spec.position = component.edge
			end
			if spec.icon == nil then
				local tone = component.status or component.severity
				if tone ~= nil and TOAST_STATUS_ICONS[tone] then
					spec.icon = TOAST_STATUS_ICONS[tone]
				end
			end
			if component.onDismiss ~= nil then
				userDismiss = component.onDismiss
			end
			assert(spec.message ~= nil, "Facet app.presentToast: toast table needs message (or text/title)")
		end
		local stop: () -> () = function() end
		local live = true
		local function finish()
			if live then
				live = false
				stop()
			end
		end
		spec.onDismiss = function(reason: Overlay.ToastDismissReason)
			if userDismiss then
				userDismiss(reason)
			end
			finish()
		end
		if type(component) == "function" then
			local build = component
			spec.content = function(): Instance
				local body = build(UI)
				assert(
					not (typeof(body) == "Instance" and body:GetAttribute("FacetOverlayPlaceholder") == true),
					"Facet app.presentToast: return toast content (such as UI.Text), not UI.Toast; app.presentToast already wraps the returned node in UI.Toast"
				)
				return body
			end
		end
		toasts += 1
		local id = toasts
		if toastLayer == nil or toastLayer.Parent == nil then
			local _, layer = mount(function(): ComposeTypes.Child
				return folder()
			end)
			layer.Name = (settings.name or "Facet") .. "Toasts"
			toastLayer = layer
		end
		stop = runtime.mountFragment(function(): { ComposeTypes.Child }
			spec.Name = `Toast{id}`
			return UI.provide(function(): { ComposeTypes.Child }
				return { toast(spec) }
			end)
		end, assert(toastLayer))
		if not live then
			stop()
		end
		return freeze({
			id = id,
			dismiss = function(): boolean
				local was = live
				finish()
				return was
			end,
		})
	end
end

return { anchored = anchored, toastPresenter = toastPresenter }
