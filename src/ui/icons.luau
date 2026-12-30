--!strict

export type IconArt = { assetName: string, contentId: string?, tintRole: string }
local standard_icons = {}

local function art(entry: { assetName: string, contentId: string? })
	return table.freeze({ assetName = entry.assetName, contentId = entry.contentId, tintRole = "content" })
end

standard_icons.ART = table.freeze({
	["view.grid"] = art({ assetName = "facet_icon_view_grid" }),
	["view.list"] = art({ assetName = "facet_icon_view_list", contentId = "rbxassetid://71986932171552" }),
	["view.table"] = art({ assetName = "facet_icon_view_table", contentId = "rbxassetid://71955029916091" }),
	["settings"] = art({ assetName = "facet_icon_settings", contentId = "rbxassetid://78513807849201" }),
	["facet:search"] = art({ assetName = "facet_icon_search" }),
	["chevron.leading"] = art({ assetName = "facet_icon_chevron_left" }),
	["chevron.trailing"] = art({ assetName = "facet_icon_chevron_right" }),
	["chevron.up"] = art({ assetName = "facet_icon_chevron_up" }),
	["chevron.down"] = art({ assetName = "facet_icon_chevron_down" }),
	["chevron.up.chevron.down"] = art({ assetName = "facet_icon_chevron_up_down" }),
	["checkmark"] = art({ assetName = "facet_icon_check" }),
	["check"] = art({ assetName = "facet_icon_check" }),
	["facet:selection.radio.off"] = art({ assetName = "facet_icon_radio_off" }),
	["facet:selection.radio.on"] = art({ assetName = "facet_icon_radio_on" }),
	["facet:selection.check.off"] = art({ assetName = "facet_icon_check_off" }),
	["close"] = art({ assetName = "facet_icon_close" }),
	["increment"] = art({ assetName = "facet_icon_plus" }),
	["decrement"] = art({ assetName = "facet_icon_minus" }),
	["menu"] = art({ assetName = "facet_icon_menu" }),
	["more"] = art({ assetName = "facet_icon_more" }),
	["edit"] = art({ assetName = "facet_icon_edit", contentId = "rbxassetid://97349995335189" }),
	["trash"] = art({ assetName = "facet_icon_trash", contentId = "rbxassetid://84398508341623" }),
	["flag"] = art({ assetName = "facet_icon_flag", contentId = "rbxassetid://109067109704366" }),
	["status.info"] = art({ assetName = "facet_icon_info" }),
	["status.success"] = art({ assetName = "facet_icon_success" }),
	["status.warning"] = art({ assetName = "facet_icon_warning" }),
	["status.error"] = art({ assetName = "facet_icon_error" }),
	["calendar"] = art({ assetName = "facet_icon_calendar" }),
	["clock"] = art({ assetName = "facet_icon_clock" }),
	["vote.up"] = art({ assetName = "facet_icon_thumb_up" }),
	["vote.down"] = art({ assetName = "facet_icon_thumb_down" }),
	["person"] = art({ assetName = "facet_icon_person", contentId = "rbxassetid://75342910516929" }),
	["chevron.first"] = art({ assetName = "facet_icon_chevron_first" }),
	["chevron.last"] = art({ assetName = "facet_icon_chevron_last" }),
	["star"] = art({ assetName = "facet_icon_star", contentId = "rbxassetid://104695763973039" }),
	["heart"] = art({ assetName = "facet_icon_heart", contentId = "rbxassetid://97016939821888" }),
	["chat"] = art({ assetName = "facet_icon_chat", contentId = "rbxassetid://101645084139822" }),
	["gift"] = art({ assetName = "facet_icon_gift", contentId = "rbxassetid://129117910575986" }),
	["coin"] = art({ assetName = "facet_icon_coin", contentId = "rbxassetid://96906906975801" }),
	["gem"] = art({ assetName = "facet_icon_gem", contentId = "rbxassetid://71560351614290" }),
	["bag"] = art({ assetName = "facet_icon_bag", contentId = "rbxassetid://103508277273326" }),
	["trophy"] = art({ assetName = "facet_icon_trophy", contentId = "rbxassetid://131393157291569" }),
	["crown"] = art({ assetName = "facet_icon_crown", contentId = "rbxassetid://102786792326123" }),
	["lock"] = art({ assetName = "facet_icon_lock", contentId = "rbxassetid://93858454796839" }),
	["bolt"] = art({ assetName = "facet_icon_bolt", contentId = "rbxassetid://97139397993413" }),
	["wrench"] = art({ assetName = "facet_icon_wrench", contentId = "rbxassetid://106572191354612" }),
	["timer"] = art({ assetName = "facet_icon_timer", contentId = "rbxassetid://113224887080370" }),
	["car"] = art({ assetName = "facet_icon_car", contentId = "rbxassetid://117662121804827" }),
}) :: { [string]: IconArt }

standard_icons.BUILTIN = table.freeze({
	speaker = table.freeze({
		assetName = "roblox_speaker",
		contentId = "rbxasset://textures/ui/VoiceChat/SpeakerLight/Unmuted0.png",
		tintRole = "content",
	}),
	volume = table.freeze({
		assetName = "roblox_speaker",
		contentId = "rbxasset://textures/ui/VoiceChat/SpeakerLight/Unmuted0.png",
		tintRole = "content",
	}),
	mute = table.freeze({
		assetName = "roblox_speaker_muted",
		contentId = "rbxasset://textures/ui/VoiceChat/SpeakerLight/Muted.png",
		tintRole = "content",
	}),
}) :: { [string]: IconArt }

function standard_icons.registered(name: string): boolean
	local regular = string.match(name, "^(.+)%.fill$") or name
	return standard_icons.ART[regular] ~= nil or standard_icons.BUILTIN[regular] ~= nil
end

function standard_icons.textGlyph(name: string): boolean
	local count = utf8.len(name)
	return count ~= nil
		and count >= 1
		and count <= 8
		and string.find(name, "[\128-\255]") ~= nil
		and string.match(name, "^rbx") == nil
end

function standard_icons.resolve(name: string): IconArt?
	local entry = standard_icons.ART[name] or standard_icons.BUILTIN[name]
	if entry == nil or type(entry.contentId) ~= "string" or entry.contentId == "" then
		return nil
	end
	return entry
end

return standard_icons
