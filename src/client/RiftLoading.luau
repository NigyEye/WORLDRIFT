local Loading={}
local rgb=Color3.fromRGB
local scale=UDim2.fromScale
local offset=UDim2.fromOffset
local function element(class,parent,name,x,y,w,h)
	local item=Instance.new(class)
	item.Name=name
	item.BackgroundTransparency=1
	item.BorderSizePixel=0
	item.AnchorPoint=Vector2.one*.5
	item.Position=scale(x,y)
	item.Size=offset(w,h)
	item.Parent=parent
	return item
end

-- Оба экрана используют одни и те же декодированные рисунки.
local images={}
local immutable=require(script.Parent:WaitForChild("StaticPaint"))
function Loading.art(parent,name,x,y,w,h)
	local label=element("ImageLabel",parent,name,x,y,w,h)
	local ok,err=pcall(function()
		if not images[name] then
			local asset=require(script.Parent:WaitForChild(name.."Data",3))
			local enc=game:GetService("EncodingService")
			local image=game:GetService("AssetService"):CreateEditableImage({Size=asset.size})
			if not image then return end
			image:WritePixelsBuffer(Vector2.zero,asset.size,enc:DecompressBuffer(enc:Base64Decode(buffer.fromstring(asset.pixels)),Enum.CompressionAlgorithm.Zstd))
			images[name]=immutable(image)
		end
		label.ImageContent=images[name]
	end)
	if not ok then warn(name,err) end
	return label
end

local D=require(script.Parent:WaitForChild("WorldLoaderData"))
local language=require(script.Parent:WaitForChild("WorldLanguage"))
local gui=game:GetService("GuiService")
local run=game:GetService("RunService")

-- Each silhouette has its own vanishing line. The foreground extends beyond
-- all four edges, even when the phone rotates in the middle of a load.
local function valley(shade,crest)
	local layers,stars={},{}
	for i,key in {"RiftNight","PassRuins","PassGrove"} do
		local item=Loading.art(shade,key,.5,.5,1,1)
		item.ScaleType=Enum.ScaleType.Crop
		item.Size=scale(1.05,1.05)
		item.ZIndex=2*i
		layers[i]=item
	end
	local haze=Loading.art(shade,"WakeVeil",.5,.648,1,1)
	haze.Size=scale(1.47,.252)
	haze.ZIndex=5
	haze.ImageColor3=rgb(162,149,215)
	haze.ImageTransparency=.81
	for _,spark in D.Stars do
		local x,y,w,phase=table.unpack(spark)
		local star=Loading.art(shade,"WakeStar",x,y,w,w)
		star.ImageColor3=rgb(212,206,254)
		star.ZIndex=3
		star.ImageTransparency=.44
		table.insert(stars,{star,phase})
	end
	local input=game:GetService("UserInputService")
	local t,x,y,beat=0,0,0,0
	local parked=false
	local connection=run.Heartbeat:Connect(function(dt)
		beat+=dt
		if beat<1/D.TickHz or not shade.Parent then return end
		local still=gui.ReducedMotionEnabled
		if parked and still then beat=0 return end
		parked=still
		t=if still then 0 else t+beat
		local view=shade.AbsoluteSize
		local aim=Vector2.zero
		if input.MouseEnabled and not still and view.X>0 and view.Y>0 then
			aim=input:GetMouseLocation()/view-Vector2.one*.5
		end
		local blend=1-math.exp(-beat*4)
		beat=0
		x=if still then 0 else x+(math.clamp(aim.X,-.5,.5)-x)*blend
		y=if still then 0 else y+(math.clamp(aim.Y,-.5,.5)-y)*blend
		for i,layer in layers do
			local weight=(i/#layers)^2
			layer.Position=scale(.5+D.ParallaxX*weight*(.4*math.sin(t*.36)-x),
				.5+D.ParallaxY*weight*(.5*math.sin(t*.68)-y))
		end
		haze.Position=scale(.5+.18*math.sin(t*.25),.65+.02*math.sin(t*.42))
		crest.Position=scale(.5,.293+.008*math.sin(t*1.59))
		for _,p in stars do
			p[1].ImageTransparency=.53+.34*math.sin(t*1.8+p[2])
		end
	end)
	shade.Destroying:Once(function() connection:Disconnect() end)
end

function Loading.mount(shade)
	shade.BackgroundColor3=rgb(7,9,26)
	local card=element("Frame",shade,"BootStatus",.5,.5,D.Card.X,D.Card.Y)
	card.ZIndex=9
	local sizing=Instance.new("UIScale",card)
	local crest=Loading.art(card,"RiftCrest",.5,.293,148,148)
	crest.ZIndex=10
	valley(shade,crest)
	local function text(name,value,x,y,w,h,size,font,color)
		local label=element("TextLabel",card,name,x,y,w,h)
		label.Font=font
		label.TextSize=size
		label.TextColor3=color
		label.Text=value
		label.TextStrokeTransparency=.52
		label.TextStrokeColor3=rgb(9,8,22)
		label.ZIndex=10
		return label
	end
	local gold=rgb(255,218,170)
	local title=text("Title",language.title,.5,.491,641,84,55,Enum.Font.GothamBlack,rgb(218,222,247))
	require(script.Parent:WaitForChild("RiftWordmark")).mount(title,true)

	local count=#D.Stages
	local span=D.StepSpan
	local status=text("Status","",.5,.708,span+116,68,D.CaptionSize,Enum.Font.GothamMedium,rgb(245,239,250))
	status.TextWrapped=true
	local marker=text("Stages","",.5,.866,176,32,16,Enum.Font.GothamBold,gold)
	local track=element("Frame",card,"Milestones",.5,.789,span,1)
	track.BackgroundColor3=rgb(155,162,200)
	track.BackgroundTransparency=.48
	track.ZIndex=10
	local gems={}
	for i,stage in D.Stages do
		local x=(i-1)/(count-1)
		local halo=Loading.art(track,"WakeStar",x,.5,44,44)
		halo.ZIndex=10
		local gem=element("Frame",track,stage[1],x,.5,6,6)
		gem.BackgroundTransparency=0
		gem.Rotation=45
		gem.ZIndex=11
		gems[i]={gem,halo}
	end
	local function fit()
		local view=shade.AbsoluteSize
		local factor=math.clamp(math.min(view.X/700,view.Y/526),.38,2)
		sizing.Scale=factor
		local boost=math.clamp(1/factor,1,1.7)
		status.TextSize=math.round(math.max(D.MinCaption/factor,D.CaptionSize))
		marker.TextSize=math.round(16*boost)
		status.Size=offset(math.min(638,span+116*boost),76*boost)
		if factor<.68 then
			status.Position=scale(.5,.678)
			marker.Position=scale(.5,.88)
		else
			status.Position=scale(.5,.705)
			marker.Position=scale(.5,.862)
		end
	end
	shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	local finished,progress,order={},{},{}
	local total,degraded,fatal=0,false,false
	local languageIndex=if language.english then 2 else 1
	local keys={}
	for _,stage in D.Stages do keys[stage[1]]=true end
	local function draw()
		local current
		for i,stage in D.Stages do
			local key=stage[1]
			local done=finished[key]
			local active=not done and not current
			if active then current=stage end
			local gem,light=table.unpack(gems[i])
			gem.Size=if active then offset(9,9) else offset(6,6)
			gem.BackgroundColor3=if done=="fallback" then rgb(179,139,145) elseif done then gold
				elseif active then rgb(216,218,253) else rgb(85,87,118)
			light.ImageColor3=gem.BackgroundColor3
			light.ImageTransparency=if active then .06 elseif done then .47 else 1
		end
		local key=current and current[1] or "Ready"
		card:SetAttribute("WaitingFor",key)
		card:SetAttribute("Completed",total)
		marker.Text=("%d  /  %d"):format(total,count)
		if current then
			status.Text=current[1+languageIndex]..(progress[key] or "…")
		else
			status.Text=(if degraded then D.Fallback else D.Finish)[languageIndex]
		end
	end
	local function update(key,n,limit)
		if fatal or finished[key] or not card.Parent then return end
		if n and n>0 then
			progress[key]=if limit and limit>0 then ("   ·   %d/%d"):format(n,limit) else ("   ·   %d"):format(n)
			if card:GetAttribute("WaitingFor")==key then draw() end
		end
	end
	local function done(key,ok)
		assert(keys[key],key)
		if fatal or finished[key] or not card.Parent then return end
		finished[key]=if ok==false then "fallback" else "ready"
		degraded=degraded or ok==false
		total+=1
		if run:IsStudio() then
			table.insert(order,{key,finished[key],math.round(time()*1000)})
		end
		draw()
	end
	local function fail(message)
		fatal=true
		status.Text=message
		marker.Visible=false
		track.Visible=false
	end
	local function reveal(scene)
		if fatal or total~=count then return false end
		scene:SetAttribute("StartupDegraded",degraded)
		if run:IsStudio() then scene:SetAttribute("ReadyStages",game.HttpService:JSONEncode(order)) end
		if not gui.ReducedMotionEnabled then
			task.wait(D.Hold)
			local fade=game:GetService("TweenService")
			local info=TweenInfo.new(D.Reveal,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut)
			for _,obj in shade:GetDescendants() do
				if obj:IsA("TextLabel") then
					fade:Create(obj,info,{TextTransparency=1,TextStrokeTransparency=1}):Play()
				elseif obj:IsA("ImageLabel") then
					fade:Create(obj,info,{ImageTransparency=1}):Play()
				elseif obj:IsA("Frame") and obj.BackgroundTransparency<1 then
					fade:Create(obj,info,{BackgroundTransparency=1}):Play()
				end
			end
			local opening=fade:Create(shade,info,{BackgroundTransparency=1})
			opening:Play()
			opening.Completed:Wait()
		end
		return true
	end
	draw()
	return {card=card,update=update,done=done,fail=fail,reveal=reveal}
end
return Loading
