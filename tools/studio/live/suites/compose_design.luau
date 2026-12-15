--!strict
type DesignKind = typeof(require("@repo/tools/typecheck/aliases").DesignKind)
type DesignResolved = typeof(require("@repo/tools/typecheck/aliases").DesignResolved)
type Live = {
	Facet: typeof(require("@repo/src")),
	settle: (number?) -> (),
	check: (string, boolean, unknown?) -> (),
}

type EditorModule = typeof(require("@repo/tools/typecheck/aliases").DesignEditorModule)

local function supplyEditor(Facet: typeof(require("@repo/src")))
	local loadEditor: (Instance) -> EditorModule = require
	Facet.designEditor(function()
		local storage = game:GetService("ReplicatedStorage")
		return loadEditor(storage:WaitForChild("ComposeAuthoring"):WaitForChild("design-editor"))
	end)
end

return {
	{
		id = "compose-design-kit-opens-the-facet-editor",
		contracts = { "Facet.composeDesign" },
		run = function(t: Live)
			local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
			local screen = Instance.new("ScreenGui")
			screen.Name = "ComposeDesignLive"
			screen.ResetOnSpawn = false
			screen.Parent = playerGui
			supplyEditor(t.Facet)
			local opened, result = pcall(function()
				return t.Facet.composeDesign().edit(screen, "Screen")
			end)
			t.check("the Facet kit opens without an error", opened, if opened then nil else tostring(result))
			t.settle(4)
			local inspector = screen:FindFirstChild("InspectorPanel", true)
			local library = screen:FindFirstChild("LibraryPanel", true)
			t.check("the inspector and library panels mount", inspector ~= nil and library ~= nil)
			local theme = screen:FindFirstChild("FacetTheme", true)
			t.check("the staged design sits inside the Facet theme", theme ~= nil and theme:IsA("GuiObject"))
			local link = if theme then theme:FindFirstChildWhichIsA("StyleLink") else nil
			t.check("the theme StyleSheet is linked", link ~= nil and typeof(link.StyleSheet) == "Instance")
			if opened then
				result.dispose()
			end
			screen:Destroy()
		end,
	},
	{
		id = "compose-design-kit-opens-host-kinds-and-tokens",
		contracts = { "Facet.composeDesign" },
		run = function(t: Live)
			local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
			local screen = Instance.new("ScreenGui")
			screen.Name = "ComposeDesignHostLive"
			screen.ResetOnSpawn = false
			screen.Parent = playerGui
			local Facet = t.Facet
			local hostKind: DesignKind = {
				fields = { label = { type = "string" } },
				defaults = { label = "Host emblem" },
				children = "none",
				call = "Game.Emblem",
				build = function(props: { [string]: DesignResolved }, _children: { unknown }, name: string): unknown
					local label = Instance.new("TextLabel")
					label.Name = name
					label.Text = tostring(props.label.literal)
					label.Size = UDim2.fromOffset(160, 40)
					return label
				end,
			}
			supplyEditor(Facet)
			local opened, editor = pcall(function()
				return Facet.composeDesign({
					extension = {
						kinds = { Emblem = hostKind },
						prelude = { 'local Game = require "../GameComponents"' },
					},
					tokens = { path = "T.", require = 'local T = require "../DesignTokens"' },
					resolveToken = function(name: string)
						return { literal = if name == "space.md" then 17 else 0 }
					end,
					tokenPaths = { "space.md" },
				}).edit(screen, "HostPanel")
			end)
			t.check("the host kit opens without an error", opened, if opened then nil else tostring(editor))
			t.settle(4)
			local library = screen:FindFirstChild("LibraryPanel", true)
			local listed = false
			if library then
				for _, node in library:GetDescendants() do
					if node:IsA("TextLabel") or node:IsA("TextButton") then
						listed = listed or string.find(node.Text, "Emblem", 1, true) ~= nil
					end
				end
			end
			t.check("the library panel lists the host kind", listed)
			if opened then
				editor.dispose()
			end
			screen:Destroy()
		end,
	},
}
