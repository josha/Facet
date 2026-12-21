--!strict
local FacetTypes = require("../../src")

type FacetModule = FacetTypes.Facet
type FacetControls = FacetTypes.Controls
type ReadOnlyValue<T> = FacetTypes.ReadOnlyValue<T>
type Use = <T>(ReadOnlyValue<T>) -> T
export type Subject = {
	id: string,
	adornee: BasePart | Model,
	name: string,
	health: number?,
}
export type Prompt = {
	target: BasePart | Model,
	label: string,
}
type NameplateModel = {
	runtime: FacetTypes.Runtime,
	layers: Instance,
	subjects: ReadOnlyValue<{ Subject }>,
	prompt: ReadOnlyValue<Prompt?>,
	size: UDim2,
	offset: Vector3,
	maxDistance: number?,
}

return function(Facet: FacetModule, UI: FacetControls, model: NameplateModel): Instance
	local Compose, Host = Facet.Compose, Facet.host(model.runtime)
	local binding = UI.worldAnchor({
		target = function(use: Use): (BasePart | Model | Player)?
			local prompt = use(model.prompt)
			return if prompt then prompt.target else nil
		end,
		offscreen = "retain",
	})
	return UI.ZStack "WorldLabels" {
		UI.fill(),
		Compose.keyed({
			from = model.subjects,
			key = function(subject: Subject): string
				return subject.id
			end,
			render = function(subject: ReadOnlyValue<Subject>): Instance
				local layer = Host.BillboardGui "Nameplate" {
					Adornee = function(use: Use): BasePart | Model
						return use(subject).adornee
					end,
					Size = model.size,
					StudsOffsetWorldSpace = model.offset,
					MaxDistance = model.maxDistance or 60,
					ResetOnSpawn = false,
				}
				return Host.Folder "Subject" {
					Compose.portal(model.layers, function()
						return { layer }
					end),
					UI.worldSurface(layer, function(): Instance
						return UI.VStack "Plate" {
							gap = "xs",
							align = "center",
							UI.Text "Name" {
								text = function(use: Use): string
									return use(subject).name
								end,
								textRole = "label",
							},
							Compose.show(function(use: Use): boolean
								return use(subject).health ~= nil
							end, function(): Instance
								return UI.ProgressView "Health" {
									value = function(use: Use): number
										return use(subject).health or 0
									end,
								}
							end),
						}
					end),
				}
			end,
		}),
		UI.WorldMarker "Prompt" {
			anchor = binding.anchor,
			margin = "l",
			UI.Badge "PromptLabel" {
				label = function(use: Use): string
					local prompt = use(model.prompt)
					return if prompt then prompt.label else ""
				end,
			},
		},
	}
end
