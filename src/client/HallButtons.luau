local kit=require(script.Parent:WaitForChild("UiKit"))
local rgb=Color3.fromRGB
local Buttons={}
function Buttons.water(parent,text,size,pos,fn,style)
	local b=kit.button(parent,text,size,pos,fn,style)
	b:SetAttribute("FixedHover",true)
	b:SetAttribute("GlassTheme","Grove")
	b:SetAttribute("ImmediateActivation",true)
	kit.setButtonMood(b,style=="quiet" and rgb(42,83,110) or rgb(33,115,137))
	return b
end
function Buttons.cosmic(parent,text,size,pos,fn,style)
	local b=kit.button(parent,text,size,pos,fn,style)
	local quiet=style=="quiet"
	kit.setButtonMood(b,quiet and rgb(65,64,124) or rgb(123,79,193))
	local body=b.Parent.LiquidBody.OnePieceLiquidBody
	local tint=body:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
	tint.Color=ColorSequence.new({
		ColorSequenceKeypoint.new(0,rgb(99,191,255)),
		ColorSequenceKeypoint.new(.52,rgb(232,150,255)),
		ColorSequenceKeypoint.new(1,rgb(133,247,255)),
	})
	tint.Rotation=24
	tint.Parent=body
	b:SetAttribute("GlassTheme","Crown")
	return b
end
return Buttons
