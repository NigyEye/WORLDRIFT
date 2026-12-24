-- A rigid pendulum on a separate stationary bracket. Pointer picking intersects the
-- board's moving local plane, so hovering the wall never lights the sign.
local RS=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Gui=game:GetService("GuiService")
local D=require(script.Parent:WaitForChild("FoundrySceneData")).Sign
local Hall=require(script.Parent:WaitForChild("HeartwoodData"))
local v=Vector3.new
local origin=Hall.Origin+v(0,400,0)
local rest=CFrame.lookAt(origin+Hall.HallCamera,origin+v(0,2.7,0))
local api={}
local function strip(parent,name,w,h,d,x,y,z,rz,material,tint)
	local p=Instance.new("Part")
	p.Name=name
	p.Size=v(w,h,d)
	p.Anchored=true
	p.CanCollide=false
	p.CanTouch=false
	p.CanQuery=false
	p.CastShadow=false
	p.Color=tint or Color3.fromRGB(90,56,37)
	p.Material=material or Enum.Material.Wood
	p.CFrame=CFrame.new(x,y,z)*CFrame.Angles(0,0,rz or 0)
	p.Parent=parent
	return p
end
local function simple(model,bracket)
	-- Native solid pieces, also in low-memory mode. No SurfaceGui or flat image.
	strip(bracket,"Beam",4.1,.16,.29,0,1.46,0)
	strip(model,"Oak",3.17,1.02,.27,-.461,0,0)
	for _,s in {-1,1} do
		strip(model,"Link",.062,1,.08,-.41+s*1.04,.936,0,0,Enum.Material.Metal)
		strip(model,"Tip",1.24,.32,.28,1.392,.31*s,0,-s*.55)
	end
	local alphabet={
		A={{0,0,1,3},{1,3,2,0},{.4,1,1.6,1}},
		R={{0,0,0,3},{0,3,1.6,3},{1.6,3,2,2.3},{2,2.3,1.6,1.5},{0,1.5,1.6,1.5},{.8,1.5,2,0}},
		M={{0,0,0,3},{0,3,1,1.5},{1,1.5,2,3},{2,3,2,0}},
		O={{0,0,0,3},{0,3,2,3},{2,3,2,0},{2,0,0,0}},
		Y={{0,3,1,1.5},{1,1.5,2,3},{1,1.5,1,0}},
	}
	for i=1,6 do
		for _,p in alphabet[string.sub("ARMORY",i,i)] do
			local dx,dy=(p[3]-p[1])*.143,(p[4]-p[2])*.172
			strip(model,"Inlay",math.sqrt(dx*dx+dy*dy)+.038,.052,.025,
				-1.785+(i-1)*.477+p[1]*.143+dx*.5,-.257+p[2]*.172+dy*.5,.144,math.atan2(dy,dx),
				Enum.Material.Neon,Color3.fromRGB(223,177,106))
		end
	end
end
function api.mount(layer,drawer,open)
	local model=Instance.new("Model")
	model.Name="CarvedArmory"
	local bracket=Instance.new("Model")
	bracket.Name="WallBracket"
	local lightAnchor=strip(model,"Reflector",.05,.05,.05,0,.92,1.41)
	lightAnchor.Transparency=1
	local light=Instance.new("PointLight")
	light.Color=Color3.fromRGB(255,195,119)
	light.Range=4.2
	light.Parent=lightAnchor
	local built=false
	local inlays={}
	local function build(bank)
		if bank:FindFirstChild("Sign") and bank:FindFirstChild("Inlay") and bank:FindFirstChild("Bracket") then
			for _,key in {"Sign","Inlay","Bracket"} do
				local o=bank[key]:Clone()
				o.CFrame=CFrame.new(o:GetAttribute("PivotAt"))
				o.Parent=key=="Bracket" and bracket or model
			end
		else simple(model,bracket) end
		for _,p in model:GetChildren() do
			if p.Name=="Inlay" then table.insert(inlays,p) end
		end
		model.WorldPivot=CFrame.identity
		bracket.WorldPivot=CFrame.identity
		built=true
	end
	local frame,position,scale,ratio
	local amount=0
	local active=false
	local t=0
	local function test(x,y,touch)
		if not active or not frame or not layer.Visible or drawer.Visible or not workspace.CurrentCamera then return false end
		local ray=workspace.CurrentCamera:ViewportPointToRay(x,y)
		local p=frame:PointToObjectSpace(ray.Origin)/scale
		local d=frame:VectorToObjectSpace(ray.Direction)
		if d.Z>=-.001 then return false end
		local q=p+d*((.165-p.Z)/d.Z)
		local extra=touch and .23 or .015
		return q.X>=-2.03-extra and ((q.X<=.9 and math.abs(q.Y)<=.512+extra) or
			(q.X>.883 and q.X<=2.03+extra and math.abs(q.Y)<=(2.03-q.X)*.705+extra))
	end
	local press=Input.InputBegan:Connect(function(input,used)
		if used or not active then return end
		local touch=input.UserInputType==Enum.UserInputType.Touch
		if input.KeyCode==Enum.KeyCode.ButtonY or input.KeyCode==Enum.KeyCode.R then open() return end
		if touch or input.UserInputType==Enum.UserInputType.MouseButton1 then
			local inset=Gui:GetGuiInset()
			if test(input.Position.X+inset.X,input.Position.Y+inset.Y,touch) then open() end
		end
	end)
	local step=Run.RenderStepped:Connect(function(dt)
		local approaching=workspace:GetAttribute("ArmoryTravel") and not workspace:GetAttribute("ArmoryOpen")
		local shown=(layer.Visible or approaching) and layer.Parent and layer.Parent.Enabled and not drawer.Visible
		local cam=workspace.CurrentCamera
		if not shown or not cam then
			if active then model.Parent=nil bracket.Parent=nil active=false end
			return
		end
		if not built then
			local bank=RS:FindFirstChild("FoundryMeshes")
			if not bank or not bank:GetAttribute("SignReady") then return end
			build(bank)
		end
		local aspect=cam.ViewportSize.X/math.max(1,cam.ViewportSize.Y)
		if ratio~=aspect then
			ratio=aspect
			local half=D.Depth*math.tan(math.rad(24))
			scale=math.clamp(half*aspect*.076,.415,1.78)
			local right=half*aspect-math.max(.26,half*aspect*.053)-2.09*scale
			position=rest*CFrame.new(right,half*(aspect<1.01 and .604 or .667),-D.Depth)
				*CFrame.Angles(0,-.107,-.031)
			model:ScaleTo(scale)
			bracket:ScaleTo(scale)
			bracket:PivotTo(position)
		end
		t+=dt
		local p=D.Pivot*scale
		local a=Gui.ReducedMotionEnabled and 0 or math.sin(t*D.Frequency)
		frame=position*CFrame.new(0,p,0)*CFrame.Angles(a*D.Pitch,0,a*D.Roll)*CFrame.new(0,-p,0)
		model:PivotTo(frame)
		if not active then
			model.Parent=workspace
			bracket.Parent=workspace
			active=true
		end
		local cursor=Input:GetMouseLocation()
		local highlighted=Input.MouseEnabled and test(cursor.X,cursor.Y,false)
		amount+=((highlighted and 1 or 0)-amount)*(1-math.exp(-dt*D.Follow))
		if model:GetAttribute("Hovered")~=highlighted then model:SetAttribute("Hovered",highlighted) end
		light.Brightness=D.Glow+D.Light*amount
		light.Range=scale*4.05
		for _,part in inlays do
			part.Color=Color3.fromRGB(208,190,154):Lerp(Color3.fromRGB(255,253,241),amount)
		end
	end)
	layer.Destroying:Once(function()
		step:Disconnect()
		press:Disconnect()
		model:Destroy()
		bracket:Destroy()
	end)
end
return api
