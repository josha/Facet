# Button.icon

Emoji and symbol icons, and full-colour pictures on a Button.

`icon` takes a theme icon name, an `rbx` asset or an emoji or short symbol,
such as `"🏁"` or `"★"`, of up to eight characters. Facet tints a named icon and an
asset with the state colors. It draws an emoji or a symbol as text in the icon
box; a color emoji keeps its own colors. Check each emoji on the device,
because the Roblox emoji font does not have every emoji.

For a full-colour picture, such as a sticker asset, return `UI.AsyncImage`
from `glyph`. Facet does not tint it. Give it a `placeholder`, such as a
`UI.Text` with an emoji, which shows while the image loads and when the load
fails:

```luau
UI.Button "Shop" {
	label = "Shop",
	glyph = function()
		return UI.AsyncImage {
			image = "rbxassetid://0",
			placeholder = function()
				return UI.Text { text = "🛒" }
			end,
		}
	end,
}
```
