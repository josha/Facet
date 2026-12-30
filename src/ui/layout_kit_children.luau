--!strict
--!native
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")

return function(
	ctx: Shared.Context,
	asNode: (unknown) -> Instance?,
	asSource: (unknown) -> Shared.Input<Instance?>,
	asDirective: (unknown) -> (ComposeTypes.MountPoint) -> unknown
)
	local Compose = ctx.Compose
	local SPAN = 65536
	local STEP = 64
	local readInstance = ctx.read<<Instance?>>
	local function followChild(source: Shared.Input<Instance?>, insert: (Instance) -> (), remove: (Instance) -> ()): ()
		local hostOwner = assert(Compose.currentOwner())
		local branchOwner: ComposeTypes.Owner? = nil
		local current: Instance? = nil
		local function clear()
			if current ~= nil then
				remove(current)
				current = nil
			end
			if branchOwner ~= nil then
				Compose.owner.dispose(branchOwner)
				branchOwner = nil
			end
		end
		Compose.watch(function(use: ComposeTypes.Use)
			clear()
			local nextOwner = Compose.owner.createChild(hostOwner)
			branchOwner = nextOwner
			local nextValue = Compose.withOwner(nextOwner, function()
				return readInstance(source, use)
			end)
			if nextValue ~= nil and asNode(nextValue) then
				current = nextValue
				insert(nextValue)
			end
		end)
		Compose.cleanup(clear)
	end
	local function reactiveChild(source: Shared.Input<Instance?>): ComposeTypes.Directive
		return function(mountPoint: ComposeTypes.MountPoint)
			followChild(source, function(node: Instance)
				mountPoint.insert(node)
			end, function(node: Instance)
				mountPoint.remove(node)
			end)
		end
	end
	local function entriesOf(raw: unknown): ({ unknown }, boolean)
		assert(type(raw) == "table")
		local order: { number } = {}
		local values: { [number]: unknown } = {}
		local named = false
		for key, value in raw do
			if type(key) == "number" and key >= 1 and key % 1 == 0 then
				table.insert(order, key)
				values[key] = value
			else
				named = true
			end
		end
		table.sort(order)
		local entries = table.create(#order)
		for position, key in order do
			entries[position] = values[key]
		end
		return entries, named
	end
	local function appendNormalized(list: { unknown }, raw: unknown, depth: number, seen: { [unknown]: boolean }): ()
		if raw == nil or raw == false then
			return
		end
		if type(raw) == "function" or Compose.isValue(raw) or asNode(raw) then
			table.insert(list, raw)
			return
		end
		if type(raw) == "table" then
			if depth > 16 or seen[raw] then
				warn("Facet: ignoring deeply nested or cyclic child list in layout container")
				return
			end
			local entries, named = entriesOf(raw)
			if named and #entries == 0 then
				warn("Facet: ignoring non-array table passed as a container child")
				return
			end
			seen[raw] = true
			for _, entry in entries do
				appendNormalized(list, entry, depth + 1, seen)
			end
			seen[raw] = nil
			return
		end
		warn(
			`Facet: ignoring invalid container child of type '{typeof(raw)}' (expected GuiObject, Instance, or reactive child)`
		)
	end
	local function ordered(children: Shared.ChildList, place: ((GuiObject, number) -> ())?): { ComposeTypes.Child }
		local needsNormalize = false
		local spaced = false
		for _, child in children do
			local reactive = Compose.isValue(child)
			if type(child) == "function" or reactive then
				spaced = true
			elseif asNode(child) == nil then
				needsNormalize = true
				break
			end
		end
		local items: { read [number]: unknown } = children
		if needsNormalize then
			local flat: { unknown } = {}
			local seen: { [unknown]: boolean } = {}
			for _, entry in (entriesOf(children)) do
				appendNormalized(flat, entry, 1, seen)
			end
			items = flat
			spaced = false
			for _, child in flat do
				if type(child) == "function" or Compose.isValue(child) then
					spaced = true
					break
				end
			end
		end
		local result: { ComposeTypes.Child } = {}
		for index, child in items do
			local base = if spaced then index * SPAN else index
			local reactive = Compose.isValue(child)
			if type(child) == "function" or reactive then
				local invoke = asDirective(if reactive then reactiveChild(asSource(child)) else child)
				result[#result + 1] = function(mountPoint: ComposeTypes.MountPoint)
					local slot: { Instance } = {}
					local stamped: { [Instance]: number } = {}
					local own: { [Instance]: number } = {}
					local watches: { [Instance]: RBXScriptConnection } = {}
					local valueOwners: { [unknown]: ComposeTypes.Owner } = {}
					local parentOwner = assert(Compose.currentOwner())
					local function stamp(node: GuiObject, order: number)
						stamped[node] = order
						if node.LayoutOrder ~= order then
							node.LayoutOrder = order
						end
					end
					local function restamp()
						local step = if next(own) == nil
							then math.clamp(math.floor((SPAN - 1) / (#slot + 1)), 1, STEP)
							else 1
						for at, node in slot do
							if node:IsA("GuiObject") then
								stamp(node, base + (own[node] or at * step))
							end
						end
					end
					local function settle(at: number, node: GuiObject?)
						if node == nil or next(own) ~= nil then
							restamp()
							return
						end
						local before, after = base, base + SPAN
						for index = at - 1, 1, -1 do
							local order = stamped[slot[index]]
							if order then
								before = order
								break
							end
						end
						for index = at + 1, #slot do
							local order = stamped[slot[index]]
							if order then
								after = order
								break
							end
						end
						if after - before < 2 then
							restamp()
						elseif after == base + SPAN then
							stamp(node, before + math.min(STEP, (after - before) // 2))
						else
							stamp(node, before + (after - before) // 2)
						end
					end
					local function forget(node: Instance)
						local found = table.find(slot, node)
						if found then
							table.remove(slot, found)
						end
						if watches[node] then
							watches[node]:Disconnect()
						end
						watches[node], stamped[node], own[node] = nil, nil, nil
					end
					local function insertInstance(gui: Instance, at: number?)
						local position = at or #slot + 1
						table.insert(slot, position, gui)
						local guiObject: GuiObject? = if gui:IsA("GuiObject") then gui else nil
						if guiObject ~= nil then
							local authored = guiObject.LayoutOrder
							if authored ~= 0 then
								own[guiObject] = authored
							end
							if place then
								place(guiObject, index)
							end
						end
						settle(position, guiObject)
						if guiObject ~= nil then
							watches[guiObject] = guiObject:GetPropertyChangedSignal("LayoutOrder"):Connect(function()
								local order = guiObject.LayoutOrder
								if order ~= stamped[guiObject] then
									own[guiObject] = order
									restamp()
								end
							end)
						end
						mountPoint.insert(gui, at)
					end
					Compose.cleanup(function()
						for key, subOwner in valueOwners do
							valueOwners[key] = nil
							Compose.owner.dispose(subOwner)
						end
						for _, connection in watches do
							connection:Disconnect()
						end
						table.clear(watches)
						table.clear(slot)
						table.clear(stamped)
						table.clear(own)
					end)
					local insertedViaMountPoint = false
					local returned = invoke({
						parent = mountPoint.parent,
						host = mountPoint.host,
						ordersChildren = true,
						count = mountPoint.count,
						insert = function(node: unknown, at: number?)
							insertedViaMountPoint = true
							if Compose.isValue(node) then
								local subOwner = Compose.owner.createChild(parentOwner)
								valueOwners[node] = subOwner
								local source = asSource(node)
								Compose.withOwner(subOwner, function()
									followChild(source, function(nextNode: Instance)
										insertInstance(nextNode, at)
									end, function(previous: Instance)
										forget(previous)
										mountPoint.remove(previous)
									end)
								end)
								return
							end
							local built = asNode(node)
							if built then
								insertInstance(built, at)
							end
						end,
						moveTo = function(node: unknown, at: number)
							local gui = if valueOwners[node] == nil then asNode(node) else nil
							if gui == nil then
								return
							end
							table.remove(slot, assert(table.find(slot, gui)))
							table.insert(slot, at, gui)
							stamped[gui] = nil
							settle(at, if gui:IsA("GuiObject") then gui else nil)
							if mountPoint.ordersChildren then
								mountPoint.moveTo(gui, at)
							end
						end,
						remove = function(node: unknown)
							local subOwner = valueOwners[node]
							if subOwner ~= nil then
								valueOwners[node] = nil
								Compose.owner.dispose(subOwner)
								return
							end
							local gui = asNode(node)
							if gui == nil then
								return
							end
							forget(gui)
							mountPoint.remove(gui)
						end,
					})
					if not insertedViaMountPoint and returned ~= nil then
						local normalized: { unknown } = {}
						appendNormalized(normalized, returned, 1, {})
						for _, item in normalized do
							local built = asNode(item)
							if built then
								insertInstance(built)
							end
						end
					end
				end
				continue
			end
			local inst = asNode(child)
			if inst then
				if inst:IsA("GuiObject") then
					inst.LayoutOrder = base
					if place then
						place(inst, index)
					end
				end
				result[#result + 1] = inst
			end
		end
		return result
	end
	return { reactive = reactiveChild, ordered = ordered }
end
