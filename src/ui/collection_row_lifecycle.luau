--!strict
local Types = require("./types")
local policy = require("./collection_policy")
local State = require("./collection_state")
local createHighlight = require("./collection_highlight")
local Glides = require("./collection_row_glide")
local Rows = require("./collection_row_types")

type Row<V, K> = Rows.Row<V, K>
type Mark = Rows.Mark
type Parking = Rows.Parking
type Keyed<K> = Rows.Keyed<K>
type Lifecycle<V, K> = Rows.Lifecycle<V, K>

local function bump(value: number): number
	return value + 1
end
local function lower(value: number): number
	return math.max(0, value - 1)
end

local function create<V, K>(
	ctx: Types.Context,
	view: State.View<V, K>,
	highlight: createHighlight.Highlight<K, Mark>,
	keysOf: ({ V }) -> Keyed<K>,
	rekey: (Row<V, K>, K) -> ()
): Lifecycle<V, K>
	local Compose, gui, spec = ctx.Compose, ctx.config.guiService, view.spec
	local mounted, cellEdits, placed, poolOwner = view.mounted, view.cellEdits, view.placed, view.poolOwner
	local mountedVersion, preparing, waiting = view.mountedVersion, view.preparing, view.waiting
	local restoring: Row<V, K>? = nil
	local function restoreParent(row: Row<V, K>)
		local node, parking = row.node, row.parking
		local parked = if parking then parking.parent else nil
		if node.Parent and parked == nil then
			row.previousParent = node.Parent
		end
		if
			parking
			and parked
			and restoring ~= row
			and not Compose.owner.isDisposed(poolOwner)
			and node.Parent == nil
		then
			local outer = restoring
			restoring = row
			local ok = pcall(function()
				node.Parent = parked
			end)
			restoring = outer
			if not ok then
				parking.parent = nil
			end
		end
		if not row.retired then
			mountedVersion:update(bump)
		end
	end
	local function watchParent(row: Row<V, K>)
		row.restore = row.node.AncestryChanged:Connect(function()
			restoreParent(row)
		end)
	end
	local function release(row: Row<V, K>)
		local stop = row.stop
		if stop == nil then
			return
		end
		row.stop = nil
		local restore, parking = row.restore, row.parking
		row.parking = nil
		if restore then
			restore:Disconnect()
		end
		if parking and parking.destroyed then
			parking.destroyed:Disconnect()
		end
		stop()
		row.lease.release()
	end
	local function releaseSelection(node: Frame)
		if gui and State.belongsTo(ctx.selection.get(), node) then
			view.focusOwned = true
			ctx.selection.set(nil)
		end
	end
	local function follow(row: Row<V, K>, now: K)
		local gone: K? = row.held
		if gone == now then
			return
		end
		local node = row.node
		if gone ~= nil then
			if mounted[gone] == node then
				mounted[gone], placed[gone], cellEdits[gone] = nil, nil, nil
			end
			releaseSelection(node)
			local arrive = row.arrive
			if arrive then
				arrive(now)
			end
		end
		row.held = now
		if row.glide then
			rekey(row, now)
		end
		node.Name = tostring(now)
		mounted[now], placed[now], cellEdits[now] = node, row.placement, row.edits
		if gone ~= nil then
			local marked = row.marked
			if marked then
				highlight.move(marked, now)
			end
			if view.tree == nil and spec.disabled ~= nil then
				node.Interactable = not policy.disabled(spec.disabled, row.item:peek())
			end
			mountedVersion:update(bump)
		end
	end
	local function replaced(held: K?): boolean
		local keyed = keysOf(view.source(State.peek))
		if held ~= nil and keyed.index[held] ~= nil then
			return false
		end
		local window = view.viewport:peek()
		for index, nextKey in keyed.keys do
			if mounted[nextKey] == nil then
				local locate = view.controls.placementOf
				if State.inView(spec.mode, if locate then locate(index) else nil, window) then
					return true
				end
			end
		end
		return false
	end
	local function park(row: Row<V, K>)
		local node = row.node
		local parking: Parking = { parent = node.Parent or row.previousParent or view.rowParent, destroyed = nil }
		row.parking = parking
		if row.restore == nil then
			watchParent(row)
		end
		parking.destroyed = node.Destroying:Connect(function()
			parking.parent = nil
		end)
		node.Parent = parking.parent
		assert(row.content).Interactable = false
		view.retiring[node] = function()
			release(row)
		end
	end
	local function retire(row: Row<V, K>)
		row.retired = true
		if row.glide then
			Glides.halt(row.glide)
		end
		local node, held, paint = row.node, row.held, row.paint
		releaseSelection(node)
		if held ~= nil and mounted[held] == node then
			mounted[held], placed[held], cellEdits[held] = nil, nil, nil
		end
		view.slotKeys[node] = nil
		if preparing[node] then
			preparing[node] = nil
			waiting:update(lower)
		end
		if
			replaced(held)
			and paint ~= nil
			and paint.painted
			and not Compose.owner.isDisposed(poolOwner)
			and #view.source(State.peek) > 0
		then
			park(row)
		else
			release(row)
		end
	end
	return { watchParent = watchParent, follow = follow, retire = retire }
end

return { create = create }
