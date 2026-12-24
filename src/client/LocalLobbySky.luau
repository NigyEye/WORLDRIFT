local AssetService = game:GetService("AssetService")


local properties = {
	Bk = "SkyboxBackContent",
	Dn = "SkyboxDownContent",
	Ft = "SkyboxFrontContent",
	Lf = "SkyboxLeftContent",
	Rt = "SkyboxRightContent",
	Up = "SkyboxUpContent",
}

local LocalLobbySky = {}
local cachedFaces
local profile = require(script.Parent:WaitForChild("LobbyWeatherData")).Light

-- Узоры задаются на сфере. У боковых граней единый горизонт даже при
-- развороте текстур движком. Края затухают до однородного оттенка.
local function field(u,v,seed)
	local y=v/math.sqrt(1+u*u+v*v)
	local edge=math.max(math.abs(u),math.abs(v))
	local fade=math.clamp((1-edge)*5,0,1)
	fade=fade*fade*(3-2*fade)
	local dusk=math.exp(-math.abs(y)*6)
	local sky=Vector3.new(15,26,58)+Vector3.new(66,63,79)*dusk
	if v<-.3 then return sky end
	local x=u+seed
	local a=math.noise(x*1.6,v*2.7,2.4)
	local ridge=v-.24-.16*math.sin(3*u+seed)-.09*a
	local dust=0
	local frequency,weight=4,.67
	for _=1,6 do
		dust+=weight*math.noise(x*frequency,(v+.12*a)*frequency*1.7,3.8)
		frequency*=2.07
		weight*=.59
	end
	local plume=math.exp(-12*math.abs(ridge+dust*.09))
	local haze=math.exp(-4*math.abs(ridge))
	local glow=math.max(0,.55+dust+.36*a)
	local tint=Vector3.new(68,45,95):Lerp(Vector3.new(16,87,121),.5+.5*math.sin(5*u+seed))
	local streak=math.exp(-42*math.abs(ridge-.12+.08*dust))
	return sky+fade*math.clamp(1+v*4,0,1)*(
		tint*(plume*.7+haze*.42)*glow+Vector3.new(32,64,69)*streak*glow
		+Vector3.new(14,17,27)*(a+dust))
end

local function bakeFace(seed,size)
	local rgba=buffer.create(size*size*4)
	local step=size/256
	local function scan(y)
		local line=table.create(257)
		for x=0,256 do line[x+1]=field(x/128-1,1-y/128,seed) end
		return line
	end
	local line=scan(0)
	for j=0,255 do
		local nextLine=scan(j+1)
		for k=0,step-1 do
			local offset=(j*step+k)*size*4
			local left=line[1]:Lerp(nextLine[1],k/step)
			for i=2,257 do
				local right=line[i]:Lerp(nextLine[i],k/step)
				local delta=(right-left)/step
				for _=1,step do
					buffer.writeu32(rgba,offset,4278190080+math.floor(left.X)+256*math.floor(left.Y)+65536*math.floor(left.Z))
					left+=delta
					offset+=4
				end
				left=right
			end
		end
		line=nextLine
		if j%64==63 then task.wait() end
	end
	local rng=Random.new(seed*7919)
	for _=1,1900 do
		local x,y=rng:NextInteger(4,size-5),rng:NextInteger(4,size-5)
		local strength=(.12+.88*rng:NextNumber()^5)*math.clamp((.51-y/size)*6,0,1)
		local warmth=rng:NextNumber()
		local radius=strength>.72 and 3 or 1
		for i=-radius,radius do
			for j=-radius,radius do
				local value=strength*215/(1+5*(i*i+j*j))
				local offset=((y+j)*size+x+i)*4
				for c=0,2 do
					local b=offset+c
					buffer.writeu8(rgba,b,math.min(255,buffer.readu8(rgba,b)+value*(1+(warmth-.5)*(1-c)*.62)))
				end
			end
		end
	end
	local dimensions=Vector2.new(size,size)
	local image=assert(AssetService:CreateEditableImage({Size=dimensions}))
	local ok,status,content=pcall(function()
		image:WritePixelsBuffer(Vector2.zero,dimensions,rgba)
		return AssetService:CreateDataModelContentAsync(Content.fromObject(image))
	end)
	image:Destroy()
	assert(ok and status==Enum.CreateContentResult.Success,"sky texture unavailable")
	return content
end

function LocalLobbySky.prepare(onFace)
	if cachedFaces then return true end
	local ok,faces=pcall(function()
		local result={}
		for index,name in {"Ft","Lf","Bk","Rt"} do
			result[properties[name]]=bakeFace(index,1024)
			if onFace then onFace(index,4) end
		end
		return result
	end)
	if ok then cachedFaces=faces else warn("[LobbySky]",faces) end
	return ok
end

function LocalLobbySky.apply(sky)
	if not LocalLobbySky.prepare() then return false end
	local ok = pcall(function()
		-- Дневной куб без запечённых звёзд. Аврора накладывается только после заката.
		for face, property in properties do
			sky[property] = Content.fromUri(("rbxasset://textures/sky/sky512_%s.tex"):format(face:lower()))
		end
	end)
	return ok
end

-- Две половины каждой грани за орбитой луны. Одна целая грань превысила бы предел размера Part.
function LocalLobbySky.nightLayer(parent,center,heading)
	local layers={}
	local depth=profile.StarsDepth
	-- Развернуть переднюю грань по оси камеры. Стыки уходят за края даже на широком экране.
	local origin=CFrame.lookAt(center,center+Vector3.new(heading.X,0,heading.Z))
	for i,prop in {"SkyboxFrontContent","SkyboxRightContent","SkyboxBackContent","SkyboxLeftContent"} do
		local width=if i%2==1 then profile.SkyHalfWidth else depth
		local distance=if i%2==1 then depth else profile.SkyHalfWidth
		local face=origin*CFrame.Angles(0,(i-1)*math.pi/2,0)
		for _,side in {-1,1} do
			local plane=Instance.new("Part")
			plane.Name="NightGlow"
			plane.Anchored=true
			plane.CanCollide=false
			plane.CanTouch=false
			plane.CanQuery=false
			plane.CastShadow=false
			plane.Transparency=1
			plane.Size=Vector3.new(width,depth,.1)
			plane.CFrame=face*CFrame.new(side*width*.5,profile.SkyLift,-distance-plane.Size.Z*.5)
			local gui=Instance.new("SurfaceGui")
			gui.Face=Enum.NormalId.Back
			gui.CanvasSize=Vector2.new(512,512)
			gui.ClipsDescendants=true
			gui.LightInfluence=0
			gui.MaxDistance=4000
			gui.Brightness=profile.SkyPower
			gui.Parent=plane
			local label=Instance.new("ImageLabel")
			label.BackgroundTransparency=1
			label.Size=UDim2.fromScale(2,2)
			label.Position=UDim2.fromScale(side==-1 and 0 or -1,profile.SkyLift/depth-.5)
			label.ImageContent=cachedFaces[prop]
			label.ImageTransparency=1
			local gradient=Instance.new("UIGradient")
			gradient.Rotation=90
			gradient.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.18,0),NumberSequenceKeypoint.new(.45,0),NumberSequenceKeypoint.new(.55,1),NumberSequenceKeypoint.new(1,1)})
			gradient.Parent=label
			label.Parent=gui
			plane.Parent=parent
			table.insert(layers,label)
		end
	end
	return layers
end

return LocalLobbySky
