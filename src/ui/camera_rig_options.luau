--!strict
local Types = require("./types")
local Props = require("./camera_rig_types")

export type Options = {
	initialFocus: Vector3,
	initialOrbit: Vector3,
	presets: { [string]: Props.CameraPose },
	sensitivity: number,
	panSensitivity: number,
	orbitSpeed: number,
	zoomSpeed: number,
	clampFocus: (Vector3) -> Vector3,
	clampOrbit: (Vector3) -> Vector3,
	orbitOf: (Props.CameraPose) -> Vector3,
}

local function finite(n: number): boolean
	return n == n and math.abs(n) < math.huge
end
local function range(value: Vector2)
	assert(finite(value.X) and finite(value.Y) and value.X <= value.Y, "cameraRig requires finite ordered bounds")
end

return function(ctx: Types.Context, spec: Props.CameraRigOptions): Options
	local V2, V3 = ctx.types.Vector2, ctx.types.Vector3
	local yawBounds = spec.yawBounds or V2.new(-math.pi, math.pi)
	local pitchBounds = spec.pitchBounds or V2.new(-math.pi / 2 + 0.01, math.pi / 2 - 0.01)
	local distanceBounds, bounds = spec.distanceBounds, spec.focusBounds
	range(yawBounds)
	range(pitchBounds)
	range(distanceBounds)
	assert(distanceBounds.X > 0, "cameraRig distance must be positive")
	assert(pitchBounds.X > -math.pi / 2 and pitchBounds.Y < math.pi / 2, "cameraRig pitch must avoid the poles")
	for _, pair in
		{
			V2.new(bounds.min.X, bounds.max.X),
			V2.new(bounds.min.Y, bounds.max.Y),
			V2.new(bounds.min.Z, bounds.max.Z),
		}
	do
		range(pair)
	end
	local function clampFocus(point: Vector3): Vector3
		assert(finite(point.X) and finite(point.Y) and finite(point.Z), "cameraRig focus must be finite")
		return V3.new(
			math.clamp(point.X, bounds.min.X, bounds.max.X),
			math.clamp(point.Y, bounds.min.Y, bounds.max.Y),
			math.clamp(point.Z, bounds.min.Z, bounds.max.Z)
		)
	end
	local function clampOrbit(value: Vector3): Vector3
		assert(finite(value.X) and finite(value.Y) and finite(value.Z), "cameraRig orbit must be finite")
		return V3.new(
			math.clamp(value.X, yawBounds.X, yawBounds.Y),
			math.clamp(value.Y, pitchBounds.X, pitchBounds.Y),
			math.clamp(value.Z, distanceBounds.X, distanceBounds.Y)
		)
	end
	local function orbitOf(pose: Props.CameraPose): Vector3
		return clampOrbit(V3.new(pose.yaw, pose.pitch, pose.distance))
	end
	local initialFocus = clampFocus(spec.initial.focus)
	local initialOrbit = orbitOf(spec.initial)
	local presets: { [string]: Props.CameraPose } = {}
	local authoredPresets: { [string]: Props.CameraPose } = spec.presets or {}
	for name, pose in authoredPresets do
		local orbit = orbitOf(pose)
		presets[name] = { focus = clampFocus(pose.focus), yaw = orbit.X, pitch = orbit.Y, distance = orbit.Z }
	end
	local sensitivity, panSensitivity = spec.orbitSensitivity or 0.005, spec.panSensitivity or 0.01
	local orbitSpeed, zoomSpeed = spec.orbitSpeed or 1.5, spec.zoomSpeed or 8
	for _, value in { sensitivity, panSensitivity, orbitSpeed, zoomSpeed } do
		assert(finite(value) and value > 0, "cameraRig input speeds must be finite and positive")
	end
	return {
		initialFocus = initialFocus,
		initialOrbit = initialOrbit,
		presets = presets,
		sensitivity = sensitivity,
		panSensitivity = panSensitivity,
		orbitSpeed = orbitSpeed,
		zoomSpeed = zoomSpeed,
		clampFocus = clampFocus,
		clampOrbit = clampOrbit,
		orbitOf = orbitOf,
	}
end
