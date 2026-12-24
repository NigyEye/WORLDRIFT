-- The same liquid surface and wave glyphs as the lobby, with drifting ash under the type.
local D=require(script.Parent:WaitForChild("FoundrySceneData")).Ash
local Kit=require(script.Parent:WaitForChild("UiKit"))
local lettering=require(script.Parent:WaitForChild("MenuLettering"))
local module={}
function module.water(parent,text,size,position,fn,style,small)
	local b=Kit.button(parent,text,size,position,fn,style or "primary")
	b:SetAttribute("FixedHover",true)
	-- Vector paths copy their parent's ZIndex when created.
	b.ZIndex=math.max(b.ZIndex,27)
	local tone=style=="quiet" and D.Ink or D.Soot
	Kit.setButtonMood(b,tone)
	local edge=b.Parent.LiquidBody.OnePieceLiquidBody
	local shade=edge:FindFirstChildOfClass("UIGradient")
	if shade then
		shade.Color=ColorSequence.new({
			ColorSequenceKeypoint.new(0,Color3.fromRGB(209,235,255)),
			ColorSequenceKeypoint.new(.4,Color3.fromRGB(145,157,175)),
			ColorSequenceKeypoint.new(.73,Color3.fromRGB(192,182,176)),
			ColorSequenceKeypoint.new(1,Color3.fromRGB(245,221,199))})
	end
	if not small then
		b.TextSize=17
		lettering(b,false)
	end
	b:SetAttribute("GlassTheme","Ash")
	b:SetAttribute("ForgeGlass",true)
	b:SetAttribute("GlassSmall",small==true)
	return b
end
return module
