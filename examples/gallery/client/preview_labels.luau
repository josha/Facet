--!strict

local labels: { [string]: string } = {
	preview = "Preview as",
	automatic = "Automatic",
	desktop = "Desktop",
	phone = "Phone",
	tablet = "Tablet",
	tv = "TV / 10-foot",
	orientation = "Orientation",
	portrait = "Portrait",
	landscape = "Landscape",
	input = "Input",
	KeyboardAndMouse = "Mouse & keyboard",
	Touch = "Touch",
	Gamepad = "Gamepad",
	resetAll = "Reset everything to Automatic",
	previewNote = "Phone and tablet layouts fit within this window. Automatic input follows the preview device, or your current device in Automatic preview.",
	motionNote = "Limited fades instead of moving. None snaps. The device's Reduce Motion still applies on top of the game's choice. Informational motion keeps running, in 250 ms steps.",
}

return labels
