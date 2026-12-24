-- A constellation in the game camera. No backing board, cards or scrolling
-- list. Inspecting a sign never spends a point. Only the explicit choice
-- dispatches a request, and every decision remains server-authoritative.
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Gui=game:GetService("GuiService")
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Data=require(Shared:WaitForChild("ResonanceData"))
local Names=require(Shared:WaitForChild("HeroData"))
local Language=require(script.Parent:WaitForChild("WorldLanguage"))
local tr=Language.text
local D=require(script.Parent:WaitForChild("TalentDriftData"))
local Seat=require(script.Parent:WaitForChild("GlyphSeatsData"))
local Relics=require(script.Parent:WaitForChild("AstralRelics"))
local Kit=require(script.Parent:WaitForChild("UiKit"))
local Buttons=require(script.Parent:WaitForChild("HallButtons"))
local xy,offset=Vector2.new,UDim2.fromOffset
local sin,cos,pi=math.sin,math.cos,math.pi
local clamp,min,max,round=math.clamp,math.min,math.max,math.round
local function ease(t)
	t=clamp(t,0,1)
	return t*t*(3-2*t)
end
local function shade(parent,name)
	local f=Instance.new("Frame")
	f.Name=name
	f.BackgroundTransparency=1
	f.Size=UDim2.fromScale(1,1)
	f.BorderSizePixel=0
	f.Parent=parent
	return f
end
local function text(parent,name,caption,size,color)
	local item=Instance.new("TextLabel")
	item.Name=name
	item.BackgroundTransparency=1
	item.AnchorPoint=Vector2.one*.5
	item.Text=caption
	item.TextScaled=true
	item.TextWrapped=true
	item.TextColor3=color
	item.TextStrokeColor3=D.Ink
	item.TextStrokeTransparency=.48
	item.Font=Enum.Font.GothamMedium
	item.ZIndex=4
	local cap=Instance.new("UITextSizeConstraint",item)
	cap.MaxTextSize=size
	item.Parent=parent
	return item
end
local function tap(parent,name,caption,fn)
	local b=Instance.new("TextButton")
	b.Name=name
	b.Text=caption
	b.TextSize=27
	b.TextColor3=D.Silver
	b.Font=Enum.Font.GothamMedium
	b.BackgroundTransparency=1
	b.AutoButtonColor=false
	b.AnchorPoint=Vector2.one*.5
	b.BorderSizePixel=0
	b.ZIndex=5
	b.Activated:Connect(fn)
	b.Parent=parent
	return b
end
local function move(item,x,y,w,h)
	item.Position=offset(round(x),round(y))
	item.Size=offset(round(w),round(h))
end
local function action(parent,name,label,fn,style)
	local b=Buttons.cosmic(parent,label,offset(160,44),nil,fn,style)
	b.Name=name
	b.TextScaled=true
	b.TextWrapped=true
	b.Parent.AnchorPoint=Vector2.one*.5
	Instance.new("UITextSizeConstraint",b).MaxTextSize=14
	return b
end

local function create(gui,owner,body,content,h)
	local sky=shade(gui,"ResonanceDiagram")
	sky.Visible=false
	sky.ZIndex=5
	local header=shade(sky,"ResonanceHeroSelector")
	local footer=shade(sky,"OrchardActions")
	local canopy=shade(sky,"FloatingTalents")
	local detail=shade(sky,"Starlight")
	detail.Visible=false
	local nodes={}
	local connections={}
	local target,inspected,spring,clock,locked=nil,nil,0,0,false
	local confirming,armed=false,false
	local rig,fit
	local current=table.find(h.roster,h.id) or 1
	local inSky=workspace:FindFirstChild("HeroHall",true)~=nil
	local function listen(signal,fn)
		table.insert(connections,signal:Connect(fn))
	end
	local function teardown()
		if not sky then return end
		for _,c in connections do c:Disconnect() end
		table.clear(connections)
		if rig then rig.parts:Destroy() rig=nil end
		sky:Destroy()
		sky=nil
	end
	owner.Destroying:Once(teardown)
	listen(content:GetPropertyChangedSignal("Visible"),function()
		if not content.Visible then teardown() end
	end)
	-- Read sparse numeric keys in both forms. The profile supplies only
	-- progress. Names and effects come from the same aspect as combat.
	for tier,pair in h.tree do
		local choice=h.choices[tier] or h.choices[tostring(tier)]
		local goal=h.goals[tier]
		local available=tier<=h.open
		local earned=math.min(tonumber(h.stats[goal.stat]) or 0,goal.need)
		for index,effect in pair do
			local seat=Seat.Origins[Seat.Branches[tier][index]]
			local active=(choice==index)
			local free=available and choice==nil
			local color=if active then D.Chosen elseif free then D.Bright elseif available then D.Sealed else D.Locked
			local node={
				seat=seat,glyph=Relics.glyph(effect,tier,index),name=tr(effect.name),
				goal=goal,have=earned,available=available,selected=active,free=free,
				effect=effect,tier=tier,option=index,base=color,
				intensity=0,phase=tier*3.1+index*.976,sign=index*2-3,
			}
			nodes[#nodes+1]=node
		end
	end
	local hero=text(header,"Hero",tr(Names[h.id].name),25,D.Silver)
	hero.Font=Enum.Font.GothamBold
	local origin=text(header,"Aspect",h.aspect,14,D.Dusk)
	local count=text(footer,"Unlocked",("%d / %d"):format(h.open,#h.tree),16,D.Mist)
	local function cycle(delta)
		if not sky or locked or inspected or confirming then return end
		h.switch(h.roster[(current-1+delta)%#h.roster+1])
	end
	local prev=tap(header,"PreviousTree","‹",function() cycle(-1) end)
	local nextHero=tap(header,"NextTree","›",function() cycle(1) end)
	prev.Visible=#h.roster>1
	nextHero.Visible=prev.Visible
	local prefix=text(detail,"State","",16,D.Dusk)
	local title=text(detail,"TalentName","",29,D.Silver)
	title.Font=Enum.Font.GothamBold
	local effect=text(detail,"Bonus","",21,D.Ready)
	local condition=text(detail,"Requirement","",16,D.Silver)
	local progress=text(detail,"Count","",15,D.Gold)
	local function available(item,on)
		item.Selectable=on
		item.Interactable=on
	end
	local function enableNodes(on)
		for _,n in nodes do
			available(n.hit,on)
			n.hit.Visible=on
			n.label.Visible=on
		end
		header.Visible=on
		footer.Visible=on
	end
	local function leave()
		if not sky or locked then return end
		if not inspected and not confirming then
			if spring<=0 then h.back() end
			return
		end
		local n=inspected
		inspected,confirming,target=nil,false,nil
		sky:SetAttribute("Inspecting",nil)
		detail.Visible=false
		armed=Gui.SelectedObject~=nil
		enableNodes(true)
		if armed then Gui.SelectedObject=n and n.hit or nodes[1].hit end
	end
	local back=action(footer,"ResonanceBack",tr("НАЗАД"),leave,"quiet")
	local close=action(detail,"LeaveTalent",tr("НАЗАД"),leave,"quiet")
	local confirm=action(detail,"ConfirmTalent",tr("ВЫБРАТЬ"),function()
		if not sky or locked or spring<1 then return end
		if confirming then
			locked=true
			h.reset()
		elseif inspected and inspected.free then
			locked=true
			h.choose(inspected.tier,inspected.option)
		end
	end,"main")
	local function reveal(canAct)
		armed=Gui.SelectedObject~=nil
		enableNodes(false)
		detail.Visible=true
		confirm.Parent.Visible=canAct
		available(confirm,false)
		if armed then Gui.SelectedObject=close end
		fit()
	end
	local function inspect(n)
		if not sky or locked or inspected or confirming or not n.alpha or n.alpha<.5 then return end
		inspected,target=n,n
		sky:SetAttribute("Inspecting",n.hit.Name)
		local state=if n.selected then tr("Выбран") elseif n.free then tr("Доступен")
			elseif n.available then tr("Выбран парный талант") else tr("Закрыт")
		prefix.Text=D.Names[n.tier].."    ·    "..state
		prefix.TextColor3=if n.selected then D.Gold elseif n.free then D.Ready else D.Dusk
		title.Text=n.name
		effect.Text=Data.DescribeNode(n.effect,Language.english and tr or nil)
		local legacy=n.available and n.have<n.goal.need
		condition.Text=if legacy then tr("Зачтено по другой цели") else tr(n.goal.text)
		progress.Text=if legacy then "" else Kit.formatNumber(n.have).." / "..Kit.formatNumber(n.goal.need)
		confirm.Text=tr("ВЫБРАТЬ")
		reveal(n.free)
	end
	local price=Data.ResetCost
	local hasChoice=next(h.choices)~=nil
	local reset=action(footer,"ResonanceReset",tr("Сбросить дерево · %d монет"):format(price),function()
		if locked or inspected or confirming or not hasChoice then return end
		if h.coins<price then Kit.toast(gui,tr("Не хватает монет"),D.Gold) return end
		confirming=true
		prefix.Text=tr("РЕЗОНАНС")
		prefix.TextColor3=D.Gold
		title.Text=hero.Text
		effect.Text=tr("Сбросить дерево · %d монет"):format(price)
		condition.Text=tr("Открытые пары сохранятся. Выбранные таланты будут сняты.")
		progress.Text=""
		confirm.Text=tr("ПОДТВЕРДИТЬ")
		reveal(true)
	end,"quiet")
	reset.Parent.Visible=hasChoice
	available(reset,hasChoice)
	for i,n in nodes do
		local number=D.Names[n.tier]
		local b=tap(canopy,("ResonanceNode_%d_%d"):format(n.tier,n.option),D.Legends[i],function() inspect(n) end)
		n.hit=b
		b:SetAttribute("Tier",n.tier)
		b:SetAttribute("Chosen",n.selected)
		b:SetAttribute("Available",n.free)
		n.label=text(canopy,"Branch"..i,n.selected and "✓ "..number or number,15,n.selected and D.Gold or D.Dusk)
		n.label.Font=Enum.Font.Garamond
		local function hover()
			if not inspected and not confirming and n.alpha and n.alpha>.45 then target=n end
		end
		local function release()
			if target==n then target=nil end
		end
		b.MouseEnter:Connect(hover)
		b.MouseLeave:Connect(release)
		b.SelectionGained:Connect(hover)
		b.SelectionLost:Connect(release)
	end
	for i,n in nodes do
		local parity=n.option==1 and 1 or -1
		n.hit[n.option==1 and "NextSelectionRight" or "NextSelectionLeft"]=nodes[i+parity].hit
		n.hit.NextSelectionUp=nodes[i+2] and nodes[i+2].hit or (n.option==1 and prev or nextHero)
		n.hit.NextSelectionDown=nodes[i-2] and nodes[i-2].hit or (n.option==2 and hasChoice and reset or back)
	end
	prev.NextSelectionDown=nodes[#nodes-1].hit
	nextHero.NextSelectionDown=nodes[#nodes].hit
	back.NextSelectionUp=nodes[1].hit
	reset.NextSelectionUp=nodes[2].hit
	listen(Input.InputBegan,function(input,processed)
		if not sky or not sky.Visible or Input:GetFocusedTextBox() then return end
		local code=input.KeyCode
		if code==Enum.KeyCode.ButtonB or (not processed and code==Enum.KeyCode.Backspace) then leave()
		elseif code==Enum.KeyCode.ButtonL1 then cycle(-1)
		elseif code==Enum.KeyCode.ButtonR1 then cycle(1) end
	end)

	-- The tree stretches between the banks, while individual carvings retain
	-- their own aspect ratio. Touch targets stay on a stable plane.
	local span,center,diameter,focus,focusSize
	local inView=false
	local function arrangeNotes(mid,start,w,height,small)
		local point=math.min(height/236,1.22)
		move(prefix,mid,start+12*point,w,22*point)
		move(title,mid,start+50*point,w,46*point)
		move(effect,mid,start+107*point,w,52*point)
		move(condition,mid,start+165*point,w,45*point)
		move(progress,mid,start+211*point,w,23*point)
		title.UITextSizeConstraint.MaxTextSize=small and 21 or 29
		effect.UITextSizeConstraint.MaxTextSize=small and 16 or 21
		condition.UITextSizeConstraint.MaxTextSize=small and 14 or 17
	end
	fit=function()
		if not sky then return end
		local size=sky.AbsoluteSize
		local w,y=size.X,size.Y
		if w<1 or y<1 then return end
		local upright=w/y<D.Narrow
		local compact=y<510 or w<625
		local roof=clamp(y*.122,D.MinHeader,D.Header)
		local floor=clamp(y*.109,D.MinFooter,D.Footer)
		local left=clamp(w*.037,10,52)
		local reach=min(w*(1-D.SideMargin*2),(y-roof-floor)*D.MaxBoughWidth)
		span=xy(reach/D.Width,(y-roof-floor)/D.Height)
		center=xy(w*.5,roof+(y-roof-floor)*.5)
		diameter=min(min(span.X,span.Y)*1.685,D.HitMax)
		local hit=clamp(diameter,D.HitMin,D.HitMax)
		local pad=if w<525 then 12 else 0
		local navWidth=clamp(w*.36,144,332)
		local dx=max(w*.5,if not upright and w<720 then 146+navWidth*.5 else w*.5)
		local line=roof*.48+pad
		local topSize=if compact then 17 else 25
		hero.UITextSizeConstraint.MaxTextSize=topSize
		move(hero,dx,line-7,navWidth,topSize+4)
		move(origin,dx,line+topSize*.6,navWidth+10,compact and 15 or 18)
		move(prev,dx-navWidth*.5-21,line,44,44)
		move(nextHero,dx+navWidth*.5+21,line,44,44)
		local near,wide=clamp(w*.19,90,142),clamp(w*.4,154,266)
		local foot=y-floor*.54
		move(back.Parent,left+near*.5,foot,near,44)
		move(reset.Parent,w-left-wide*.5,foot,wide,44)
		move(count,if w<570 then w-left-42 else w*.5,foot,70,23)
		count.Visible=not (w<700 and hasChoice)
		for _,n in nodes do
			local position=xy(n.seat.X*span.X,-n.seat.Y*span.Y)
			n.place=position
			local point=center+position
			-- A stable hit area avoids hover loops as the object approaches.
			move(n.hit,point.X,point.Y,hit,hit)
			local width=clamp(diameter*.61,25,48)
			local height=clamp(diameter*.27,13,22)
			n.markOffset=xy(-n.sign*diameter*.513,diameter*.293)
			n.label.Size=offset(width,height)
		end
		local xNotes=w*.5
		local both=confirm.Parent.Visible
		local btnWidth=clamp(w*.275,123,202)
		local yAction=foot
		if confirming then
			arrangeNotes(xNotes,center.Y-min(163,y*.36),min(468,w-left*2),min(274,y*.62),compact)
		elseif upright then
			focus=xy(w*.5,y*.27)-center
			focusSize=min(D.FocusSize,y*.292,w*.49)
			arrangeNotes(xNotes,y*.456,w-left*2,min(y*.386,274),compact)
		else
			local bothWide=min(w*.846,987)
			xNotes=w*.5+bothWide*.213
			focus=xy(w*.5-bothWide*.257,y*.49)-center
			focusSize=min(D.FocusSize,y*.56,bothWide*.365)
			local ht=clamp(y*.533,186,280)
			local availableWidth=bothWide*.542
			arrangeNotes(xNotes,y*.48-ht*.56,availableWidth,ht,compact)
			yAction=min(y-29,y*.5+ht*.617)
			btnWidth=math.min(availableWidth*.46,188)
		end
		local gap=both and btnWidth*.5+6 or 0
		move(close.Parent,xNotes-gap,yAction,btnWidth,44)
		move(confirm.Parent,xNotes+gap,yAction,btnWidth,44)
	end
	listen(sky:GetPropertyChangedSignal("AbsoluteSize"),fit)
	fit()
	local deferred=0
	local function animation(dt)
		if not sky or not sky.Parent then return end
		if not body.Visible or not content.Visible or not gui.Enabled then
			inView=false
			sky.Visible=false
			if rig then rig.parts:Destroy() rig=nil end
			return
		end
		if not span then fit() if not span then return end end
		local cam=workspace.CurrentCamera
		if not cam or cam.ViewportSize.Y<1 then return end
		if not inView then
			inView=true
			sky.Visible=true
			if inSky and workspace:GetAttribute("InsideCrown") then rig=Relics.open(nodes) end
			if h.focus then
				task.defer(function()
					if not sky then return end
					local item=sky:FindFirstChild(h.focus,true)
					Gui.SelectedObject=(item and item:IsA("GuiButton") and item.Selectable and item) or nodes[1].hit
				end)
			end
		elseif not rig and inSky and workspace:GetAttribute("InsideCrown") then
			rig=Relics.open(nodes)
		end
		deferred+=dt
		if deferred<D.Frame*.8 then return end
		dt=math.min(deferred,.075)
		deferred=0
		local still=Gui.ReducedMotionEnabled
		clock+=dt
		local now=still and 0 or clock
		local active=inspected or confirming
		if still then spring=active and 1 or 0
		elseif active then spring=min(1,spring+dt/D.InspectTime)
		else spring=max(0,spring-dt/D.ExitTime) end
		local attention=ease(spring)
		if active and spring==1 and confirm.Parent.Visible and not confirm.Interactable then available(confirm,true) end
		local a=if still then 1 else ease(clock/D.Reveal)
		local mix=if still then 1 else 1-math.exp(-dt*D.Speed)
		for i,n in nodes do
			local u=if still then 1 else ease((clock-D.Stagger*(n.tier-1))/D.Reveal)
			local heated=n==target and not active
			n.intensity+=((heated and 1 or 0)-n.intensity)*mix
			if math.abs(n.intensity-(heated and 1 or 0))<.001 then n.intensity=heated and 1 or 0 end
			local pulse=n.intensity
			local phase=n.phase+now*.937
			local wind=if still then Vector2.zero else xy(sin(phase*.82)*D.Sway,cos(phase)*D.Drift)*diameter
			local displacement=n.place+wind+xy(0,(1-u)*diameter*.27-diameter*D.HoverLift*pulse)
			n.socket=displacement
			n.tint=n.base:Lerp(D.Bright,pulse)
			n.alpha=u
			n.pitch=if still then 0 else .058*sin(phase*1.16)
			n.yaw=if still then 0 else -.132*n.sign+.13*sin(phase*.64)
			n.roll=if still then 0 else .043*sin(phase+.46)
			n.diameter=diameter
			n.zoom=(.7+u*.3)*(1+pulse*(D.Approach-1))
			if n==inspected then
				n.emphasis=true
			elseif active then
				n.emphasis=false
			end
			if n.emphasis and attention>0 then
				n.relative=displacement:Lerp(focus,attention)
				local zoom=focusSize/diameter
				n.zoom+=(zoom-n.zoom)*attention
				n.pitch*=1-attention
				n.yaw=n.yaw*(1-attention)+(still and 0 or .107*sin(1.358*now))*attention
				n.roll=n.roll*(1-attention)-.22*sin(pi*attention)
				n.tint=n.tint:Lerp(D.Bright,attention)
			else
				n.relative=displacement*(1+attention*.135)
				n.alpha*=1-attention
			end
			if not rig then
				n.hit.TextSize=math.max(19,math.floor(diameter*.43))
				n.hit.TextTransparency=1-n.alpha
			end
			if n.label.Visible then
				local labelCenter=center+n.relative+n.markOffset*n.zoom
				n.label.Position=offset(round(labelCenter.X),round(labelCenter.Y))
				n.label.TextColor3=(n.selected and D.Gold or D.Dusk):Lerp(D.Silver,pulse)
				n.label.TextTransparency=1-u*(1-attention)
				n.label.TextStrokeTransparency=1-.76*u*(1-attention)
			end
		end
		if rig then
			local inset=Gui:GetGuiInset()
			rig.project(cam,cam.ViewportSize,sky.AbsolutePosition+inset+center,span,a,attention)
		end
	end
	listen(Run.RenderStepped,animation)
end
return create
