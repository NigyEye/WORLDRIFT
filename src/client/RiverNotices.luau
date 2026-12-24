local kit=require(script.Parent:WaitForChild("UiKit"))
local cfg=require(script.Parent:WaitForChild("RiverNoticeData"))
local lettering=require(script.Parent:WaitForChild("MenuLetterData"))
local waterLevel=require(script.Parent:WaitForChild("MenuWaterLevel"))
local letteringFor=require(script.Parent:WaitForChild("MenuLettering"))
local Notices={}

function Notices.create(gui,heading,title,lines)
	local style=title and cfg.Release or cfg.Weekend
	local w,h=style.Size.X,style.Size.Y
	local card=kit.frame(gui,UDim2.fromOffset(w,h),UDim2.new(title and 0 or 1,title and cfg.Border or -w-cfg.Border,1,-h-cfg.Inset),style.Body,1)
	card.Name=title and "UpdateBanner" or "WeekendBanner"
	card:SetAttribute("FlowChannel",title and 7 or 8)
	kit.corner(card,cfg.Border)
	local body=Instance.new("ImageLabel")
	body.Name="OnePieceLiquidBody"
	body.BackgroundTransparency=1
	body.Size=UDim2.fromScale(1,1)
	body.ZIndex=card.ZIndex
	body.ScaleType=Enum.ScaleType.Stretch
	body.Parent=card
	local depth=Instance.new("UIGradient",body)
	depth.Color=ColorSequence.new(Color3.new(1,1,1),Color3.fromRGB(96,119,169))
	depth.Rotation=76
	local labels={}
	local function add(name,text,x,y,size,water)
		local line=kit.label(card,text,UDim2.fromOffset(w-x-cfg.Padding,size+4),UDim2.fromOffset(x,y),size,Color3.new(1,1,1))
		line.Name=name
		line.TextWrapped=false
		line.TextStrokeTransparency=.48
		line.TextStrokeColor3=cfg.Ink
		table.insert(labels,letteringFor(line,false,water))
	end
	local x=cfg.IconX
	local y=cfg.HeaderTop+8
	pcall(require(script.Parent:WaitForChild("MenuIcon")),card,title and "release" or "weekend",UDim2.fromOffset(x,y))
	add("Heading",heading,x+21,cfg.HeaderTop,cfg.Header,style.Accent)
	local line=kit.frame(card,UDim2.new(1,-2*cfg.Padding,0,1),UDim2.fromOffset(cfg.Padding,cfg.Line),style.Accent,.38)
	line.ZIndex=card.ZIndex+1
	Instance.new("UIGradient",line).Transparency=NumberSequence.new(0,1)
	if title then add("Title",title,cfg.Padding,cfg.TitleTop,cfg.Title,lettering.Water) end
	for i,text in lines do
		add("Detail"..i,(title and "• " or "")..text,cfg.Padding,(title and cfg.First or cfg.Bonus)+(i-1)*cfg.Row,cfg.Body,lettering.Water)
	end
	local sample=waterLevel(card)
	kit.liquidNotice(card,body,style.Style,function(t,still)
		local fill=sample(t,still)
		local phase=still and 0 or t*lettering.Speed
		local wave=still and 0 or math.sin(phase)
		local slope=cfg.Slant*wave
		-- One tilted surface crosses every line in card coordinates.
		local level=h*(1-fill)+math.abs(math.tan(math.rad(slope)))*w*.5
		for _,ripple in labels do
			ripple(phase,level,math.tan(math.rad(slope)))
		end
	end)
	return card
end
return Notices
