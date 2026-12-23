--!strict
export type Resolved = {
	BackgroundColor3: Color3,
	BackgroundTransparency: number,
	BorderColor3: Color3,
	Color: Color3 | ColorSequence,
	CornerRadius: UDim,
	FontFace: Font,
	ImageColor3: Color3,
	ImageTransparency: number,
	PaddingBottom: UDim,
	PaddingLeft: UDim,
	PaddingRight: UDim,
	PaddingTop: UDim,
	TextColor3: Color3,
	TextSize: number,
	TextTransparency: number,
	Thickness: number,
	Transparency: number,
	[string]: unknown,
}

return function(rule: StyleRule): Resolved
	local properties: { [string]: unknown } = rule:GetProperties()
	for property, value in properties do
		if type(value) == "string" and string.sub(value, 1, 6) == "$Facet" then
			local sheet = rule.Parent
			properties[property] = if sheet then sheet:GetAttribute(string.sub(value, 2)) else nil
		end
	end
	return (properties :: unknown) :: Resolved
end
