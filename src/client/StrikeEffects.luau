-- Клиент ведёт след до серверного контакта. Отмена не создаёт вспышку.
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local styles = require(game.ReplicatedStorage.Shared.Config).StrikeStyles
local Effects = {}
local active = {}
local V, CF, turn = Vector3.new, CFrame.new, CFrame.Angles
local tau = math.pi*2

local function piece(group, color, size, shape)
	local p = Instance.new("Part")
	p.Size, p.Color, p.Material = size, color, Enum.Material.Neon
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true,false,false,false,false
	p.Shape = shape or Enum.PartType.Block
	p.Parent = group
	return p
end

local function streak(p,a,b,width)
	p.CFrame = CFrame.lookAt((a+b)*.5,b)
	p.Size = V(width,width,math.max(.02,(b-a).Magnitude))
end

local function animate(arena,name,span,age,draw)
	local group=Instance.new("Folder")
	group.Name=name
	group.Parent=arena
	local start=os.clock()-age
	local connection
	local function stop()
		if connection then connection:Disconnect() end
		group:Destroy()
	end
	local update=draw(group)
	local function frame()
		local u=(os.clock()-start)/span
		if not group.Parent or u>=1 or update(math.clamp(u,0,1))==false then stop() end
	end
	connection=RunService.RenderStepped:Connect(frame)
	frame()
	return stop
end

local function flight(group,style,source,target,sign)
	local tint=style.color
	local pale=tint:Lerp(Color3.new(1,1,1),.68)
	local kind=style.kind
	local core=piece(group,pale,Vector3.one*style.size,Enum.PartType.Ball)
	local trail=Instance.new("Trail")
	local function endPoint(y)
		local a=Instance.new("Attachment")
		a.Position=V(0,y,0)
		a.Parent=core
		return a
	end
	trail.Attachment0,trail.Attachment1=endPoint(-style.size*.6),endPoint(style.size*.6)
	trail.Color=ColorSequence.new(pale,tint)
	trail.Transparency=NumberSequence.new(.16,1)
	trail.Lifetime=.13
	trail.FaceCamera=true
	trail.LightEmission=1
	trail.Parent=core
	local parts={}
	for i=1,style.segments do
		local p=piece(group,tint,Vector3.one*.25)
		p.Transparency=.19
		if kind=="Winter" then
			p.Shape=Enum.PartType.Wedge
			p.Transparency=.29
		end
		parts[i]=p
	end
	if kind=="Eclipse" then
		core.Color=Color3.fromRGB(28,6,56)
		core.Material=Enum.Material.SmoothPlastic
	end
	return function(u)
		if not target.Parent then return false end
		local aim=target.Position
		local delta=aim-source
		if delta.Magnitude<.01 then return false end
		local basis=CFrame.lookAt(source,aim)
		local lift=4*u*(1-u)
		local pos=source:Lerp(aim,u)+Vector3.yAxis*(style.arc*lift)
		if kind=="Quake" then
			pos=V(pos.X,aim.Y-2.62+math.max(0,1-u*5)*(source.Y-aim.Y+2.62),pos.Z)
		elseif kind=="Bolt" then
			pos+=basis.RightVector*(math.sin(u*tau*2)*.82*lift*sign)
		end
		local cf=basis.Rotation+pos
		core.CFrame=cf
		local n=#parts
		for i,p in parts do
			local a=tau*i/n
			local k=(i-.5)/n-.5
			if kind=="Winter" then
				local dist=i==1 and 0 or .81
				p.Size=V(.26,.55,i==1 and 2.85 or 1.62)
				p.CFrame=cf*turn(0,0,a+u*3)*CF(0,dist,dist*1.6)*turn(.22*dist,0,.3)
			elseif kind=="Eclipse" then
				p.Size=V(.52,.105,.1)
				p.CFrame=cf*turn(.65,0,u*5)*turn(0,0,a)*CF(0,.94,0)
			elseif kind=="Harvest" or kind=="Quake" then
				local angle=k*2.35
				local size=kind=="Quake" and 2.6 or 2.1
				p.Size=V(size*2.5/n,.18+.14*math.cos(angle),.29+.23*math.cos(angle))
				p.CFrame=cf*turn(kind=="Quake" and .23 or 0,0,kind=="Quake" and 0 or sign*(.38+u*.88))*CF(0,0,size)*turn(0,-angle,0)*CF(0,0,-size)
			elseif kind=="Bolt" then
				local function point(j)
					local t=j/n
					return source:Lerp(pos,t)+basis.UpVector*(j%2==0 and 0 or math.sin(j*3.74+u*6)*.73)
				end
				streak(p,point(i-1),point(i),.085+i*.012)
			elseif kind=="Dusk" then
				local side=i%2==0 and 1 or -1
				local step=math.ceil(i/2)
				local wing=math.sin(u*tau+.4*step)
				p.Size=V(.46,.13,1.3-step*.21)
				p.CFrame=cf*turn(0,0,side*(wing*.72+.2))*CF(side*step*.36,0,step*.24)*turn(0,-side*.5,0)
			end
		end
	end
end

function Effects.handle(arena,fighter,event,previewTarget)
	local hero=fighter:GetAttribute("HeroId")
	local style=styles[hero]
	if not style then return end
	local seq=event.sequence
	local action=event.type
	local pending=active[fighter]
	if pending and pending.seq==seq and (action=="AttackCancelled" or action=="Attack") then
		pending.stop()
		active[fighter]=nil
	end
	if action~="AttackRelease" and action~="Attack" then return end
	local enemy=previewTarget or arena:FindFirstChild("Fighter_"..tostring(event.target))
	local target=enemy and enemy.PrimaryPart
	if not target or not fighter.PrimaryPart then return end
	local age=math.max(0,workspace:GetServerTimeNow()-(event.serverTime or workspace:GetServerTimeNow()))
	local reduced=GuiService.ReducedMotionEnabled
	if action=="AttackRelease" then
		local span=event.flightDuration or 0
		if age>=span then return end
		if pending then pending.stop() end
		local rig=fighter:FindFirstChild("ImportedHeroRig")
		local socket=rig and (rig:FindFirstChild(style.socket,true) or rig:FindFirstChild("RightHand"))
		local source=(socket or fighter.PrimaryPart).Position
		local token={seq=seq}
		active[fighter]=token
		token.stop=animate(arena,style.kind.."Flight",span,age,function(group)
			group.Destroying:Once(function() if active[fighter]==token then active[fighter]=nil end end)
			if reduced then
				local dot=piece(group,style.color,Vector3.one*.65,Enum.PartType.Ball)
				return function(u) dot.Position=source:Lerp(target.Position,u) end
			end
			return flight(group,style,source,target,(seq or 0)%2==0 and 1 or -1)
		end)
		return token.stop
	elseif event.timeline and not (event.astral or event.countered or event.blocked or event.clash or reduced) and age<style.decay then
		if hero=="storm_duelist" and event.charged then
			return require(script.Parent.StormEffects).impact(arena,fighter.PrimaryPart,target,"Charged",age)
		end
		local point=target.Position
		local face=CFrame.lookAt(point,point+Vector3.zAxis)
		return animate(arena,style.kind.."Contact",style.decay,age,function(group)
			local shards={}
			for i=1,style.burst do
				shards[i]=piece(group,style.color,V(.11,.7,.14))
			end
			return function(u)
				local d=1-(1-u)^3
				for i,p in shards do
					local angle=tau*i/#shards
					local length=(1.35+.44*(i%3))*d
					p.CFrame=face*turn(0,0,angle)*CF(0,.5+length,.15)*turn(0,0,style.twist*d)
					p.Transparency=u*u
				end
			end
		end)
	end
end

return Effects
