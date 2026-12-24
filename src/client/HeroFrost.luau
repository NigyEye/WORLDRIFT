-- Theme pigment comes from the hero. All inspection panels share the soft
-- ink edge so a large dialog never repeats a line of small border sprites.
local kit=require(script.Parent:WaitForChild("UiKit"))
local ledger=require(script.Parent:WaitForChild("Ledger"))
local D=require(script.Parent:WaitForChild("HeroSkinData"))
local motifs=require(script.Parent:WaitForChild("LiquidMotifData")).Heroes
local function apply(panel,heroId)
	local source=heroId and script.Parent:FindFirstChild("Skin_"..heroId)
	if not source then return end
	local theme=require(source)
	local journal=panel.Name=="HallJournal"
	if journal then
		panel.Position=UDim2.new(1,-D.Margin,.49,0)
		panel:FindFirstChildOfClass("UISizeConstraint").MinSize=Vector2.new(
			math.min(D.MinWidth,math.max(0,panel.Parent.AbsoluteSize.X-D.Margin*2)),0)
	else
		local gui=panel:FindFirstAncestorOfClass("ScreenGui")
		local drawer=gui and gui:FindFirstChild("HallJournal",true)
		if drawer and drawer.Visible then
			drawer.Visible=false
			panel.Destroying:Once(function()
				if drawer.Parent then drawer.Visible=true end
			end)
		end
	end
	-- Modal descendants are lifted together by Lobby after this pass.
	local surface=ledger.attach(panel,true,false,ledger.ink.Shade:Lerp(theme.Base,D.ShadeTint))
	surface.Name="HeroSurface"
	surface.ZIndex=0
	local light=Instance.new("UIGradient")
	light.Color=ColorSequence.new(Color3.new(1,1,1),D.Shadow)
	light.Rotation=D.WashAngle
	light.Parent=surface
	local accent=theme.Accent:Lerp(theme.Light,D.Blend)
	for _,v in panel:GetDescendants() do
		if v:IsA("TextLabel") then
			if v.TextColor3==kit.Colors.Muted then v.TextColor3=accent:Lerp(kit.Colors.Muted,D.Blend)
			elseif v.TextColor3==kit.Colors.Gold or v.TextColor3==kit.Colors.Petal then v.TextColor3=accent
			else v.TextColor3=D.Text end
		elseif v:IsA("TextButton") and v:GetAttribute("LiquidBaseColor") then
			local selected = v:GetAttribute("SelectedAbility")
			local base = theme.Base:Lerp(theme.Accent,selected and D.SelectedWater or D.Water)
			v:SetAttribute("GlassTheme",motifs[heroId])
			v:SetAttribute("HeroGlass",heroId)
			v:SetAttribute("LiquidBaseColor",base)
			v.TextColor3=selected and D.SelectedText or D.Text
			if selected then
				local glint = kit.frame(v,UDim2.new(D.SelectedWidth,0,0,D.SelectedHeight),
					UDim2.fromScale(.5,D.SelectedY),theme.Light,0)
				glint.Name = "SelectedRipple"
				glint.AnchorPoint = Vector2.new(.5,.5)
				glint.ZIndex = v.ZIndex + 1
				local gradient = Instance.new("UIGradient")
				gradient.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(.5,0), NumberSequenceKeypoint.new(1,1),
				})
				gradient.Parent = glint
			end
			local lip=v.Parent:FindFirstChild("LiquidBody")
			if lip then lip.BackgroundColor3=base end
		elseif v:IsA("ScrollingFrame") then v.ScrollBarThickness=0
		elseif v.Name:match("^HeroSkill_") and v:IsA("Frame") then
			v.BackgroundTransparency=1
			local rim=v:FindFirstChildOfClass("UIStroke")
			if rim then rim.Enabled=false end
			local wash=kit.button(v,"",UDim2.fromScale(1,1),nil,function() end,"quiet")
			wash:SetAttribute("GlassTheme",motifs[heroId])
			wash:SetAttribute("HeroGlass",heroId)
			wash.Active=false
			wash.Selectable=false
			wash.Parent.LiquidBody.ZIndex=v.ZIndex+1
			wash.Parent.LiquidBody.OnePieceLiquidBody.ZIndex=v.ZIndex+1
			wash.ZIndex=v.ZIndex+1
			wash.Parent.ZIndex=v.ZIndex+1
			wash:SetAttribute("LiquidBaseColor",theme.Base:Lerp(theme.Accent,D.Wash))
			for _,label in v:GetChildren() do
				if label:IsA("TextLabel") then label.ZIndex=v.ZIndex+2 end
			end
		elseif v.Name=="AbilityDemonstration" then
			v.BackgroundTransparency=1
			v.Ambient=D.Ambient
			v.LightColor=D.Text
			local corner=v:FindFirstChildOfClass("UICorner")
			if corner then corner:Destroy() end
		elseif v.Name=="AbilityTimeline" then
			v.BackgroundColor3=theme.Base
			v.Progress.BackgroundColor3=accent
		end
	end
end
return {apply=apply}
