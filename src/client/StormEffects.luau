-- В сцене и в превью используются одни и те же объёмные дуги.
local Run=game:GetService("RunService")
local Gui=game:GetService("GuiService")
local D=require(script.Parent:WaitForChild("StormEffectData"))
local V=Vector3.new
local up=Vector3.yAxis
local tau=2*math.pi
local Storm={}
local charges=setmetatable({},{__mode="k"})

local function noop() end
local function animate(parent,root,name,life,age,build,onEnd)
	local t=math.max(age or 0,0)
	if not root or not root.Parent or t>=life then
		if onEnd then onEnd() end
		return noop
	end
	local folder=Instance.new("Folder")
	folder.Name=name
	local reduced=Gui.ReducedMotionEnabled
	local draw=build(folder,reduced)
	local loop
	local function stop()
		if not loop then return end
		loop:Disconnect()
		loop=nil
		folder:Destroy()
		if onEnd then onEnd() end
	end
	local function step(dt)
		t+=dt
		if not folder.Parent or not root:IsDescendantOf(parent) or t>=life then stop() return end
		draw(t,t/life)
	end
	-- Первое положение задаём до добавления в сцену, чтобы камера не видела детали в начале координат.
	draw(t,t/life)
	loop=Run.RenderStepped:Connect(step)
	-- В миниатюре короткий эффект выводим рядом с WorldModel, в той же 3D-камере.
	-- При добавлении внутрь мира часть повторов пропускала кадры разряда.
	local view=parent:IsA("WorldModel") and parent.Parent
	folder.Parent=view and view:IsA("ViewportFrame") and view or parent
	return stop
end

local function strand(folder,count,color)
	local parts=table.create(count)
	for i=1,count do
		local p=Instance.new("Part")
		p.Name="Arc"
		p.Anchored=true
		p.CanCollide,p.CanTouch,p.CanQuery,p.CastShadow=false,false,false,false
		p.Material=Enum.Material.Neon
		p.Color=color
		p.Transparency=1
		p.Parent=folder
		parts[i]=p
	end
	return function(i,a,b,width,alpha)
		local p=parts[i]
		local len=(b-a).Magnitude
		if len<.005 or width<.006 or alpha<.01 then p.Transparency=1 return end
		p.CFrame=CFrame.lookAt((a+b)*.5,b)
		p.Size=V(width,width,len+width*.41)
		p.Transparency=1-math.min(1,alpha)
	end
end

local function ring(r,a,h)
	return V(math.cos(a)*r,h,math.sin(a)*r)
end

-- Заряд поднимается с пола двумя встречными дугами, оставляя лицо открытым.
function Storm.charge(parent,root,age,life,onEnd)
	return animate(parent,root,"StormCharge",life or math.huge,age,function(folder)
		local n=D.ArcSteps
		local bars={strand(folder,n,D.Edge),strand(folder,n,D.Spark)}
		local stillAt
		return function(t)
			-- A charge may outlive a settings change. Skip only drawing, never the life clock.
			local still=Gui.ReducedMotionEnabled
			local position=root.Position
			if still and position==stillAt then return end
			stillAt=still and position or nil
			local turn=still and 0 or t*D.ChargeRate
			local r=still and D.ChargeRadius or D.ChargeRadius*(1+math.max(0,1-t/.27)*.35)
			for j,bar in bars do
				local last
				for i=0,n do
					local u=i/n
					local a=j*math.pi+turn+u*2.35
					local h=D.ChargeHeight+u*u*1.72+.21*math.sin(3*a)
					local p=position+ring(r+.13*math.cos(5*a),a,h)
					if last then bar(i,last,p,.047+.093*u,.43+.45*u) end
					last=p
				end
			end
		end
	end,onEnd)
end

function Storm.syncCharge(parent,model,active)
	local old=charges[model]
	if old and (not active or old.root~=model.PrimaryPart or old.parent~=parent) then
		old.stop()
		charges[model]=nil
	end
	if active and not charges[model] and model.PrimaryPart then
		local root=model.PrimaryPart
		if not root:IsDescendantOf(parent) then return end
		local entry={root=root,parent=parent,stop=noop}
		charges[model]=entry
		entry.stop=Storm.charge(parent,root,nil,nil,function()
			-- Streaming or a removed folder can stop the loop before the next snapshot.
			if charges[model]==entry then charges[model]=nil end
		end)
	end
end

-- Два слоя одной жилы и короткое ответвление. Последняя точка всегда совпадает с целью.
local function bolt(folder,style,index,still)
	local n=D.VolleySteps
	local core=strand(folder,n,D.Core)
	local edge=not still and strand(folder,n,D.Edge)
	local fork=not still and strand(folder,D.ForkSteps,D.Spark)
	local seed=index*13.7
	return function(a,b,phase,alpha)
		local delta=b-a
		local cross=delta:Cross(up)
		local side=if cross.Magnitude<.01 then Vector3.xAxis else cross.Unit
		local last=a
		for i=1,n do
			local u=i/n
			local envelope=math.sin(math.pi*u)
			local noise=math.noise(seed,i*.74,phase)
			local k=style.Bend*envelope
			local p=a+delta*u+up*k*(.51+noise)+side*k*math.noise(i*.62,phase,seed)
			local w=style.Width*(1-.35*u)
			core(i,last,p,w,alpha)
			if edge then edge(i,last,p,w*2.36,alpha*.3) end
			if fork and i==math.floor(n*.5) then
				local tip=p
				for j=1,D.ForkSteps do
					local s=j/D.ForkSteps
					local f=p+delta*(s*.21)+side*(s*style.Bend)+up*(math.noise(j,phase,seed)-s*1.56)
					fork(j,tip,f,w*(1-.74*s),alpha*(1-.65*s))
					tip=f
				end
			end
			last=p
		end
	end
end

function Storm.impact(parent,source,target,kind,age,index)
	local style=D[kind]
	local rank=index or 1
	local anchor=source.Position
	return animate(parent,target,"Storm"..kind,style.Life,age,function(folder,still)
		local count=still and 1 or style.Count
		local bolts={}
		for j=1,count do bolts[j]=bolt(folder,style,j+rank*3,still) end
		local sparks=strand(folder,6,D.Spark)
		local cut=kind=="Strike" and strand(folder,D.ArcSteps,D.Core)
		return function(t,u)
			local center=target.Position
			local origin=source.Parent and source.Position or anchor
			local phase=still and 0 or math.floor(t*D.Refresh)*.37
			local alpha=math.min(1,(1-u)*1.48)*(1-D.Flicker*math.sin(phase*7)^2)
			for j,draw in bolts do
				local a=origin+up*(kind=="DamageAll" and 2.45 or .85)
				if kind=="Tempest" then
					a=center+V((j==1 and -1 or 1)*2.1,6.6-j*.66,rank%2-.5)
				end
				draw(a,center+up*.16,phase,alpha)
			end
			local q=still and .42 or 1-(1-u)^3
			for i=1,6 do
				local a=i*tau/6+rank*.57
				local dir=V(math.cos(a),math.sin(a),.13)
				local base=center+dir*(.34+style.Flare*q)
				sparks(i,base,base+dir*(.82-.7*q),.12*(1-u),alpha)
			end
			if cut then
				local prev
				for i=0,D.ArcSteps do
					local f=i/D.ArcSteps
					local x=(f-.5)*5.5
					local p=center+V(x,x*.78+(q-.5)*.8,1.5-2*x*x/8)
					if prev then cut(i,prev,p,.2*math.sin(f*math.pi),alpha) end
					prev=p
				end
			end
		end
	end)
end

-- Сходящиеся спирали сменяются фронтом ветра. Финальный разряд создаёт только событие попадания.
function Storm.tempest(parent,root,duration,age,onEnd)
	local data=D.Wind
	return animate(parent,root,"StormWind",duration+data.Duration,age,function(folder,still)
		local arcs={}
		for j=1,data.Arcs do arcs[j]=strand(folder,data.Steps,({D.Fringe,D.Edge,D.Core})[j]) end
		return function(t)
			local p=math.min(t/duration,1)
			local release=math.clamp((p-data.Sweep)/(1-data.Sweep),0,1)
			local opacity=math.min(1,p*6,1-(t-duration)/data.Duration)
			local pivot=root.CFrame
			local turn=still and 0 or p*tau*1.24
			for j,line in arcs do
				local last
				for i=0,data.Steps do
					local u=i/data.Steps
					local a=turn+j*tau/data.Arcs+u*2.71
					local r=data.Radius*(.92+.19*math.cos(u*math.pi)+.22*release)
					local h=-2.56+u*data.Rise+math.sin(p*math.pi)*.79
					local v=ring(r,a,h)
					local fan=V((u-.5)*7.5,(j-2)*.7+(u-.5)*3.5,-1.7-2.2*math.sin(u*math.pi))
					local pos=pivot:PointToWorldSpace(v:Lerp(fan,release))
					if last then line(i,last,pos,data.Width*(.2+math.sin(u*math.pi)),opacity*(.55+.42*u)) end
					last=pos
				end
			end
		end
	end,onEnd)
end
return Storm