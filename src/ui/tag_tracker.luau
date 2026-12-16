--!strict
export type TagTracker = {
	tags: { [string]: boolean },
	listeners: { (string) -> () },
}

local tagTrackers: { [unknown]: TagTracker } = setmetatable({}, { __mode = "k" })

local function ensureTagTracker(runtime: unknown): TagTracker
	local existing = tagTrackers[runtime]
	if existing ~= nil then
		return existing
	end
	local created: TagTracker = { tags = {}, listeners = {} }
	tagTrackers[runtime] = created
	return created
end

local function tagTrackerOf(runtime: unknown): TagTracker?
	return tagTrackers[runtime]
end

local function noteTag(runtime: unknown, tag: string)
	local tracker = tagTrackers[runtime]
	if tracker == nil or tracker.tags[tag] then
		return
	end
	tracker.tags[tag] = true
	for _, listener in tracker.listeners do
		listener(tag)
	end
end

local function noteActiveTag(tag: string)
	for _, tracker in tagTrackers do
		if not tracker.tags[tag] then
			tracker.tags[tag] = true
			for _, listener in tracker.listeners do
				listener(tag)
			end
		end
	end
end

local function noteTagsOn(runtime: unknown, node: Instance)
	local tracker = tagTrackers[runtime]
	if tracker == nil then
		return
	end
	for _, tag in node:GetTags() do
		if not tracker.tags[tag] then
			tracker.tags[tag] = true
			for _, listener in tracker.listeners do
				listener(tag)
			end
		end
	end
end

local function noteSubtreeTags(runtime: unknown, root: Instance)
	local tracker = tagTrackers[runtime]
	if tracker == nil then
		return
	end
	noteTagsOn(runtime, root)
	for _, descendant in root:GetDescendants() do
		noteTagsOn(runtime, descendant)
	end
end

return {
	ensureTagTracker = ensureTagTracker,
	tagTrackerOf = tagTrackerOf,
	noteTag = noteTag,
	noteActiveTag = noteActiveTag,
	noteTagsOn = noteTagsOn,
	noteSubtreeTags = noteSubtreeTags,
}
