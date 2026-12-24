-- Геральдика Стража. Все элементы строятся один раз и двигаются вместе со своей секцией.
local Run = game:GetService("RunService")
local Gui = game:GetService("GuiService")
local D = require(script.Parent:WaitForChild("WardenSigilData"))
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local tau = math.pi*2
local Warden = {}
local marching = setmetatable({}, {__mode="k"})

local function layer(holder, name)
	local model = Instance.new("Model")
	model.Name = name
	model.WorldPivot = CFrame.identity
	model.Parent = holder
	local parts = {}
	local function block(cf,x,y,z,tint,lit)
		local p = Instance.new("Part")
		p.Name = lit and "Enamel" or "Inlay"
		p.Anchored = true
		p.CanCollide,p.CanQuery,p.CanTouch,p.CastShadow = false,false,false,false
		p.Size = V(x,y,z)
		p.CFrame = cf
		p.Color = tint
		p.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Transparency = 1
		p.Parent = model
		table.insert(parts,p)
	end
	local prev
	local function place(cf, alpha)
		model:PivotTo(cf)
		local transparency = 1-math.clamp(alpha,0,1)
		if prev ~= transparency then
			for _,p in parts do p.Transparency=transparency end
			prev=transparency
		end
	end
	return block,place
end

local function crest(holder)
	local block,place = layer(holder,"Bastion")
	local function diamond(y,z,side,color,lit)
		block(CF(0,y,z)*A(0,0,math.pi/4),side,side,.075,color,lit)
	end
	diamond(-.12,0,1.14,D.Gold,false)
	diamond(-.12,.05,.97,D.Dark)
	block(CF(0,.29,0),1.6,.81,.09,D.Brass)
	block(CF(0,.27,.06),1.39,.7,.07,D.Red)
	block(CF(0,.7,.08),1.63,.085,.12,D.Light,true)
	for _,s in {-1,1} do
		block(CF(.77*s,.29,.08),.09,.86,.09,D.Gold,true)
		for j=0,1 do
			block(CF(.36*s,.15-j*.25,.15)*A(0,0,s*.48),.54,.08,.08,D.Gold,true)
		end
	end
	diamond(.53,.13,.48,D.Light,true)
	diamond(.53,.20,.35,D.Dark)
	diamond(.53,.26,.23,D.Core,true)
	return place
end

local function ward(holder)
	local front=crest(holder)
	local bar,flanks=layer(holder,"BastionWings")
	for _,s in {-1,1} do
		for i=1,3 do
			local cf=A(0,s*(.42+.18*i),0)*CF(0,.35-i*.11,D.Radius)*A(0,0,s*.64)
			bar(cf,.5,.16,.1,D.Brass)
			bar(cf*CF(0,.09,.04),.53,.048,.1,D.Gold,true)
		end
	end
	return function(root,t,opacity,still)
		local u = still and 1 or 1-(1-math.min(1,t/D.Rise))^3
		local y = D.WardHeight-(1-u)*D.WardLift
		local toward=math.sign(root.LookVector.X)
		local frame=CF(root.Position+V(0,y,0))*A(0,toward*D.WardAngle,0)
		front(frame*CF(0,0,D.Radius)*A(-D.WardTilt,0,0),opacity)
		flanks(frame,opacity*u)
	end
end

local function restraint(holder,verdict)
	local bar,ring = layer(holder,"IronSeal")
	local span=D.LockSpan
	for i=1,D.Links do
		local cf=A(0,tau*i/D.Links,0)*CF(0,0,D.LockRadius)
		bar(cf, .72,.13,.13,D.Brass)
		bar(cf*CF(0,.1,0),.64,.045,.15,D.Lock,true)
		if i%2==0 then bar(cf*CF(0,0,.07)*A(0,0,math.pi/4),.24,.24,.14,D.Light,true) end
	end
	local stamp,seal=layer(holder,"CrossedBars")
	for _,s in {-1,1} do
		local axis=A(0,0,s*.72)
		stamp(axis,span,.19,.12,D.Dark)
		stamp(CF(0,0,.08)*axis,span,.10,.08,D.Lock,true)
		for _,j in {-1,1} do
			stamp(axis*CF(j*span*.43,0,.1),.14,.36,.15,D.Gold,true)
		end
	end
	stamp(CF(0,0,.14)*A(0,0,math.pi/4),.42,.42,.13,D.Brass)
	stamp(CF(0,0,.23)*A(0,0,math.pi/4),.24,.24,.06,D.Light,true)
	local chip,blast=layer(holder,"IronWake")
	for i=1,8 do
		local cf=A(0,tau*i/8,0)*CF(0,0,2.1)*A(-.57,0,0)
		chip(cf,.12,verdict and 1.6 or .94,.14,D.Gold,true)
	end
	return function(root,t,opacity,still)
		local k=still and 1 or math.min(t/D.Shock,1)
		local lift=math.sin(math.pi*k)
		local u=still and 1 or 1-(1-math.min(t/D.Rise,1))^3
		local pos=root.Position+V(0,D.LockHeight+D.LockWave*lift,0)
		ring(CF(pos)*A(0,k*.6,0),opacity)
		-- Обе боевые команды и сцена предпросмотра обращены к зрителю по +Z.
		seal(CF(pos+V(0,(1-u)*1.24,D.LockRadius+.08))*A(0,0,(1-u)*.74),opacity)
		blast(CF(root.Position+V(0,D.Floor+lift,0)),(1-k)*opacity)
	end
end

local function march(holder)
	local rows={}
	for row=1,2 do
		local bar,move=layer(holder,"MarchChevron")
		for i=1,D.MarchCount do
			local cf=A(0,tau*i/D.MarchCount,0)*CF(0,0,D.MarchRadius)
			for _,s in {-1,1} do
				bar(cf*CF(.28*s,0,0)*A(0,0,-s*.55),.71,.14,.12,row==1 and D.Gold or D.March,true)
			end
		end
		rows[row]=move
	end
	local stillAt,stillOpacity
	return function(root,t,opacity,still)
		-- Статичная метка следует за бойцом; в превью при этом сохраняем затухание.
		if still and root.Position==stillAt and opacity==stillOpacity then return end
		stillAt=still and root.Position or nil
		stillOpacity=opacity
		for i,move in rows do
			local phase=still and i/3 or (t/D.MarchPeriod+(i-1)/2)%1
			local y=D.Floor+.38+D.MarchHeight*phase
			move(CF(root.Position+V(0,y,0))*A(0,still and 0 or t*.8,0),math.sin(phase*math.pi)*opacity)
		end
	end
end

local function noop() end
local function play(parent,root,kind,age,duration,onEnd)
	local t=math.max(0,age or 0)
	local limit=duration or D.WardTime
	if not root or not root.Parent or t>=limit then
		if onEnd then onEnd() end
		return noop
	end
	local holder=Instance.new("Folder")
	holder.Name=kind
	holder.Parent=parent
	local draw=if kind=="IronWard" then ward(holder) elseif kind=="WarMarch" then march(holder)
		else restraint(holder,kind=="IronVerdict")
	local connection
	local function stop()
		if not connection then return end
		connection:Disconnect()
		connection=nil
		if onEnd then onEnd() end
		holder:Destroy()
	end
	local function step(dt)
		t+=dt
		if t>=limit or not holder.Parent or not root.Parent or not root:IsDescendantOf(parent) then stop() return end
		draw(root.CFrame,t,math.min(1,(limit-t)/D.Fade),Gui.ReducedMotionEnabled)
	end
	connection=Run.RenderStepped:Connect(step)
	step(0)
	return stop
end

function Warden.play(parent,root,kind,age,duration)
	return play(parent,root,kind,age,duration)
end

function Warden.syncMarch(arena,model,charged)
	local old=marching[model]
	if old and (not charged or old.root~=model.PrimaryPart or old.arena~=arena) then
		marching[model]=nil
		old.stop()
	end
	if charged and not marching[model] and model.PrimaryPart then
		local root=model.PrimaryPart
		if not arena or not root:IsDescendantOf(arena) then return end
		local entry={root=root,arena=arena,stop=noop}
		marching[model]=entry
		entry.stop=play(arena,root,"WarMarch",0,math.huge,function()
			-- При выгрузке бойца цикл может завершиться раньше следующего снимка.
			if marching[model]==entry then marching[model]=nil end
		end)
		if marching[model]~=entry then entry.stop() end
	end
end
return Warden