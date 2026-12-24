-- An independent surface current inside each water button. One update loop (UiKit),
-- three immutable sprite sheets, no allocation of GuiObjects on pointer movement.
local Gui=game:GetService("GuiService")
local enc=game:GetService("EncodingService")
local assets=game:GetService("AssetService")
local Skin=require(script.Parent:WaitForChild("LiquidSkin"))
local Tide=require(script.Parent:WaitForChild("GlassTide"))
local D=require(script.Parent:WaitForChild("LiquidMotifData"))
local forge=require(script.Parent:WaitForChild("FoundrySceneData")).Ash
local Resin=require(script.Parent:WaitForChild("ResinInterior"))
local Ice=require(script.Parent:WaitForChild("IceInside"))
local M={}
local sheets={}
local function bake(name,h)
	local pixels=enc:DecompressBuffer(enc:Base64Decode(buffer.fromstring(require(script.Parent:WaitForChild(name)))),Enum.CompressionAlgorithm.Zstd)
	local dims=Vector2.new(512,h)
	assert(buffer.len(pixels)==512*h*4,"atlas dimensions")
	local img=assert(assets:CreateEditableImage({Size=dims}))
	img:WritePixelsBuffer(Vector2.zero,dims,pixels)
	return {image=img,ref=Content.fromObject(img)}
end
local function sheet(isAsh)
	local name=isAsh=="Current" and "LiquidCurrentData" or isAsh and "FoundryAshData" or "LiquidGardenData"
	local cached=sheets[name]
	if cached==nil then
		local ok,img=pcall(bake,name,isAsh==true and 256 or 320)
		cached=ok and img or false
		sheets[name]=cached
	end
	return cached
end
local function tile(p,isAsh,index)
	local texture=sheet(isAsh)
	if not texture then
		p.Image="rbxasset://textures/particles/smoke_main.dds"
		return false
	end
	p.ImageContent=texture.ref
	local x,y,w
	if isAsh=="Current" then
		if index<8 then x,y,w=index%2,math.floor(index/2),256 else x,y,w=index-8,4,64 end
	elseif isAsh then
		if index<6 then x,y,w=index%2,math.floor(index/2),256 else x,y,w=index-6,3,64 end
	elseif index>=24 then
		x,y,w=index%2,3+math.floor((index-24)/2),256
	else
		x,y,w=index%8,math.floor(index/8),64
	end
	p.ImageRectSize=Vector2.new(w,64)
	p.ImageRectOffset=Vector2.new(x*w,y*64)
	return true
end
local function image(state,name,ash,cell,color)
	local p=Instance.new("ImageLabel")
	p.Name=name
	p.AnchorPoint=Vector2.one*.5
	p.BackgroundTransparency=1
	p.BorderSizePixel=0
	p.ImageTransparency=1
	p.ImageColor3=color or D.White
	p.Active=false
	p.Selectable=false
	p.ZIndex=state.z
	tile(p,ash,cell)
	p.Parent=state.edge
	table.insert(state.images,p)
	return p
end
local function build(entry,theme,small,thin,size)
	local edge=entry.edge
	local basin=edge:FindFirstChild("Suspension")
	if not basin then
		basin=Instance.new("Frame")
		basin.Name="Suspension"
		basin.BackgroundTransparency=1
		basin.Active=false
		basin.Selectable=false
		basin.AnchorPoint=Vector2.one*.5
		basin.Position=UDim2.fromScale(.5,.5)
		basin.Size=UDim2.fromScale(1,1)
		basin.Parent=edge
		Skin.fit(edge,entry.texture)
	end
	basin.ZIndex=edge.ZIndex
	local old=entry.motif
	if old then
		for _,p in old.images do p:Destroy() end
	end
	local random=Random.new(entry.phase*1879+1349)
	local function range(a,b) return random:NextNumber(a,b) end
	local t=D.Themes[theme]
	local s={images={},edge=basin,z=edge.ZIndex,theme=theme,small=small,thin=thin,clouds={},leaves={},
		phase=range(0,6.28),warm=0,push=0,x=.5,y=.5,vx=0,vy=0}
	entry.motif=s
	s.hero=entry.button:GetAttribute("HeroGlass")
	if s.hero then
		Ice.mount(s,entry.button,random,size)
		return s
	end
	if theme=="Grove" and Resin.mount(s,entry.button) then return s end
	local ash=theme=="Ash"
	local start=entry.phase%4
	local channel=entry.button:GetAttribute("FlowChannel")
	if channel and entry.texture then
		s.channel=channel
		s.dye=Tide.mount(channel,basin,entry.texture,s.z)
		s.dye.Visible=false
		table.insert(s.images,s.dye)
	end
	local function layer(name,sheetType,cell,tint,x,w,h,alpha,weight)
		local p=image(s,name,sheetType,cell,tint)
		p.Size=UDim2.fromScale(w,h)
		table.insert(s.clouds,{p=p,x=x,alpha=alpha,seed=range(0,6.28),rate=range(.27,.53),weight=weight})
	end
	if ash then
		-- Cinders and ash belong to the foundry alone.
		local n=thin and 1 or small and 3 or 4
		for j=1,n do
			local x=j==1 and .5 or j==2 and .29 or j==3 and .71 or .49
			local shade=j==1 and D.NearBlack or j==3 and t.second or t.wash
			layer("UnderGlass",true,(start+j)%4,shade,x,j==1 and .81 or j==4 and .49 or .43,
				thin and .53 or .675,(j==1 and .82 or .53)*(small and .73 or 1),j==1 and .49 or 1)
		end
		if not thin then
			for j=1,small and 1 or 2 do
				layer("SuspendedSoot",true,4+(start+j)%2,j==1 and forge.Dust or forge.Cool,.50,.78,
					j==1 and .65 or .54, .81,1)
			end
		end
	else
		local mat=D.Meadow[theme]
		local tint=theme=="Dragon" and Color3.fromRGB(228,118,69)
			or theme=="Grove" and Color3.fromRGB(232,202,150) or D.White
		local alpha=theme=="Grove" and .18 or theme=="Blood" and .51 or theme=="Vellum" and .33 or .4
		layer(t.name.."Current",mat<8 and "Current" or false,mat,tint,.5,.87,thin and .53 or .64,alpha,.6)
		if theme=="Grove" and not thin then
			layer("GrowthRings",false,24+(start%2),nil,.48,.8,.55,.18,.84)
		elseif theme=="Blood" and not thin then
			layer("Capillary",false,27,nil,.51,.73,.68,.33,1)
		elseif theme=="Sakura" and not thin then
			layer("PetalRipple","Current",3,nil,.41,.62,.56,.52,.73)
		end
	end
	if thin or not sheet(ash) then return s end
	local icon=entry.button:GetAttribute("MenuSymbol")~=nil
	s.safeStart=icon and .239 or .092
	local natural=theme=="Sakura" or theme=="Grove"
	local count=theme=="Blood" and 0 or natural and (small and D.SmallLeaves or D.LeafCount) or ash and (small and forge.Small or forge.Count)
		or (theme=="Crown" or theme=="Portal" or theme=="Vellum") and 2 or theme=="Surf" and 0 or small and 2 or 4
	for j=1,count do
		local id=ash and random:NextInteger(6,13) or t.cell+random:NextInteger(0,3)
		local p=image(s,t.name,ash,id,ash and (j==1 and forge.Umber or j%2==0 and forge.Dust or forge.Cool) or nil)
		local x=ash and range(.135,.865) or (j%2==0 and (j==2 and .88 or .768) or (icon and .253 or .124)+(j==1 and 0 or .107))
		local r=ash and range(3.35,6.9) or (j<=2 and range(.27,.35) or range(.15,.23))
		local alpha=t.glow*range(.75,1)
		if ash and x>.22 and x<.78 then alpha*=.55 end
		if natural then
			x=(j%2==0) and range(.732,.896) or range(icon and .249 or .096,icon and .332 or .277)
			if j==5 or j==6 or j>9 then x=range(.31,.67) end
			r=range(D.MinLeaf,D.MaxLeaf)
			if j<=2 then r*=1.14 end
			alpha=math.min(1,alpha*1.25)
		end
		if theme=="Crown" then
			r=.43 x=j==1 and (icon and .263 or .10) or .90
			if j==2 then tile(p,"Current",14+start%2) end
		elseif theme=="Portal" then
			tile(p,"Current",j==1 and 12 or 10+start%2)
		elseif theme=="Sakura" and j==2 and not small then
			tile(p,"Current",8+start%2)
			r=.229
		elseif theme=="Vellum" then
			p.ImageColor3=Color3.fromRGB(255,175,93)
		elseif theme=="Dragon" then
			p.ImageColor3=Color3.fromRGB(238,117,43)
		end
		table.insert(s.leaves,{p=p,x=x,r=r,phase=range(0,1),tilt=range(-49,49),swing=range(0,6.28),
			rate=(ash and forge.Speed or D.Drift)*range(.68,1.31),alpha=alpha})
	end
	return s
end
local last,clock=0,0
local cursor,still,theme,dt,blood,now,fog
function M.begin(time,pointer,inset)
	if time-last<D.Step then return false end
	dt=math.min(.1,time-last)
	last=time
	clock+=dt
	still=Gui.ReducedMotionEnabled
	now=still and 0 or clock
	cursor=pointer and pointer-inset or nil
	fog=workspace:GetAttribute("ValleyVeil") or 0
	blood=workspace:GetAttribute("EclipseTint") or 0
	theme=workspace:GetAttribute("InsideStar") and "Ore" or workspace:GetAttribute("InsideCrown") and "Crown"
		or workspace:GetAttribute("InsideHall") and "Grove" or blood>=.5 and "Blood" or "Sakura"
	return true
end
local function react(s,b,size)
	local d=cursor and cursor-b.AbsolutePosition
	local active=false
	if d and not still then
		local dx=math.max(-d.X,0,d.X-size.X)
		local dy=math.max(-d.Y,0,d.Y-size.Y)
		active=dx*dx+dy*dy<D.Near*D.Near
	end
	local f=1-math.exp(-dt*(active and D.Rise or D.Settle))
	local x,y=.5,.5
	if active then
		x=math.clamp(d.X/size.X,0,1)
		y=math.clamp(d.Y/size.Y,0,1)
	end
	local hot=b:GetAttribute("LiquidHover") or Gui.SelectedObject==b
	s.warm+=((hot and 1 or 0)-s.warm)*f
	s.push+=((active and 1 or 0)-s.push)*f
	s.vx+=(math.clamp((x-s.x)*4,-1,1)-s.vx)*f
	s.vy+=(math.clamp((y-s.y)*2,-1,1)-s.vy)*f
	s.x+=(x-s.x)*f
	s.y+=(y-s.y)*f
	if still then s.push=0 s.warm=0 end
end
-- Curl about the finger of water pulled by the pointer. The two sides separate
-- and the suspended fine grains trail in its wake. Never move the hit target.
local function bend(s,x,y,size,weight)
	local h=s.middle+(x<.5 and s.left-s.middle or s.right-s.middle)*math.min(1,math.abs(x-.5)/.35)
	y+=h+.54*s.dy*weight
	x+=s.dx*weight
	y+=s.tilt*(x-.5)*weight
	local dx,dy=(x-s.x)*size.X,(y-s.y)*size.Y
	local spread=math.max(28,size.X*.285)
	local q=1/(1+(dx*dx+dy*dy*2.7)/(spread*spread))
	local gain=weight*s.push*q
	local px=(D.Push*(dx+dy*.39)/math.max(18,math.abs(dx)+math.abs(dy)*.38)+D.Shear*s.vx)*gain
	local py=(math.clamp(dy*.22-dx*.044,-5.7,5.7)+s.vy*3.1)*gain
	return x+px/size.X,y+py/size.Y
end
local function bloodfall(s,intensity)
	if not s.dye then return end
	s.dye.Visible=intensity>.001
	s.dye.ImageTransparency=1-intensity*(s.channel>6 and .59 or .97)
end

local function drift(s,size,opacity)
	local swaying=math.sin(.51*now+s.phase)
	for _,layer in s.clouds do
		local a=now*layer.rate+layer.seed
		local x=layer.x+.031*math.sin(a)+.012*swaying
		local y=.52+.061*math.cos(a*.81)-.025*s.warm
		x,y=bend(s,x,y,size,layer.weight)
		local lim=layer.p.Size.X.Scale*.5+.02
		layer.p.Position=UDim2.fromScale(math.clamp(x,lim,1-lim),math.clamp(y,.4,.6))
		layer.p.ImageTransparency=1-opacity*layer.alpha*(.86+.13*math.cos(a*1.6)+.17*s.warm)
	end
	if s.mist then
		for i,p in s.mist do
			local a=now*(.22+i*.045)+s.phase
			local x,y=bend(s,(i==1 and .33 or .67)+.045*math.cos(a),.51+.061*math.sin(a),size,1.14)
			p.Position=UDim2.fromScale(math.clamp(x,.302,.698),math.clamp(y,.39,.61))
			p.ImageTransparency=1-.5*s.fog*(.78+.22*math.sin(a*.82))
		end
	end
	local ash=s.theme=="Ash"
	local star=s.theme=="Crown" or s.theme=="Portal"
	local maxD=math.min(size.Y,size.X*.24,64)
	for j,f in s.leaves do
		local t=(f.phase+now*f.rate)%1
		local a=t*math.pi*2+f.swing
		local x=f.x+.022*math.sin(a)+.026*swaying
		local y=.51+.169*math.cos(a)*math.sin(f.swing+.73)+.057*math.sin(.49*now+f.swing)
		local alpha=f.alpha*opacity
		local h,w=maxD*f.r,maxD*f.r
		local angle=f.tilt+27*math.cos(a)
		if ash then
			w,h=f.r,f.r
			x+=.018*swaying
			y=.54+(.5-t)*.39+.061*math.sin(a*1.39)
			alpha*=math.sin(t*math.pi)
		elseif star then
			x=f.x+.011*math.cos(a)
			w=math.min(w*1.46,size.X*.12)
			h=w
			angle=s.theme=="Portal" and j==2 and (now*11+s.phase*57)%360 or 12*math.sin(a)
			alpha*=.77+.22*math.sin(a)
		else
			angle+=j%2==1 and -32 or 48
			w*=.67+.33*math.abs(math.cos(a*.5))
			y+=(j>2 and -.12 or .094)*math.sin(f.swing+now*.36)
			if s.theme=="Grove" then h*=1.22 end
			if s.theme=="Grove" or s.theme=="Sakura" then
				x+=.034*math.cos(a*1.24)
				if s.dye and (s.intensity or 0)>.03 then
					local skin=Tide.level(s.channel,x)
					local float=math.clamp(skin+.095*math.sin(1.6*a),.255,.784)
					y+=(float-y)*s.intensity*.84
					angle+=s.intensity*14*math.cos(a*1.33)
				end
			end
		end
		x,y=bend(s,x,y,size,.76)
		f.p.Size=UDim2.fromOffset(w,h)
		f.p.Position=UDim2.fromScale(math.clamp(x,s.safeStart,.908),math.clamp(y,.25,.75))
		f.p.Rotation=angle+s.vx*s.push*15
		if not ash and x>.31 and x<.72 then alpha*=.38 end
		f.p.ImageTransparency=1-math.min(1,alpha*(.94+.16*s.warm))
	end
end
function M.draw(entry,size,tick,color)
	local b=entry.button
	local s=entry.motif
	if not tick or size.X<1 or size.Y<1 then return s and s.tint and color:Lerp(s.tint,s.weight) or color end
	local fixed=b:GetAttribute("GlassTheme")
	local use=fixed or theme
	local lobby=false
	if not fixed then
		local gui=b:FindFirstAncestorWhichIsA("ScreenGui")
		if gui and gui.Name~="Lobby" then use="Surf"
		else
			lobby=true
			if use=="Sakura" or (use=="Blood" and b:GetAttribute("FlowChannel")) then use=D.MenuMap[b:GetAttribute("MenuSymbol")] or b:GetAttribute("DayTheme") or "Sakura" end
		end
	end
	local small=size.Y<34 or size.X<144 or b:GetAttribute("GlassSmall")==true
	local thin=size.X<76 or size.Y<22
	if not s or s.theme~=use or s.small~=small or s.thin~=thin or s.hero~=b:GetAttribute("HeroGlass") then
		s=build(entry,use,small,thin,size)
	elseif s.z~=entry.edge.ZIndex then
		s.z=entry.edge.ZIndex
		s.edge.ZIndex=s.z
		for _,p in s.images do p.ZIndex=s.z end
	end
	local opacity=(entry.notice and .65 or 1)
	local outside=lobby and (theme=="Blood" or theme=="Sakura")
	local intensity=outside and blood or 0
	if outside then opacity*=s.dye and (1-.88*intensity) or math.abs(1-2*intensity) end
	if s.dye then
		if intensity>0 then Skin.bind(s.channel,entry.texture) end
		if s.intensity~=intensity then
			s.intensity=intensity
			s.rest=false
			local shade=Color3.fromRGB(109,28,47)
			for _,l in s.clouds do
				l.base=l.base or l.p.ImageColor3
				l.p.ImageColor3=l.base:Lerp(shade,intensity)
			end
			for _,f in s.leaves do
				f.base=f.base or f.p.ImageColor3
				f.p.ImageColor3=f.base:Lerp(shade,intensity)
			end
		end
	end
	if b:GetAttribute("CrimsonInk")~=(intensity>=.5) then b:SetAttribute("CrimsonInk",intensity>=.5) end
	local bank=outside and fog*(1-.38*intensity) or 0
	if bank>.015 and not s.thin and not s.mist then
		s.mist={}
		for i=1,2 do
			local p=image(s,"WeatherMist","Current",i-1)
			p.Size=UDim2.fromScale(.58,.68)
			s.mist[i]=p
		end
	end
	if s.mist and s.mistDye~=intensity then
		s.mistDye=intensity
		for _,p in s.mist do p.ImageColor3=D.White:Lerp(Color3.fromRGB(137,47,63),intensity) end
	end
	if s.fog~=bank then s.rest=false end
	s.fog=bank
	if not still or not s.rest or s.opacity~=opacity or (s.frazil and s.extent~=size) then
		s.extent=size
		s.rest=still
		s.opacity=opacity
		react(s,b,size)
		local l,c,r=Skin.surface(entry.texture)
		s.left,s.middle,s.right=l,c,r
		-- Transport the contents with the meniscus. Only the residual velocity
		-- lags behind after a change of direction, like water in a shaken globe.
		local origin=entry.edge.AbsolutePosition
		local delta=(origin-(s.origin or origin))/size
		s.origin=origin
		local accel=math.clamp(s.vx-(s.prevX or s.vx),-.6,.6)
		local waveChange=c-(s.prevC or c)
		s.prevC,s.prevX=c,s.vx
		local friction=math.exp(-dt*5.2)
		s.surge=math.clamp((s.surge or 0)*friction-accel*.064-delta.X*.41,-.047,.047)
		s.dx=still and 0 or s.surge
		s.dy=still and 0 or math.clamp((s.dy or 0)*friction-waveChange*.45-delta.Y*.19,-.053,.053)
		s.tilt=still and 0 or math.clamp((s.tilt or 0)*friction+accel*.22,-.13,.13)
		if s.hero then
			if s.frazil then s.frazil(now,size,bend,still,dt) end
		elseif s.resin then
			s.resin(now,size,bend,still)
		else
			bloodfall(s,intensity)
			drift(s,size,opacity)
		end
	end
	s.tint=nil
	if s.resin then
		s.tint=s.glaze
		s.weight=.58+s.warm*.17
	elseif intensity>0 then
		s.tint=D.WetRed
		s.weight=intensity*.66
	elseif fixed=="Ash" and b:GetAttribute("ForgeGlass") then
		s.tint=forge.Glass
		s.weight=s.warm*.49
	end
	return s.tint and color:Lerp(s.tint,s.weight) or color
end
return M
