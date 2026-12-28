--!strict
export type Verdict = "ok" | "newer"

local warned: { [string]: true } = {}

local function parts(version: unknown): (number?, number?, number?)
	if type(version) ~= "string" then
		return nil, nil, nil
	end
	local major, minor, patch = string.match(version, "^(%d+)%.(%d+)%.(%d+)")
	return tonumber(major), tonumber(minor), tonumber(patch)
end

local function before(
	major: number,
	minor: number,
	patch: number,
	otherMajor: number,
	otherMinor: number,
	otherPatch: number
): boolean
	if major ~= otherMajor then
		return major < otherMajor
	elseif minor ~= otherMinor then
		return minor < otherMinor
	end
	return patch < otherPatch
end

return function(
	found: unknown,
	minimum: string,
	tested: string,
	facet: string,
	mounted: boolean,
	level: number
): Verdict
	local needMajor, needMinor, needPatch = parts(minimum)
	assert(needMajor and needMinor and needPatch, "the minimum Compose version must be MAJOR.MINOR.PATCH")
	local testedMajor, testedMinor = parts(tested)
	assert(testedMajor and testedMinor, "the tested Compose version must be MAJOR.MINOR.PATCH")
	local subject = if mounted
		then "Facet: the Compose mounted at vendor/compose/src"
		else "Facet.bind: the Compose given to bind"
	local name = tostring(found)
	local major, minor, patch = parts(found)
	local fault: string? = nil
	local newer = false
	if major ~= nil and minor ~= nil and patch ~= nil then
		if before(major, minor, patch, needMajor, needMinor, needPatch) then
			fault = `is version {name},`
		else
			newer = before(testedMajor, testedMinor, 0, major, minor, 0)
		end
	else
		fault = "reports no version, so it is"
	end
	if fault ~= nil then
		local remedy = (
			if mounted
				then `Mount Compose {minimum} or newer at vendor/compose/src`
				else `Give bind Compose {minimum} or newer`
		) .. ` (pin compose rev "v{tested}" in pkg.luau), or use the Facet release that runs on your Compose.`
		error(`{subject} {fault} older than Compose {minimum}, the oldest that Facet {facet} runs on. {remedy}`, level)
	end
	if not newer then
		return "ok"
	end
	if warn ~= nil and not warned[name] then
		warned[name] = true
		warn(
			`{subject} is version {name}, a newer release line than the Compose {tested} that Facet {facet} `
				.. "is tested with. Facet continues. Run your tests, and name both versions when you report a fault."
		)
	end
	return "newer"
end
