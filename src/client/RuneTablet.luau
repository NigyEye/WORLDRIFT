local tr = require(script.Parent:WaitForChild("WorldLanguage")).text
local D=require(script.Parent:WaitForChild("RuneData"))
local M={}
-- Ink over the actual cave, with a soft falloff towards the hero. All
-- actions stay outside the scrolling region, even on a short landscape.
function M.panel(gui)
	local p=Instance.new("Frame")
	p.BackgroundTransparency=1
	p.Parent=gui
	local shadow=Instance.new("Frame")
	shadow.Name="CaveShade"
	shadow.AnchorPoint=Vector2.one
	shadow.BackgroundColor3=D.Ash
	shadow.BorderSizePixel=0
	shadow.Parent=p
	local shade=Instance.new("UIGradient")
	shade.Transparency=NumberSequence.new({
		NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.17,.78),
		NumberSequenceKeypoint.new(.38,.31),NumberSequenceKeypoint.new(.66,.13),
		NumberSequenceKeypoint.new(1,.08),
	})
	shade.Parent=shadow
	local function fit()
		local size=gui.AbsoluteSize
		local x,y=size.X,size.Y
		if x<=0 or y<=0 then return end
		local base=x/y<D.Breakpoint
		local w,h,dx,dy
		if base then
			w=math.min(x-D.Gap*2,D.Panel.X)
			h=math.min(y*.59,math.clamp(y*D.Bottom,D.Floor,D.Panel.Y))
			dx=(x-w)*.5
			dy=D.Gap
		else
			w=math.min(x*.49,math.clamp(x*D.PhoneRatio,D.Minimum,D.Panel.X))
			h=math.min(D.Panel.Y,y-D.Gap*2)
			dx=math.max(D.Gap,x*.036)
			dy=(y-h)*.5
		end
		p:SetAttribute("LowShelf",base)
		p.Size=UDim2.fromOffset(w,h)
		p.Position=UDim2.new(1,-dx,1,-dy-h*.5)
		shadow.Size=UDim2.fromOffset(base and x or w*1.52+dx,base and h*1.42+dy or y)
		shadow.Position=UDim2.new(1,dx,1,dy)
		shade.Rotation=if base then 90 else 0
	end
	local c=gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	p.Destroying:Once(function() c:Disconnect() end)
	fit()
	return p
end
function M.arrange(panel,info,back)
	local kit=require(script.Parent.UiKit)
	local layout=info:FindFirstChildOfClass("UIListLayout")
	local forge=panel:FindFirstChild("ClaimStar",true)
	local function layoutPage()
		local size=panel.AbsoluteSize
		local height=size.Y
		local h=math.clamp(math.floor(height*.132),42,D.ButtonHeight)
		local short=height<384
		local gap=short and 2 or 7
		local reserved=forge and 2*h+2*gap or h+gap
		local head=if short then {21,27,21} else {30,38,27}
		local space=height-reserved
		local slotHeight=math.clamp(math.floor((space-head[1]-head[2]-head[3]-5*gap-2)/3),36,60)
		local width=math.max(1,size.X)
		info.Size=UDim2.new(1,0,0,math.max(0,space))
		layout.Padding=UDim.new(0,gap)
		for _,item in info:GetChildren() do
			if item:IsA("TextLabel") then
				item.Size=UDim2.new(1,0,0,head[item.LayoutOrder])
				item.TextYAlignment=Enum.TextYAlignment.Center
				item.TextXAlignment=Enum.TextXAlignment.Center
				item.TextStrokeTransparency=.47
			elseif item:IsA("Frame") then
				item.Size=UDim2.new(1,0,0,slotHeight)
				local spacing=math.min(D.Size+D.Gap,(width-8)/D.Length)
				local cellSize=math.min(D.Size,spacing-1)
				for _,row in item:GetChildren() do
					if not row.Name:match("^Cipher") then
						row:FindFirstChildOfClass("UITextSizeConstraint").MaxTextSize=short and 11 or 13
					else
						local j=0
						for _,cell in row:GetChildren() do
							if not cell:IsA("GuiObject") then continue end
							j+=1
							cell.Size=UDim2.fromOffset(cellSize,cellSize)
							cell.Position=UDim2.new(.5,(j-(D.Length+1)/2)*spacing,.5,0)
						end
					end
				end
			end
		end
		if forge then
			forge.Parent.Size=UDim2.new(1,0,0,h)
			forge.Parent.Position=UDim2.new(0,0,1,-h*2-gap)
		end
		back.Parent.Size=UDim2.new(1,0,0,h)
		back.Parent.Position=UDim2.new(0,0,1,-h)
	end
	info.ScrollBarThickness=0
	info.Position=UDim2.new()
	layout.VerticalAlignment=Enum.VerticalAlignment.Top
	if forge then kit.setButtonMood(forge,Color3.fromRGB(46,114,142)) end
	local connection=panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutPage)
	panel.Destroying:Once(function() connection:Disconnect() end)
	layoutPage()
end
function M.button(parent,text,bounds,position,callback)
	local kit=require(script.Parent.UiKit)
	local b=kit.button(parent,text,bounds,position,callback,"quiet")
	b:SetAttribute("GlassTheme","Ore")
	b:SetAttribute("FixedHover",true)
	kit.setButtonMood(b,Color3.fromRGB(36,76,101))
	b.TextScaled=true
	Instance.new("UITextSizeConstraint",b).MaxTextSize=D.Title
	b:GetPropertyChangedSignal("LayoutOrder"):Connect(function()
		if b.Parent then b.Parent.LayoutOrder=b.LayoutOrder end
	end)
	return b
end
local atlas
local function makeAtlas()
	local image=game:GetService("AssetService"):CreateEditableImage({Size=Vector2.new(#D.Paths*D.Cell,D.Cell)})
	if not image then return end
	local white=Color3.new(1,1,1)
	local mode=Enum.ImageCombineType.Overwrite
	for index,path in D.Paths do
		for stroke in path:gmatch("%x+") do
			local previous
			for x,y in stroke:gmatch("(%x)(%x)") do
				local p=Vector2.new(index-1+tonumber(x,16)/16,tonumber(y,16)/16)*D.Cell
				if previous then
					local steps=math.max(1,math.ceil((p-previous).Magnitude))
					for step=0,steps do
						image:DrawCircle(previous:Lerp(p,step/steps),D.Ink,white,0,mode)
					end
				end
				previous=p
			end
		end
	end
	return image
end
local function change(cell,random)
	if atlas then
		local old=cell.ImageRectOffset.X/D.Cell
		local nextId=(old+random:NextInteger(1,#D.Paths-1))%#D.Paths
		cell.ImageRectOffset=Vector2.new(nextId*D.Cell,0)
	else
		cell.Text=D.Fallback[random:NextInteger(1,#D.Fallback)]
	end
end

function M.inscribe(info,count,rewards,stars,founder,hasPassOffer)
	local hints={}
	local function updatePrices(owned)
		for i,rank in stars do
			local price
			if i<=count then
				price=tr("Выкована")
			elseif owned then
				price=(tr("%d монет · Основатель")):format(rank.coins)
			elseif hasPassOffer and owned==nil then
				price=(tr("%d монет · проверка пропуска")):format(rank.coins)
			else
				price=(tr("%d монет  ·  %d эссенции")):format(rank.coins,rank.essence)
			end
			hints[i].Text=(tr("Звезда %d   /   %s")):format(i,price)
		end
	end
	local random=Random.new()
	local rows={}
	for i,rank in stars do
		local slot=Instance.new("Frame")
		slot.BackgroundTransparency=1
		slot.LayoutOrder=4+i
		slot.Size=UDim2.new(1,-10,0,D.Row)
		slot.Parent=info
		local hint=Instance.new("TextLabel")
		hint.BackgroundTransparency=1
		hint.Font=Enum.Font.GothamMedium
		hint.TextSize=11
		hint.TextColor3=D.Price
		hint.TextStrokeTransparency=.45
		hint.TextScaled=true
		local maximum=Instance.new("UITextSizeConstraint",hint)
		maximum.MaxTextSize=13
		hint.Size=UDim2.fromScale(1,.4)
		hints[i]=hint
		hint.Parent=slot
		local row=Instance.new("TextLabel")
		row.Name="Cipher"..i
		row.LayoutOrder=4+i
		row.BackgroundTransparency=1
		row.Size=UDim2.fromScale(1,.6)
		row.Position=UDim2.fromScale(0,.4)
		row.Font=Enum.Font.GothamMedium
		row.TextColor3=Color3.new(1,1,1)
		row.TextScaled=true
		Instance.new("UITextSizeConstraint",row).MaxTextSize=D.Title
		local g=Instance.new("UIGradient",row)
		g.Color=D.Tones
		if i<=count then
			row.Text=tr(rewards[i].name)
			g.Enabled=false
			row.TextColor3=rewards[i].color:Lerp(Color3.new(1,1,1),D.Lighten)
		else
			row.Text=""
			if atlas==nil then
				local ok,image=pcall(makeAtlas)
				atlas=ok and image or false
			end
			local cells={}
			for j=1,D.Length do
				local cell=Instance.new(atlas and "ImageLabel" or "TextLabel")
				cell.BackgroundTransparency=1
				cell.AnchorPoint=Vector2.new(.5,.5)
				cell.Size=UDim2.fromOffset(D.Size,D.Size)
				cell.Position=UDim2.new(.5,(j-(D.Length+1)/2)*(D.Size+D.Gap),.5,0)
				if atlas then
					cell.ImageContent=Content.fromObject(atlas)
					cell.ImageRectSize=Vector2.new(D.Cell,D.Cell)
				else
					cell.TextSize=D.Size
				end
				change(cell,random)
				cell.Parent=row
				cells[j]=cell
			end
			table.insert(rows,cells)
		end
		row.Parent=slot
	end
	local still=game:GetService("GuiService").ReducedMotionEnabled
	local function paint(t)
		for i,cells in rows do
			local first=random:NextInteger(1,D.Length)
			for j,cell in cells do
				if not still and (j-first)%D.Length<D.Changes then change(cell,random) end
				local u=(1+math.sin(t*D.Speed+i+j*D.Drift))*.5
				local keys=D.Tones.Keypoints
				local color=keys[1].Value
				for k=2,#keys do
					local a,b=keys[k-1],keys[k]
					if u<=b.Time then color=a.Value:Lerp(b.Value,(u-a.Time)/(b.Time-a.Time)) break end
				end
				if atlas then cell.ImageColor3=color else cell.TextColor3=color end
			end
		end
	end
	paint(0)
	updatePrices(founder)
	if #rows==0 or still then return updatePrices end
	task.spawn(function()
		while info:IsDescendantOf(game) do
			paint(os.clock())
			task.wait(D.Tick)
		end
	end)
	return updatePrices
end
return M
