local assets=game:GetService("AssetService")
local storage=game:GetService("ReplicatedStorage")
local data=require(script.Parent:WaitForChild("LunarData"))
local Moon={}

local function build(mesh)
	local rings={}
	local function point(n)
		return {mesh:AddVertex(n),mesh:AddNormal(n),mesh:AddUV(Vector2.new(.5+.498*n.X,.5-.498*n.Y))}
	end
	local function face(a,b,c)
		local id=mesh:AddTriangle(a[1],b[1],c[1])
		mesh:SetFaceNormals(id,{a[2],b[2],c[2]})
		mesh:SetFaceUVs(id,{a[3],b[3],c[3]})
	end
	local front,back=point(Vector3.zAxis),point(-Vector3.zAxis)
	for i=1,data.Rows-1 do
		local angle=math.pi*i/data.Rows
		local row={}
		for j=1,data.Columns do
			local a=2*math.pi*j/data.Columns
			row[j]=point(Vector3.new(math.cos(a)*math.sin(angle),math.sin(a)*math.sin(angle),math.cos(angle)))
		end
		rings[i]=row
	end
	for j=1,data.Columns do
		local k=j%data.Columns+1
		face(front,rings[1][j],rings[1][k])
		for i=1,#rings-1 do
			local a,b=rings[i],rings[i+1]
			face(a[j],b[j],b[k])
			face(a[j],b[k],a[k])
		end
		face(back,rings[#rings][k],rings[#rings][j])
	end
	local status,content=assets:CreateDataModelContentAsync(Content.fromObject(mesh))
	assert(status==Enum.CreateContentResult.Success,tostring(status))
	return assets:CreateMeshPartAsync(content)
end

function Moon.publish()
	if storage:FindFirstChild("LunarGlobe") then return end
	local mesh=assets:CreateEditableMesh()
	if not mesh then return end
	local ok,part=pcall(build,mesh)
	mesh:Destroy()
	if not ok then warn("LunarGlobe",part) return end
	part.Name="LunarGlobe"
	part.Anchored=true
	part.CanCollide,part.CanTouch,part.CanQuery,part.CastShadow=false,false,false,false
	part.Material=Enum.Material.SmoothPlastic
	part.Parent=storage
end

local function texture()
	local size=data.TextureSize
	local image=assets:CreateEditableImage({Size=Vector2.one*size})
	if not image then return end
	local encoding=game:GetService("EncodingService")
	for i=0,data.Tiles-1 do
		local src=encoding:Base64Decode(buffer.fromstring(require(script.Parent["LunarMap"..i])))
		local pixels=buffer.create(buffer.len(src)*4)
		for j=0,buffer.len(src)-1 do
			buffer.writeu32(pixels,j*4,0xff000000+buffer.readu8(src,j)*0x10101)
		end
		image:WritePixelsBuffer(Vector2.new(0,i*size/data.Tiles),Vector2.new(size,size/data.Tiles),pixels)
		task.wait()
	end
	return image
end

function Moon.new(model,origin,schedule)
	schedule = schedule or task.spawn
	local base=CFrame.lookAt(origin+data.CameraOffset,origin+data.CameraFocus)
	local orbit=data.Orbit
	local part,image
	local tangent=math.tan(math.rad(orbit.HalfFov))
	schedule(function()
		local globe=storage:WaitForChild("LunarGlobe",30)
		if not globe or not model.Parent then return end
		image=texture()
		if not image then warn("Lunar texture unavailable") return end
		if not model.Parent then image:Destroy() return end
		part=globe:Clone()
		part.TextureContent=Content.fromObject(image)
		part.Name="WanderingPlanet"
		part.Size=Vector3.one*(2*orbit.Radius)
	end)
	model.Destroying:Once(function() if image then image:Destroy() end end)
	return function(t,blood,visible)
		local camera=workspace.CurrentCamera
		if not part or not camera then return end
		local view=camera.ViewportSize
		local ratio=view.X/math.max(1,view.Y)
		-- The path is fixed in the lobby's world frame, independent of camera sway.
		local span=ratio+2*orbit.Margin
		local x=((t/orbit.Period+(orbit.Start*ratio+orbit.Margin)/span)%1-.5)*span
		local arc=math.cos(math.pi*.5*math.clamp(x/(ratio*(.5-orbit.Start)),-1,1))^2
		local depth=orbit.Near+(orbit.Far-orbit.Near)*arc
		local y=depth*tangent*.76
		local position=base:PointToWorldSpace(Vector3.new(x*2*depth*tangent,y,-depth))
		local frame=CFrame.lookAt(position,base.Position)*CFrame.Angles(0,math.pi,0)
		part.CFrame=frame*CFrame.Angles(0,data.Amplitude*math.sin(t*data.Spin),data.Roll*math.sin(t*data.Spin))
		part.Color=data.Neutral:Lerp(data.BloodTint,blood)
		-- The sky and disc share the same solar altitude. At sunrise there
		-- must be no dark circle occluding lit clouds.
		part.Transparency=1-.95*math.clamp(visible or 0,0,1)
		part.CastShadow=false
		if not part.Parent then
			part.Parent=model
		end
	end
end
return Moon
