-- Одинаковая геометрия в WorldModel и на арене. Эффекты читают время попадания с сервера.
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local D = require(script.Parent:WaitForChild("WinterMagicData"))
local Frost = {}
local tau = math.pi * 2
local up = Vector3.yAxis
local function ease(x)
	x = math.clamp(x, 0, 1)
	return x*x*(3-2*x)
end

local function piece(group, kind, color, bright)
	local p = Instance.new(kind)
	p.Name = bright and "Rime" or "BlueIce"
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Material = bright and Enum.Material.Neon or Enum.Material.SmoothPlastic
	p.Color = color
	p.Transparency = 1
	p.Parent = group
	return p
end

local function show(p, frame, size, alpha)
	p.Size = size
	p.CFrame = frame
	p.Transparency = 1 - math.clamp(alpha, 0, 1)
end

local function line(p, a, b, width, opacity)
	local length = (a-b).Magnitude
	if length < .001 or opacity <= 0 then p.Transparency = 1 return end
	show(p, CFrame.lookAt((a+b)/2,b), Vector3.new(width,width,length), opacity)
end

-- Грани собираются в локальных координатах один раз. Весь кристалл растёт из общей точки.
local function spire(group, width, height, index)
	local facets = {}
	local function facet(kind, color, cf, size, bright)
		local part = piece(group, kind, color, bright)
		table.insert(facets, {part, cf.Position, cf.Rotation, size})
	end
	local function plane(a,b,c,tint)
		local ab,ac,bc = b-a,c-a,c-b
		if ab.Magnitude > math.max(ac.Magnitude,bc.Magnitude) then
			a,c=c,a
		elseif ac.Magnitude > bc.Magnitude then
			a,b=b,a
		end
		ab,ac,bc=b-a,c-a,c-b
		local x,z=ac:Cross(ab).Unit,bc.Unit
		local y=z:Cross(x)
		local h=math.abs(ab:Dot(y))
		facet("WedgePart",tint,CFrame.fromMatrix((a+b)/2,x,y,z),Vector3.new(D.Sheet,h,math.abs(ab:Dot(z))))
		facet("WedgePart",tint,CFrame.fromMatrix((a+c)/2,-x,y,-z),Vector3.new(D.Sheet,h,math.abs(ac:Dot(z))))
	end
	local knee = height * (D.Knee + D.Variance*math.cos(index))
	local tip = Vector3.new(math.sin(index)*width*D.Lean,height,-width*D.Lean)
	local points = {}
	for i=1,3 do
		local a=i*tau/3 + index
		points[i]=Vector3.new(math.cos(a),0,math.sin(a))*width*D.Thickness
	end
	for i,base in points do
		local other = points[i%3+1]
		local axis = (other-base).Unit
		local foot = (base+other)/2
		local crown = base+up*knee
		facet("Part", D.Sides[i], CFrame.fromMatrix(foot+up*knee/2,axis,up),
			Vector3.new((other-base).Magnitude,knee,D.Sheet))
		plane(tip,crown,other+up*knee,D.Caps[i])
		if i == 1 then
			facet("Part",D.Crest,CFrame.lookAt((crown+tip)/2,tip),
				Vector3.new(width*D.Edge,width*D.Edge,(tip-crown).Magnitude),true)
		end
	end
	local lastScale
	return function(frame, scale, opacity)
		if scale < D.Sheet then opacity = 0 end
		for _, data in facets do
			local p = data[1]
			if opacity>0 then
				if lastScale ~= scale then p.Size=data[4]*scale end
				p.CFrame=frame*CFrame.new(data[2]*scale)*data[3]
			end
			p.Transparency=1-opacity
		end
		lastScale = scale
	end
end

local function animate(parent, root, name, seconds, age, build, onCleanup)
	local elapsed = math.max(0, age or 0)
	if elapsed >= seconds or not root or not root.Parent or not parent.Parent then
		if onCleanup then onCleanup() end
		return function() end
	end
	local holder = Instance.new("Folder")
	holder.Name = name
	holder.Parent = parent
	local draw = build(holder, GuiService.ReducedMotionEnabled)
	local conn
	local function stop()
		if not conn then return end
		conn:Disconnect()
		conn = nil
		holder:Destroy()
		if onCleanup then onCleanup() end
	end
	local function update(dt)
		elapsed += dt
		if elapsed >= seconds or not root.Parent or not holder.Parent or draw(elapsed) == false then stop() end
	end
	conn = RunService.RenderStepped:Connect(update)
	update(0)
	return stop
end

function Frost.tribute(parent, source, target, age)
	local k = D.Drain
	return animate(parent, source, "FrostTribute", k.Seconds, age, function(holder, reduced)
		local hand = source.Parent:FindFirstChild(k.Hand,true)
		local arcs = {}
		for i=1, reduced and 1 or 2 do
			local ribbon = {}
			for j=1,k.Segments do
				ribbon[j] = piece(holder,"Part",D.Face:Lerp(D.Glint,j/k.Segments),j > k.Segments/2)
			end
			arcs[i] = ribbon
		end
		return function(t)
			if not target.Parent then return false end
			local start = target.Position + k.Origin
			local goal = hand and hand.Parent and hand.Position or source.Position
			local side = (goal-start):Cross(up)
			if side.Magnitude < .001 then return false end
			side = side.Unit
			for i,ribbon in arcs do
				local head = t/k.Seconds*(1+k.Tail+k.Delay)-(i-1)*k.Delay
				local function point(x)
					x = math.clamp(x,0,1)
					local twist = x*tau + math.pi*i
					local curve = up*k.Lift + (side*math.cos(twist)+up*math.sin(twist))*(reduced and 0 or k.Curl)
					return start:Lerp(goal,x) + curve*math.sin(math.pi*x)
				end
				local prev = point(head-k.Tail)
				for j,p in ribbon do
					local f = j/#ribbon
					local nextPoint = point(head-k.Tail*(1-f))
					line(p,prev,nextPoint,k.Width*f^.5,D.Opacity*f^.5)
					prev = nextPoint
				end
			end
		end
	end)
end

function Frost.bind(parent, root, seconds, age)
	local k = D.Bind
	return animate(parent,root,"WinterChains",seconds,age,function(holder,reduced)
		local links, teeth = {}, {}
		for i=1,k.Links do
			local parts = {}
			for j=1,4 do parts[j] = piece(holder,"Part",j<=2 and D.Crest or D.Chain,j==1) end
			links[i]=parts
		end
		for i=1,k.Spires do teeth[i]=spire(holder,k.ToothWidth,k.HeightGain*(1+i%2*.38),i) end
		return function(t)
			local lock = ease(t/k.Lock)
			local opacity = D.Opacity*ease((seconds-t)/k.Melt)
			local radius = k.Radius*(1+(1-lock)*(reduced and 0 or D.ReducedSpan))
			local function at(f)
				local a = tau*k.Waves*f + (reduced and 0 or lock)
				return root.Position+Vector3.new(math.cos(a)*radius,k.Floor+k.Height*f,math.sin(a)*radius)
			end
			for i,link in links do
				local a,b = at((i-1)/k.Links),at(i/k.Links)
				local bow = (i%2==0 and up or (b-a):Cross(up).Unit)*k.Depth
				local middle = (a+b)/2
				local alpha = opacity*ease(lock*k.Links-i+1)
				line(link[1],a,middle+bow,k.Width,alpha)
				line(link[2],middle+bow,b,k.Width,alpha)
				line(link[3],b,middle-bow,k.Width,alpha)
				line(link[4],middle-bow,a,k.Width,alpha)
			end
			for i,draw in teeth do
				local angle = tau*i/#teeth
				local foot = CFrame.new(root.Position)*CFrame.Angles(0,angle,0)*CFrame.new(0,D.Floor,-radius)
				draw(foot*CFrame.Angles(-.24,.42,0),lock,opacity*lock)
			end
		end
	end)
end

-- Легион вырастает перед союзником. Двор замыкается вокруг короля и раскрывается к удару.
function Frost.crown(parent, root, kind, seconds, age, onCleanup)
	local court = kind == "WinterCourt"
	local ward = kind == "WinterWard"
	local k = court and D.Court or ward and D.Ward or D.Shatter
	seconds = k.Seconds or seconds
	return animate(parent,root,kind,seconds,age,function(holder,reduced)
		local draw = {}
		for i=1,k.Count do
			local size = ward and (1-math.abs((i-1)/(k.Count-1)-.5)*.78)
				or court and (i%3==0 and 1 or i%3==1 and .45 or .68)
				or (i%2==0 and .68 or 1)
			draw[i]=spire(holder,k.Width,k.Height*size,i)
		end
		return function(t)
			local f = t/seconds
			local amount = reduced and D.ReducedSpan or 1
			for i,crystal in draw do
				local u = (i-1)/k.Count
				local angle, dist, scale, tilt, opacity, lift = tau*u,D.Radius,1,0,D.Opacity,0
				if ward then
					local lane = (i-1)/(k.Count-1)-.5
					local rise = ease((t-math.abs(lane)*k.Count*k.Stagger)/k.Rise)
					angle = lane*k.Arc
					scale = rise
					tilt = k.Fold*lane
					opacity *= rise*ease((seconds-t)/k.Fade)
				elseif court then
					local rise = ease((f-k.Start-(i%3)*.035)/k.Rise)
					local burst = ease((f-k.Break)/(1-k.Break))
					angle += k.Turn*rise*amount
					dist = k.Radius + burst*k.Throw*amount
					tilt = k.Tilt + burst*k.Gap*amount
					scale = rise
					lift = k.Lift*burst*amount
					opacity *= rise*(1-burst)
				else
					local rise = ease(f/k.Fade)
					dist += rise*k.Spread*amount
					tilt = rise*.53
					scale = rise
					opacity *= rise*ease((1-f)/k.Fade)
				end
				local base = root.CFrame*CFrame.Angles(0,angle,0)*CFrame.new(0,D.Floor+lift,-dist)
				crystal(base*CFrame.Angles(-tilt,.37,0),scale,opacity)
			end
		end
	end,onCleanup)
end

return Frost
