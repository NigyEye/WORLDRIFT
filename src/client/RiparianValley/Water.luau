local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")

local RiverEclipse = require(script.Parent.Parent:WaitForChild("RiverEclipse"))
local weather = require(script.Parent.Parent:WaitForChild("LobbyWeatherData"))
local gui = game:GetService("GuiService")

local Config = {
	Size = Vector2.new(64, 512),
	UpdateInterval = 1 / 12,
	Slices = 4,
	Layers = {
		{across = 11.4, along = 93, speed = 1.16, slope = 0.21},
		{across = 23.7, along = 153, speed = 2.45, slope = 0.14},
	},
	Deep = Color3.fromRGB(22, 56, 61),
	Shallow = Color3.fromRGB(103, 148, 120),
	Alpha = 211,
	Roughness = 78,
	RainRoughness = 110,
	RainSlope = .24,
	RainCells = Vector2.new(5, 23),
	RingGlint = .28,
	RainCycle = .84,
	RainRadius = .36,
	RainGlintFade = .46,
}

local Water = {}

-- У каждой ячейки своё время падения. Кольцо затухает до границы ячейки.
local function rainField(size)
	local field = table.create(size.X * size.Y)
	local cells = Config.RainCells
	local random = Random.new(1357)
	local drops = {}
	for i = 1, cells.X * cells.Y do
		drops[i] = Vector3.new(random:NextNumber(.38,.62), random:NextNumber(.38,.62), random:NextNumber())
	end
	for y = 0, size.Y - 1 do
		local v = (y + .5) * cells.Y / size.Y
		for x = 0, size.X - 1 do
			local u = (x + .5) * cells.X / size.X
			local drop = drops[math.floor(v) * cells.X + math.floor(u) + 1]
			local dx, dy = u % 1 - drop.X, v % 1 - drop.Y
			local radius = math.sqrt(dx * dx + dy * dy) / Config.RainRadius
			if radius < 1 then
				local weight = (1 - radius * radius) / math.max(.06, radius * Config.RainRadius)
				field[y * size.X + x + 1] = Vector3.new(dx * weight, dy * weight, drop.Z + radius * .65)
			end
		end
	end
	return field
end

local function makeImage(dimensions)
	return assert(AssetService:CreateEditableImage({Size = dimensions}), "water image budget exceeded")
end

local function byte(value)
	return math.clamp(math.floor(value * 255 + 0.5), 0, 255)
end

-- u crosses the river, v increases upstream. Build the foam mask once.
local function rapids(part, ribbon, size, origin, ground)
	local foam = buffer.create(size.X*size.Y)
	local storage = game:GetService("ReplicatedStorage"):FindFirstChild("CombatCoreSceneAssets")
	local details = storage and storage:FindFirstChild("ValleyDetails")
	local bank = details and details:FindFirstChild("BankStones")
	if not bank then return foam end
	local stones = bank:GetChildren()
	if #stones == 0 then return foam end
	table.sort(stones,function(a,b) return a.Name < b.Name end)
	local shoals = {
		{.28,.222,2.4},{.4,.225,1.3},{.76,.275,2.1},{.69,.267,.95},
		{.17,.339,3},{.28,.344,1.4},{.43,.347,1.7},{.57,.35,1.35},{.71,.354,1.6},{.85,.356,2.4},
		{.68,.447,2.6},{.55,.436,.95},{.8,.452,1.6},{.22,.522,2},{.31,.514,1.1},
		{.61,.62,2.2},{.71,.63,1.2},{.36,.74,2.7},
	}
	local rng=Random.new(2026)
	local plants=details:FindFirstChild("Plants")
	local fern=plants and plants:FindFirstChild("Fern")
	-- Ruined crossing at the bend. Span follows the exported cross-section.
	local crossing=ribbon[math.floor(#ribbon*weather.Undertow.BridgeFraction)]
	local center=(crossing.left+crossing.right)*.5
	local axis=(crossing.right-crossing.left).Unit
	local frame=CFrame.fromMatrix(center,axis,Vector3.yAxis)
	local span=(crossing.right-crossing.left).Magnitude+6
	local bridge=Instance.new("Model")
	bridge.Name="OldStoneBridge"
	bridge.Parent=part.Parent
	local function stone(size,cf,moss)
		local p=Instance.new("Part")
		p.Name="ArchStone"
		p.Anchored,p.CanCollide,p.CanTouch,p.CanQuery=true,false,false,false
		p.Material=Enum.Material.Slate
		p.Color=Color3.fromRGB(200,182,143):Lerp(Color3.fromRGB(112,127,81),moss)
		p.Size=size
		p.CFrame=frame*cf
		p.Parent=bridge
		return p
	end
	local function patina(cf,w,seed)
		local cap=stones[1+seed%#stones]:Clone()
		cap.Name="BridgeMoss"
		cap.Size=Vector3.new(w,.33+.17*math.sin(seed),1.33)
		cap.CFrame=frame*cf*CFrame.Angles(.14*math.cos(seed),.15*math.sin(seed),.05)
		cap.Material=Enum.Material.Grass
		cap.Color=Color3.fromRGB(115,142,58)
		cap.Anchored,cap.CanCollide,cap.CanTouch,cap.CanQuery=true,false,false,false
		cap.Parent=bridge
	end
	local crown=8.1
	local rise=4.8
	for i=-9,9 do
		local x=i*span/19
		local y=crown-rise*(i/9)^2
		local arch=CFrame.new(x,y,0)*CFrame.Angles(0,0,math.atan(-2*rise*i*19/(81*span)))
		stone(Vector3.new(span/18,1.58,6.6),arch,.24+math.sin(i)*.15)
		for _,side in {-1,1} do
			local j=i*side
			local curb=arch*CFrame.new(0,0,side*2.85)
			local top=.79
			if j~=5 and j~=6 and j~=-2 then
				local h=(j==4 or j==-1) and .49 or 1.26+.2*math.cos(i*4)
				stone(Vector3.new(span/19.4,h,1.14),curb*CFrame.new(0,.76+h/2,0),.44+.28*math.sin(5*i+side))
				top=.76+h
			end
			if j%4~=0 then patina(curb*CFrame.new(0,top,0),span/18,j+12) end
			if math.abs(i)==7 and (i~=7 or side~=1) then
				local post=CFrame.new(x,y,side*2.85)
				stone(Vector3.new(2.1,3.8,1.7),post*CFrame.new(0,1.86,0),.28)
				stone(Vector3.new(2.5,.57,2.14),post*CFrame.new(0,3.98,0),.31)
				patina(post*CFrame.new(0,4.27,0),2.45,i)
			end
		end
	end
	for _,side in {-1,1} do
		stone(Vector3.new(span*.21,6,6.2),CFrame.new(side*span*.396,.78,0),.24)
	end
	local mount=CFrame.new(-7*span/19,crown-rise*(7/9)^2+4.27,2.85)
	local function bronze(size,offset)
		local trim=stone(size,mount*offset,0)
		trim.Material=Enum.Material.Metal
		trim.Color=Color3.fromRGB(92,59,39)
	end
	bronze(Vector3.new(1.74,.32,1.74),CFrame.new(0,.16,0))
	bronze(Vector3.new(2,.31,2),CFrame.new(0,2.62,0))
	bronze(Vector3.new(1.24,.34,1.24),CFrame.new(0,2.94,0))
	for _,x in {-1,1} do
		for _,z in {-1,1} do
			bronze(Vector3.new(.15,2.2,.15),CFrame.new(.65*x,1.39,.65*z))
		end
	end
	local lamp=stone(Vector3.new(1.2,2.18,1.2),mount*CFrame.new(0,1.39,0),0)
	lamp.Name="CrossingLantern"
	local glow=Instance.new("PointLight",lamp)
	glow.Color=Color3.fromRGB(255,172,78)
	glow.Range=23
	local lighting=game:GetService("Lighting")
	local function twilight()
		local dusk=math.clamp((math.abs(lighting.ClockTime-12)-6)*1.5,0,1)
		glow.Enabled=dusk>0
		glow.Brightness=3.4*dusk
		lamp.Material=dusk>.1 and Enum.Material.Neon or Enum.Material.SmoothPlastic
		lamp.Color=Color3.fromRGB(85,89,80):Lerp(Color3.fromRGB(255,197,97),dusk)
	end
	twilight()
	local clock=lighting:GetPropertyChangedSignal("ClockTime"):Connect(twilight)
	bridge.Destroying:Once(function() clock:Disconnect() end)
	-- Trace the visible waterline, since the mesh extends underneath the slopes.
	for _,side in {0,1} do
		local v=.082
		local k=2
		while v<.92 do
			while k<#ribbon and ribbon[k].v<v do k+=1 end
			local a,b=ribbon[k-1],ribbon[k]
			local t=(v-a.v)/(b.v-a.v)
			local l,h=a.left:Lerp(b.left,t),a.right:Lerp(b.right,t)
			local function seabed(u)
				local p=l:Lerp(h,u)-origin
				local y=ground(p.X,p.Z)
				return (y or p.Y-1)-p.Y
			end
			local dry,wet=side,.5
			for _=1,7 do
				local mid=(dry+wet)*.5
				if seabed(mid)>0 then dry=mid else wet=mid end
			end
			local r=rng:NextNumber(1.05,2.55)
			local sign=side==0 and 1 or -1
			local u=dry+sign*rng:NextNumber(-.019,.032)
			local bar=math.noise(v*12,side*4,.58)>-.29
			if bar then
				table.insert(shoals,{u,v,r,math.max(0,seabed(u))+.15})
				if rng:NextNumber()<.73 then
					local above=dry-sign*rng:NextNumber(.054,.119)
					table.insert(shoals,{above,v+.003,r*rng:NextNumber(.48,1.08),seabed(above),true})
				end
			end
			if fern and rng:NextNumber()<.28 then
				local upper=dry-sign*rng:NextNumber(.09,.18)
				local foot=l:Lerp(h,upper)+Vector3.yAxis*seabed(upper)
				local plant=fern:Clone()
				local _,bounds=plant:GetBoundingBox()
				plant:ScaleTo(plant:GetScale()*rng:NextNumber(1.3,3.8)/bounds.Y)
				plant:PivotTo(CFrame.new(foot)*CFrame.Angles(0,v*74,0))
				plant.Name="BankFern"
				plant.Parent=part.Parent
			end
			v+=r*rng:NextNumber(.0042,.0061)
		end
	end
	local length = 0
	for i=2,#ribbon do
		local a,b=ribbon[i-1],ribbon[i]
		length += ((a.left+a.right-b.left-b.right)*.5).Magnitude
	end
	local gravel = require(script.Parent.Parent.ValleyDetails).pebbleTemplate()
	for i,site in shoals do
		local u,v,r = table.unpack(site)
		local k=2
		while k<#ribbon and ribbon[k].v<v do k+=1 end
		local a,b=ribbon[k-1],ribbon[k]
		local t=(v-a.v)/(b.v-a.v)
		local left,right=a.left:Lerp(b.left,t),a.right:Lerp(b.right,t)
		local width=(right-left).Magnitude
		local rock=(i>18 and gravel or stones[1+(i-1)%#stones]):Clone()
		rock.Name=i<=18 and "FordStone" or "ShoreGravel"
		rock.Size=Vector3.new(2*r,1.35*r,1.75*r)
		rock.CFrame=CFrame.new(left:Lerp(right,u)-Vector3.yAxis*(i<=18 and r*.19 or -site[4]))*CFrame.Angles(.07,i*2.39,.09)
		rock.Anchored,rock.CanCollide,rock.CanQuery,rock.CanTouch=true,false,false,false
		rock.CastShadow=r>1
		rock.Material=Enum.Material.Slate
		rock.Color=Color3.fromRGB(109,120,125):Lerp(Color3.fromRGB(164,171,149),rng:NextNumber())
		if site[5] then rock.Color=Color3.fromRGB(138,144,99) end
		rock.Parent=part.Parent
		if site[5] then continue end
		for y=math.max(0,math.floor((v-5*r/length)*size.Y)),math.min(size.Y-1,math.ceil((v+2*r/length)*size.Y)) do
			local dy=(y/(size.Y-1)-v)*length/r
			for x=math.max(0,math.floor((u-2*r/width)*size.X)),math.min(size.X-1,math.ceil((u+2*r/width)*size.X)) do
				local dx=(x/(size.X-1)-u)*width/r
				local rim=math.max(0,1-math.abs(math.sqrt(dx*dx+dy*dy)-.91)*2)
				local wake=dy<0 and math.max(0,1-math.abs(math.abs(dx)-.78+dy*.09)*1.6)*math.max(0,1+dy/5) or 0
				local n=y*size.X+x
				buffer.writeu8(foam,n,math.max(buffer.readu8(foam,n),byte((rim+wake*.86)*(i<=18 and 1 or .38))))
			end
		end
	end
	return foam
end

function Water.attach(part, resources, ribbon, origin, ground)
	local size = Config.Size
	local detail = Vector2.new(256,1024)
	local colorImage = makeImage(detail)
	table.insert(resources, colorImage)
	local normalImage = makeImage(size)
	table.insert(resources, normalImage)
	local roughness = makeImage(Vector2.one)
	table.insert(resources, roughness)
	local rough = buffer.create(4)
	buffer.writeu32(rough, 0, 0xff000000 + Config.Roughness * 0x10101)
	roughness:WritePixelsBuffer(Vector2.zero, Vector2.one, rough)
	local colors = buffer.create(detail.X*detail.Y*4)
	local normals = buffer.create(size.X*size.Y*4)
	local highlights = buffer.create(size.X*size.Y)
	local foam = rapids(part,ribbon,detail,origin,ground)
	local active = {}
	for i=1,Config.Slices do active[i] = {} end
	local random = Random.new(442)
	-- Bake depth and gravel once. Only crests and wakes need new colour each frame.
	for y=0,detail.Y-1 do
		for x=0,detail.X-1 do
			local u,v=x/detail.X,y/detail.Y
			local grain=random:NextNumber()
			local eddy=math.noise(u*15,v*66,.26)
			local fine=math.noise(u*65,v*229,.81)
			local shore=math.clamp(math.abs(2*u-1)*1.24+eddy*.13,0,1)^3
			local shoal=math.clamp(.19+shore*.78+math.noise(u*4,v*21,.31)*.72,0,1)
			local tint=Config.Deep:Lerp(Config.Shallow,shoal)
			local scatter=(grain-.5)*(.08+.11*shore)+fine*.13+eddy*.09
			local offset=(y*detail.X+x)*4
			local rgb=byte(tint.R+scatter)+byte(tint.G+scatter)*256+byte(tint.B+scatter)*65536
			buffer.writeu32(colors,offset,rgb+Config.Alpha*16777216)
			local froth=buffer.readu8(foam,offset/4)/255
			local amount=math.max(froth,math.max(0,shore-.89)*.32)
			if amount>.05 or grain>.994 or (fine>.455 and eddy>.16) then
				local n=(math.floor(y/2)*size.X+math.floor(x/4))*4
				local slice = math.floor(y*Config.Slices/detail.Y)+1
				local base = Vector3.new(rgb%256,math.floor(rgb/256)%256,math.floor(rgb/65536))
				table.insert(active[slice],{offset,n,base,amount,grain+fine,eddy})
			end
		end
		if y%64==63 then task.wait() end
	end
	local paint,pigment,finish=RiverEclipse.attach(part,ribbon,detail,colors,Config.Slices)
	local a, b = table.unpack(Config.Layers)
	local tint,wash,veil=0,false,0
	-- Продольная координата UV следует за изгибами русла.
	local lastRain, rings
	local function render(t, rain, slice)
		if rain > 0 and not rings then rings = rainField(size) end
		if rain ~= lastRain then
			lastRain = rain
			local value = math.round(Config.Roughness + (Config.RainRoughness - Config.Roughness) * rain)
			buffer.writeu32(rough, 0, 0xff000000 + value * 0x10101)
			roughness:WritePixelsBuffer(Vector2.zero, Vector2.one, rough)
			if RunService:IsStudio() then part:SetAttribute("FlowRoughness", value) end
		end
		paint(slice,tint,wash)
		local width, height = size.X, size.Y
		local rows = height / Config.Slices
		local slopeA, slopeB = a.slope, b.slope
		local acrossA, acrossB = a.across, b.across
		local rainPhase, rainAmp = t / Config.RainCycle, rain * Config.RainSlope
		for y = (slice-1)*rows, slice*rows-1 do
			local v = y / (height - 1)
			local downstream = v * a.along + t * a.speed
			local secondary = v * b.along + t * b.speed
			local row = y * width
			local current = downstream * .13
			for x = 0, width - 1 do
				local u = x / (width - 1)
				local index = row + x
				-- Длинные струи изгибают мелкую рябь, блики распадаются на короткие дорожки.
				local warp = math.noise(u * 6.7, current, .51)
				local sa = math.noise(u * acrossA + warp, downstream + warp * 1.3, .27)
				local sb = math.noise(u * acrossB - warp, secondary - warp, .73)
				local ax, bx = slopeA * sa, slopeB * sb
				local nx, ny = ax - bx, (ax + bx) * 0.7
				local sparkle = 0
				local ring = rain > 0 and rings[index + 1]
				if ring then
					local phase = (rainPhase - ring.Z) % 1
					if phase < .5 then
						local slope = rainAmp * math.sin(phase * 4 * math.pi)
						sparkle = math.max(0, slope) * (ring.X * ring.X + ring.Y * ring.Y) * Config.RingGlint / Config.RainSlope
						nx += ring.X * slope
						ny += ring.Y * slope
					end
				end
				local inv = 1 / math.sqrt(1 + nx * nx + ny * ny)
				-- Normalized components are in [-1, 1]; keep the original rounding order.
				local r = math.floor((nx * inv * 0.5 + 0.5) * 255 + 0.5)
				local g = math.floor((-ny * inv * 0.5 + 0.5) * 255 + 0.5)
				local blue = math.floor((inv * 0.5 + 0.5) * 255 + 0.5)
				buffer.writeu32(normals, index * 4, r + g * 256 + blue * 65536 + 0xff000000)
				if rain>0 then buffer.writeu8(highlights,index,byte(sparkle)) end
			end
		end
		local white=Vector3.new(228,248,241)
		for _,spot in active[slice] do
			local offset,n,base,amount,grain,eddy=table.unpack(spot)
			local wave=(buffer.readu8(normals,n)-128)*.029
			local rainLight=rain>0 and buffer.readu8(highlights,n/4)/255 or 0
			local churn=math.noise(offset%1024*.017,offset/1024*.32+t*2.9,.13)
			local strength=math.clamp(amount*(grain*.76+churn*1.6+wave+.12)+rainLight
				+math.max(0,grain+wave+eddy-.99)*.64*(1-rain*Config.RainGlintFade),0,1)
			local crest=white
			if tint>0 then base,crest=pigment(offset,base,white) end
			local pixel=base:Lerp(crest,strength)
			buffer.writeu32(colors,offset,math.round(pixel.X)+math.round(pixel.Y)*256+math.round(pixel.Z)*65536
				+(Config.Alpha+math.floor(44*strength))*16777216)
		end
		if slice ~= Config.Slices then return end
		normalImage:WritePixelsBuffer(Vector2.zero, size, normals)
		colorImage:WritePixelsBuffer(Vector2.zero, detail, colors)
		finish(t,tint,veil)
	end
	for i=1,Config.Slices do render(0,0,i) end
	local surface = AssetService:CreateSurfaceAppearanceAsync({
		ColorMap = Content.fromObject(colorImage),
		NormalMap = Content.fromObject(normalImage),
		RoughnessMap = Content.fromObject(roughness),
	})
	surface.AlphaMode = Enum.AlphaMode.Transparency
	surface.Parent = part
	local start = os.clock()
	-- Все полосы используют один момент времени. Обе карты отправляются вместе.
	local last, pending, pendingRain, previousPreview
	local slice = 0
	local connection = RunService.Heartbeat:Connect(function()
		if not part:IsDescendantOf(workspace) or part.Parent:GetAttribute("SceneryPaused") then
			slice, last = 0,nil
			return
		end
		local preview = part:GetAttribute("FlowPreviewSeconds")
		local time = type(preview) == "number" and preview or os.clock() - start
		local frame = if gui.ReducedMotionEnabled then 0 else math.floor(time / Config.UpdateInterval)
		local rain = part.Parent:GetAttribute("RainIntensity") or 0
		if preview ~= previousPreview then
			previousPreview, slice, last = preview,0,nil
		end
		if slice == 0 then
			local eclipse=workspace:GetAttribute("EclipseTint") or 0
			local light=workspace:GetAttribute("ValleyVeil") or 0
			local draining=workspace:GetAttribute("EclipseDrain")==true
			if frame == last and rain == lastRain and tint==eclipse and veil==light and wash==draining then return end
			tint,wash,veil=eclipse,draining,light
			pending, pendingRain = frame,rain
		end
		debug.profilebegin("CombatCore.RiverSlice")
		repeat
			slice += 1
			render(pending * Config.UpdateInterval,pendingRain,slice)
		until not preview or slice == Config.Slices
		debug.profileend()
		if slice == Config.Slices then
			last,slice = pending,0
			if RunService:IsStudio() then part:SetAttribute("FlowFrame", last) end
		end
	end)
	part.Destroying:Once(function() connection:Disconnect() end)
end

return Water
