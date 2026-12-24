-- Client-only choreography in the caster's frame. Arena combat stays authoritative.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HeroVisual = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeroVisual"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Ashfall = Config.AshfallVisual
local GuardianAttack = Config.GuardianAttackVisual
local Effects = {}
local tau = math.pi * 2
local function polar(radius, angle, height)
	return Vector3.new(math.cos(angle)*radius, height, math.sin(angle)*radius)
end

-- Each sample returns the local transform and dimensions of one moving fragment.
local styles = {
	-- Два ряда знаков поднимаются по спирали и замыкаются в печать.
	mahoraga = {count=40, color=Color3.fromRGB(255,200,119), sample=function(t,_,index)
		local outer = index <= 24
		local count = outer and 24 or 16
		local step = tau/count
		local rise = math.clamp((t-.12)/.65,0,1)
		local settle = math.clamp((t-.78)/.22,0,1)
		local turn = (outer and 1 or -1) * (t + t*t) * math.pi
		local a = turn + (index-1)*step
		local wave = math.sin(a*2 - 5*t) * (1-rise)
		local radius = (outer and 3.9 or 2.95) + wave*.39 + 1.5*settle
		local height = -2.96 + (outer and .2 or 6.36)*rise + wave*.48
		local at = polar(radius,a,height)
		local cf = CFrame.lookAt(at,at+polar(1,a+math.pi/2,0))
		local length = radius*step
		if outer then
			return cf,Vector3.new(.115,.065,length*.91)
		end
		return cf*CFrame.Angles(0,0,math.pi*.25),Vector3.new(.17,.17,length*(.22+.58*rise))
	end},
	pale_wanderer = {count=24, color=Color3.fromRGB(131,33,66), sample=function(t,_,index)
		local ring = index > 16
		local total = ring and 8 or 16
		local segment = ring and index - 17 or index - 1
		local progress = math.clamp((t-.35)/.55,0,1)
		local start = -.56 + .48 * progress
		local arc = (ring and 4.65 or 5.2) + .75 * progress
		local step = arc/total
		local angle = start + segment*step
		local radius = (ring and 2.45 or 3.15) - (ring and .80 or .30)*progress
		local offset = Vector3.new(ring and .34 or 0, .35, ring and .11 or 0)
		local a = offset + Vector3.new(math.cos(angle)*radius,math.sin(angle)*radius,0)
		local b = offset + Vector3.new(math.cos(angle+step)*radius,math.sin(angle+step)*radius,0)
		return CFrame.lookAt((a+b)*.5,b), Vector3.new(ring and .075 or .135,ring and .075 or .135,(b-a).Magnitude*1.01)
	end},
	soul_reaper = {count=16, color=Color3.fromRGB(112, 219, 189), sample=function(t,_,index)
		local blade = (index-1)/15
		local charge = math.clamp((t-.18)/.40,0,1)
		local swing = math.clamp((t-.74)/.26,0,1)
		local angle = .47 + blade*2.08 - swing*2.45
		local radius = (2.1 + 1.65*charge + 28*swing) * (.92 + .16*math.sin(blade*math.pi))
		local at = polar(radius,angle,1.1 + .85*math.sin(blade*math.pi) - 2.9*swing)
		local nextAt = at + polar(1,angle+math.pi/2,0)
		local width = .20 + .56*math.sin(blade*math.pi)
		return CFrame.lookAt(at,nextAt)*CFrame.Angles(0,0,.27*(1-swing)), Vector3.new(width,.12,radius*.14)
	end},
	void_binder = {count=42, color=Color3.fromRGB(148,110,229), sample=function(t,_,index)
		local band = math.floor((index - 1) / 14)
		local segment = (index - 1) % 14
		local settle = math.clamp((t-.53)/.41,0,1)
		local radius = (3.15 + band*.28) - .51*settle
		local angle = segment*tau/14 + settle*(band % 2 == 0 and 1 or -1)
		local tilt = CFrame.new(0,-.55,0)*CFrame.Angles(.42 + band*.72, band*.62 + settle*.5, band*.41)
		local a = tilt:PointToWorldSpace(polar(radius,angle,0))
		local b = tilt:PointToWorldSpace(polar(radius,angle+tau/14,0))
		return CFrame.lookAt((a+b)*.5,b), Vector3.new(.09,.11,(b-a).Magnitude*1.01)
	end},
	ash_hunter = {count=24, color=Color3.fromRGB(215,131,72), sample=function(t,a,index)
		local fall=math.clamp((t-.70)*4-(index%8)*.04,0,1)
		local pos=polar(1.7+2.4*math.abs(math.cos(a*3)),a,7.2-fall*7.9)
		return CFrame.new(pos+Vector3.new(fall*.9,0,-fall*1.4))*CFrame.Angles(.25,0,.25),
			Vector3.new(.06,.39+.55*fall,.13)
	end},
}

local verdict = {
	count = 28, afterImpact = .48,
	color = Color3.fromRGB(210, 147, 67),
	dust = Color3.fromRGB(132, 112, 90),
}
local lotus = {
	count = 24, afterImpact = .48,
	color = Color3.fromRGB(222, 113, 159), inner = Color3.fromRGB(255, 195, 220),
	leaf = Color3.fromRGB(101, 193, 159),
}

local guardianSeals = setmetatable({}, {__mode = "k"})
local guardianFlights = setmetatable({}, {__mode = "k"})
local guardianImpacts = setmetatable({}, {__mode = "k"})

local function counterPart(parent, color, class, material)
	local part = Instance.new(class or "Part")
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CastShadow = false
	part.Color, part.Material, part.Transparency = color, material or Enum.Material.Neon, 1
	part.Parent = parent
	return part
end

local function counterWing(fighter)
	local root = fighter.PrimaryPart
	local wing = fighter:FindFirstChild("WingR")
	return wing and wing.Position or root.CFrame:PointToWorldSpace(Vector3.new(2.4, .75, .9) * fighter:GetScale())
end

function Effects.endGuardianFlight(fighter, sequence)
	local active = guardianFlights[fighter]
	if active and (not sequence or active.sequence == sequence) then active.stop() end
end

function Effects.guardianCounterRelease(parent, fighter, target, event)
	if fighter:GetAttribute("AttackType") ~= "Magical" or not fighter.PrimaryPart or not target then return end
	local duration = event.flightDuration or 0
	local elapsed = math.max(0, Workspace:GetServerTimeNow() - event.serverTime)
	if elapsed >= duration then return end
	Effects.endGuardianFlight(fighter)
	local start = counterWing(fighter)
	local mark = target.Position + Vector3.yAxis * .55
	local direction = mark - start
	if direction.Magnitude < .05 then return end
	local shard = counterPart(parent, fighter:GetAttribute("SchoolColor"), "WedgePart")
	shard.Name = "GuardianCounterBlade"
	shard.Size = Vector3.new(.23, .52, 2.25)
	local connection
	local function stop()
		if connection then connection:Disconnect() end
		guardianFlights[fighter] = nil
		shard:Destroy()
	end
	guardianFlights[fighter] = {sequence = event.sequence, stop = stop}
	local function draw()
		local at = start:Lerp(mark, math.min(1, elapsed / duration))
		shard.CFrame = CFrame.lookAt(at, at + direction)
		shard.Transparency = .12
	end
	draw()
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed >= duration or not shard:IsDescendantOf(game) or not fighter.Parent or not target.Parent then stop(); return end
		draw()
	end)
end

local guardianAttackFlights = setmetatable({}, {__mode = "k"})

local function guardianHand(fighter, name)
	local rig = fighter:FindFirstChild("ImportedHeroRig")
	local hand = rig and rig:FindFirstChild(name == "ArmL" and "LeftHand" or "RightHand")
	if hand then return hand.Position end
	local section = fighter:FindFirstChild(name)
	if section and section:IsA("BasePart") then
		return section.CFrame:PointToWorldSpace(-Vector3.yAxis * section.Size.Y * .37)
	end
	local side = name == "ArmL" and -1 or 1
	return fighter.PrimaryPart.CFrame:PointToWorldSpace(Vector3.new(side * 1.25, 0, -.25) * fighter:GetScale())
end

local function animateStrike(holder, duration, startedAt, draw, onStop)
	local connection
	local function stop()
		if connection then connection:Disconnect() end
		holder:Destroy()
		if onStop then onStop() end
	end
	local function update()
		local age = math.max(0, Workspace:GetServerTimeNow() - startedAt)
		if age >= duration or not holder:IsDescendantOf(Workspace) then
			stop()
			return false
		end
		draw(age / duration)
		return true
	end
	if update() then connection = RunService.RenderStepped:Connect(update) end
	return stop
end

-- Серп появляется после подтверждения попадания сервером.
function Effects.reaperEcho(parent, target, event)
	local spec = Config.ReaperEcho
	local start = event.serverTime or Workspace:GetServerTimeNow()
	if Workspace:GetServerTimeNow() - start >= spec.Duration then return end
	local holder = Instance.new("Folder")
	holder.Name = "ReaperEcho"
	holder.Parent = parent
	local pieces = {}
	for i = 1, spec.Segments do pieces[i] = counterPart(holder, spec.Tint) end
	local center = target.Position
	animateStrike(holder, spec.Duration, start, function(t)
		local phase = t * (2 - t)
		local plane = CFrame.new(center + Vector3.yAxis * spec.Drift * phase)
			* CFrame.Angles(0, 0, spec.Tilt - phase * spec.Sweep)
		local function point(u)
			local angle = (u - .5) * spec.Arc
			return plane:PointToWorldSpace(Vector3.new(math.sin(angle), math.cos(angle) - 1, 0) * spec.Radius)
		end
		local a = point(0)
		for i, piece in pieces do
			local b = point(i / #pieces)
			local width = spec.Thickness * math.sin(math.pi * (i - .5) / #pieces)
			piece.CFrame = CFrame.lookAt((a + b) * .5, b)
			piece.Size = Vector3.new(width, width, (b - a).Magnitude)
			piece.Transparency = 1 - spec.Opacity * (1 - t*t)
			a = b
		end
	end)
end

local function drawEcho(pieces, frame, scale, opacity)
	for index, piece in pieces do
		local a = (index - 1) * tau / #pieces
		local b = index * tau / #pieces
		local function corner(angle)
			return frame:PointToWorldSpace(Vector3.new(math.cos(angle),
				math.sin(angle) * GuardianAttack.EchoHeight, 0) * scale)
		end
		local start, finish = corner(a), corner(b)
		piece.CFrame = CFrame.lookAt((start + finish) * .5, finish)
		piece.Size = Vector3.new(GuardianAttack.EchoThickness, GuardianAttack.EchoThickness, (finish - start).Magnitude)
		piece.Transparency = 1 - opacity
	end
end

function Effects.endGuardianAttackFlight(fighter, sequence)
	local flight = guardianAttackFlights[fighter]
	if flight and (not sequence or flight.sequence == sequence) then flight.stop() end
end

function Effects.guardianAttackRelease(parent, fighter, target, event)
	local school = fighter:GetAttribute("AttackType")
	if not fighter.PrimaryPart or (school ~= "Magical" and school ~= "Spiritual") then return end
	local duration = event.flightDuration or 0
	if duration <= 0 or Workspace:GetServerTimeNow() - event.serverTime >= duration then return end

	local tint = fighter:GetAttribute("SchoolColor")
	local start = school == "Magical" and counterWing(fighter)
		or (guardianHand(fighter, "ArmR") + guardianHand(fighter, "ArmL")) * .5
	local finish = target.Position + Vector3.yAxis * GuardianAttack.TargetHeight
	if (finish - start).Magnitude < .05 then return end

	Effects.endGuardianAttackFlight(fighter)
	local holder = Instance.new("Folder")
	holder.Name = school == "Magical" and "GuardianAttackBlade" or "GuardianAttackPalmEcho"
	holder:SetAttribute("AttackSequence", event.sequence)
	holder.Parent = parent
	local launch = CFrame.lookAt(start, finish)
	local draw
	if school == "Magical" then
		local blade = counterPart(holder, tint, "WedgePart")
		blade.Size = GuardianAttack.BladeSize
		draw = function(t)
			blade.CFrame = launch.Rotation + start:Lerp(finish, t)
			blade.Transparency = .12
		end
	else
		local front, echo = {}, {}
		for i = 1, 4 do
			front[i], echo[i] = counterPart(holder, tint), counterPart(holder, tint)
		end
		draw = function(t)
			local radius = GuardianAttack.EchoRadius * (1 + t * .46)
			local lag = math.max(0, t - GuardianAttack.EchoDelay)
			drawEcho(front, launch.Rotation + start:Lerp(finish, t), radius, .80)
			drawEcho(echo, launch.Rotation + start:Lerp(finish, lag), radius * .85, .42)
		end
	end
	local flight = {sequence = event.sequence}
	guardianAttackFlights[fighter] = flight
	flight.stop = animateStrike(holder, duration, event.serverTime, draw, function()
		guardianAttackFlights[fighter] = nil
	end)
end

function Effects.guardianAttackImpact(parent, fighter, target, event)
	Effects.endGuardianAttackFlight(fighter, event.sequence)
	local school = fighter:GetAttribute("AttackType")
	local age = Workspace:GetServerTimeNow() - event.serverTime
	if not target or age >= GuardianAttack.ImpactDuration
		or event.blocked or event.countered or event.clash or event.astral then return end
	local tint = fighter:GetAttribute("SchoolColor")
	local root = fighter.PrimaryPart
	if not root then return end
	local contact = target.Position + Vector3.yAxis * GuardianAttack.TargetHeight
	local delta = contact - root.Position
	local axis = delta.Magnitude > .05 and delta.Unit or root.CFrame.LookVector
	local plane = CFrame.lookAt(contact, contact + axis)
	local holder = Instance.new("Folder")
	holder.Name = "GuardianAttackImpact_" .. school
	holder:SetAttribute("AttackSequence", event.sequence)
	holder.Parent = parent

	local physical = school == "Physical"
	local sweep, hand
	if physical then
		hand = guardianHand(fighter, "ArmL")
		sweep = counterPart(holder, tint, "WedgePart")
	end
	local center = physical and target.Position - Vector3.yAxis * GuardianAttack.GroundOffset or contact
	local pieces = {}
	local count = school == "Spiritual" and 4 or GuardianAttack.ImpactCount
	for index = 1, count do
		pieces[index] = counterPart(holder, physical and GuardianAttack.ChipColor or tint,
			school == "Magical" and "WedgePart" or nil, physical and Enum.Material.Slate or nil)
	end
	animateStrike(holder, GuardianAttack.ImpactDuration, event.serverTime, function(t)
		local fade = 1 - (1 - t)^2
		if sweep then
			sweep.CFrame = (plane.Rotation + hand + axis * t) * CFrame.Angles(0, 0, t * 1.25)
			sweep.Size = GuardianAttack.SweepSize * (1 + t * .35)
			sweep.Transparency = .26 + fade * .74
		end
		if school == "Spiritual" then
			drawEcho(pieces, plane, GuardianAttack.EchoRadius * (1.3 + t * 1.7), (1 - fade) * .76)
			return
		end
		for i, piece in pieces do
			local angle = i * tau / count
			local radius = .22 + GuardianAttack.ImpactSpread * t
			local offset = physical and polar(radius, angle, .12 + 2.1 * t * (1 - t))
				or plane:VectorToWorldSpace(Vector3.new(math.cos(angle) * radius, math.sin(angle) * radius, -t))
			piece.CFrame = CFrame.new(center + offset) * CFrame.Angles(angle + t, angle * .72, t * 4)
			piece.Size = GuardianAttack.ChipSize * (1 + i / count)
			piece.Transparency = fade
		end
	end)
end

local guardianCounterNames = {
	Magical = "GuardianCounterFracture",
	Physical = "GuardianCounterGroundbreak",
	Spiritual = "GuardianCounterEcho",
}

function Effects.clearGuardianCounter(fighter)
	Effects.endGuardianFlight(fighter)
	local active = guardianImpacts[fighter]
	if active then active() end
end

function Effects.guardianCounterImpact(parent, fighter, target, event)
	Effects.endGuardianFlight(fighter, event.sequence)
	local root = fighter.PrimaryPart
	if not root or not target then return end
	local school = fighter:GetAttribute("AttackType")
	local name = guardianCounterNames[school]
	local duration = .39
	local elapsed = math.max(0, Workspace:GetServerTimeNow() - event.serverTime)
	if not name or elapsed >= duration then return end
	local previous = guardianImpacts[fighter]
	if previous then previous() end
	local physical = school == "Physical"
	local magical = school == "Magical"
	local color = fighter:GetAttribute("SchoolColor")
	local holder = Instance.new("Folder")
	holder.Name = name
	holder.Parent = parent
	local start = counterWing(fighter)
	local center = target.Position + Vector3.yAxis * .55
	local offset = center - root.Position
	local normal = offset.Magnitude > .05 and offset.Unit or root.CFrame.LookVector
	local mark = center - normal * (magical and .67 or physical and .98 or 1.65)
	local frame = CFrame.lookAt(mark, mark + normal)
	local pieces = table.create(8)
	for i = 1, 8 do
		local debris = physical and i > 2
		pieces[i] = counterPart(holder, debris and Color3.fromRGB(178, 138, 98) or color,
			(physical or magical) and "WedgePart" or nil, debris and Enum.Material.Slate or nil)
	end
	local function draw()
		local t = math.clamp(elapsed / duration, 0, 1)
		local fade = 1 - (1 - t)^1.55 * ((event.damage or 0) > 0 and .96 or .52)
		for i, piece in pieces do
			local a = (i - 1) * tau / 8
			if magical then
				if i == 1 then
					local tail = mark:Lerp(start, math.max(.06, .86 - t * 1.7))
					local delta = mark - tail
					piece.CFrame = CFrame.lookAt((mark + tail) * .5, (mark + tail) * .5 + normal)
					piece.Size = Vector3.new(.15, .26 * (1 - t) + .04, math.max(.02, delta.Magnitude))
					piece.Transparency = math.max(fade, math.min(1, .18 + t * 1.9))
				else
					local drift = frame:VectorToWorldSpace(Vector3.new(math.cos(a), math.sin(a), .28 + .07 * (i % 3)))
					local at = mark + drift * (.18 + t * 2.25)
					piece.CFrame = CFrame.lookAt(at, at + drift) * CFrame.Angles(0, 0, a + t * 3)
					piece.Size = Vector3.new(.075, .19, .45 + .22 * (i % 3))
					piece.Transparency = fade
				end
			elseif physical then
				local floor = mark - Vector3.yAxis * (target.Size.Y * .5 + 2.25)
				if i <= 2 then
					local sweep = frame.RightVector * (i == 1 and 1 or -1) + Vector3.yAxis * .72
					local at = mark + sweep * (.35 + t * 1.25)
					piece.CFrame = CFrame.lookAt(at, at + sweep)
					piece.Size = Vector3.new(.18, .58 - .21 * t, 1.85 + t * .85)
				else
					local at = floor + polar(.31 + t * (2.1 + (i % 3) * .41), a, .09 + 2.9 * t * (1 - t))
					piece.CFrame = CFrame.new(at) * CFrame.Angles(a + t * 4, a * .58, t * 3)
					piece.Size = Vector3.new(.32, .24, .45) * (.8 + .18 * (i % 3))
				end
				piece.Transparency = fade
			else
				local band = i > 4 and 1 or 0
				local phase = math.clamp(t - band * .15, 0, 1)
				local angle = ((i - 1) % 4) * math.pi / 2
				local size = .82 + phase * .83 + band * .31
				local plane = frame * CFrame.new(0, 0, .21 - phase * .45 + band * .30) * CFrame.Angles(0, .62, 0)
				local function corner(theta)
					return plane:PointToWorldSpace(Vector3.new(math.cos(theta) * size, math.sin(theta) * size * 1.55, 0))
				end
				local p0, p1 = corner(angle), corner(angle + math.pi / 2)
				piece.CFrame = CFrame.lookAt((p0 + p1) * .5, p1)
				piece.Size = Vector3.new(.075, .095, (p1 - p0).Magnitude * .92)
				piece.Transparency = band > 0 and math.max(fade, 1 - math.clamp((t - .05) * 7, 0, .67)) or fade
			end
		end
	end
	draw()
	local connection
	local function stop()
		if connection then connection:Disconnect() end
		guardianImpacts[fighter] = nil
		holder:Destroy()
	end
	guardianImpacts[fighter] = stop
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed >= duration or not holder:IsDescendantOf(game) then
			stop()
			return
		end
		draw()
	end)
end

-- Створки растут от центра. При парировании вспыхивает только сектор удара.
function Effects.guardianWard(parent, fighter, age, source, grantor)
	local data = Config.GuardianWardVisual
	local root = fighter.PrimaryPart
	local duration = source and data.ParryLifetime or data.Lifetime
	if not root or age >= duration then return function() end end
	local reduced = game:GetService("GuiService").ReducedMotionEnabled
	local count = source and math.ceil(data.Panels / 2) or data.Panels
	local step = data.Arc / data.Panels
	local half = (count - 1) / 2
	local tint = (grantor or fighter):GetAttribute("SchoolColor") or data.Brass
	local light = tint:Lerp(Color3.new(1,1,1),.18)
	local horizon = source and (source.Position-root.Position)*Vector3.new(1,0,1)
	local folder = Instance.new("Folder")
	folder.Name = source and "ParryPetals" or "AdaptiveWard"
	folder.Parent = parent
	local leaves = {}
	for i=1,count do
		leaves[i] = {
			counterPart(folder, data.Midnight:Lerp(tint,.44),nil,Enum.Material.SmoothPlastic),
			counterPart(folder, light), counterPart(folder, data.Brass,nil,Enum.Material.Metal),
			counterPart(folder, tint), counterPart(folder, light),
			counterPart(folder, tint), counterPart(folder, tint,nil,Enum.Material.Metal),
		}
	end
	local function draw()
		local scale = fighter:GetAttribute("BattleScale") or 1
		local t = age/duration
		local fade = math.clamp((1-t)/data.Fade,0,1)
		local axis = horizon and horizon.Magnitude > .01 and CFrame.lookAt(root.Position,root.Position+horizon) or root.CFrame
		local radius = data.Radius*scale
		local width = 2*radius*math.tan(step*.5)
		for index, parts in leaves do
			local offset = index-1-half
			local f = math.abs(offset)/half
			local phase = reduced and 1 or 1-(1-math.clamp(t/data.Open-f*.46,0,1))^3
			local strength = phase*fade
			local h = data.Height*scale*(1-.46*f)*(.12+.88*phase)
			local center = axis * CFrame.Angles(0,offset*step,0) * CFrame.new(0,-.55*scale,-radius)
			local rim = data.Rim*scale
			local plate,top,base,left,gem,right,inset = table.unpack(parts)
			plate.Size = Vector3.new(width*.95,h,rim)
			plate.CFrame = center
			plate.Transparency = 1-strength*(source and .54 or .42)
			top.Size = Vector3.new(width*.95,rim*.68,rim)
			top.CFrame = center*CFrame.new(0,h*.5,0)
			top.Transparency = 1-strength*.8
			base.Size = Vector3.new(width,rim*1.35,rim)
			base.CFrame = center*CFrame.new(0,-h*.5,0)
			base.Transparency = 1-strength*.8
			-- Две наклонные грани сходятся в клин под ромбовидной вставкой.
			local rise = .24*h
			local halfWidth = width*.46
			local diagonal = Vector3.new(rim*.82,math.sqrt(halfWidth^2+rise^2),rim)
			local angle = math.atan2(halfWidth,rise)
			left.Size,right.Size = diagonal,diagonal
			left.CFrame = center*CFrame.new(-halfWidth*.5,-h*.25,0)*CFrame.Angles(0,0,angle)
			right.CFrame = center*CFrame.new(halfWidth*.5,-h*.25,0)*CFrame.Angles(0,0,-angle)
			left.Transparency = 1-strength*.9
			right.Transparency = left.Transparency
			local size = width*(offset==0 and .51 or .32)
			gem.Size = Vector3.new(size,size,rim*1.6)
			gem.CFrame = center*CFrame.new(0,h*.1,0)*CFrame.Angles(0,0,math.pi/4)
			gem.Transparency = 1-strength*.9
			inset.Size = Vector3.new(size*.67,size*.67,rim*2.15)
			inset.CFrame = gem.CFrame
			inset.Transparency = 1-strength
		end
	end
	local connection
	local function stop()
		if not connection then return end
		connection:Disconnect()
		connection = nil
		folder:Destroy()
	end
	connection = RunService.RenderStepped:Connect(function(dt)
		age += dt
		if age >= duration or not folder:IsDescendantOf(game) or not root.Parent then stop() else draw() end
	end)
	draw()
	return stop
end

function Effects.syncGuardianSeal(fighter, endsAt)
	local active = guardianSeals[fighter]
	if active and active.endsAt == endsAt then return end
	if active then active.stop() end
	local root = fighter.PrimaryPart
	if not root or not endsAt or endsAt <= Workspace:GetServerTimeNow() then return end

	local holder = Instance.new("Folder")
	holder.Name = "AdaptationSeal"
	holder.Parent = fighter
	local before = Workspace:GetServerTimeNow()
	local spirit = fighter:GetAttribute("AttackType") == "Spiritual"
	local tint = fighter:GetAttribute("SchoolColor") or Color3.fromRGB(141, 207, 255)
	local segmentCount = 12
	local pieces = table.create(segmentCount * 2)
	for i = 1, segmentCount * 2 do
		local piece = Instance.new("Part")
		piece.Anchored, piece.CanCollide, piece.CanTouch, piece.CanQuery = true, false, false, false
		piece.CastShadow = false
		piece.Material = Enum.Material.Neon
		piece.Color = tint
		piece.Transparency = 1
		piece.Parent = holder
		pieces[i] = piece
	end
	local state = {endsAt = endsAt}
	local connection
	function state.stop()
		if connection then connection:Disconnect() end
		guardianSeals[fighter] = nil
		holder:Destroy()
	end
	guardianSeals[fighter] = state
	connection = RunService.RenderStepped:Connect(function()
		local now = Workspace:GetServerTimeNow()
		local remaining = endsAt - now
		if remaining <= 0 or not holder:IsDescendantOf(game) or not root.Parent then state.stop(); return end
		local elapsed = now - before
		local close = math.clamp(elapsed / .24, 0, 1)
		local glow = math.min(close, remaining / .42, 1)
		local scale = fighter:GetAttribute("BattleScale") or fighter:GetScale()
		local frame = root.CFrame
		for i, piece in pieces do
			local upper = i > segmentCount
			local step = tau / segmentCount
			local angle = (i - 1) * step + (upper and step * .5 or 0) + elapsed * (upper and -.32 or .26)
			local sweep = step * (spirit and .60 or .83) * close
			local radius = (upper and 2.16 or 2.58) * scale
			local height = ((upper and 1.28 or -1.05) + math.sin(angle * 2) * (spirit and .31 or .16)) * scale
			local a = frame:PointToWorldSpace(polar(radius, angle, height))
			local b = frame:PointToWorldSpace(polar(radius, angle + math.max(sweep, .01), height))
			piece.CFrame = CFrame.lookAt((a + b) * .5, b)
			piece.Size = Vector3.new(.045, upper and .09 or .14, (b - a).Magnitude)
			piece.Transparency = 1 - glow * (upper and .61 or .78)
		end
	end)
end

local reaperStyles = {
	Strike = {name = "ReaperSeal", count = 12, color = Color3.fromRGB(125, 218, 183)},
	DisarmStrike = {name = "ReaperChain", count = 32, color = Color3.fromRGB(111, 143, 156)},
	ManaBurn = {name = "ReaperManaSparks", count = 7, color = Color3.fromRGB(121, 218, 245)},
}
local reaperCasts = setmetatable({}, {__mode = "k"})

function Effects.cancelReaperSkill(actor, sequence)
	local active = reaperCasts[actor]
	if active and (sequence == nil or active.sequence == sequence) then active.stop() end
end

function Effects.reaperSkill(parent, actor, victim, kind, impactTime, age, sequence)
	local style = reaperStyles[kind]
	local source, target = actor.PrimaryPart, victim
	if not style or not source or not target or impactTime < 0 then return end
	local isChain = kind == "DisarmStrike"
	local elapsed = math.max(0, age or 0)
	local tail = isChain and .30 or .33
	if elapsed >= impactTime + tail then return end
	Effects.cancelReaperSkill(actor)
	local folder = Instance.new("Folder")
	folder.Name = style.name
	folder.Parent = parent
	local pieces = table.create(style.count)
	for i = 1, style.count do
		local piece = Instance.new("Part")
		piece.Anchored, piece.CanCollide, piece.CanTouch, piece.CanQuery = true, false, false, false
		piece.CastShadow = false
		piece.Material = isChain and Enum.Material.Metal or Enum.Material.Neon
		piece.Color = style.color
		piece.Transparency = 1
		piece.Parent = folder
		pieces[i] = piece
	end
	local state = {sequence = sequence}
	local connection
	function state.stop()
		if reaperCasts[actor] == state then reaperCasts[actor] = nil end
		if connection then connection:Disconnect() end
		folder:Destroy()
	end
	reaperCasts[actor] = state
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed >= impactTime + tail or not folder:IsDescendantOf(game) or not source.Parent or not target.Parent then
			state.stop()
			return
		end
		local progress = impactTime > 0 and math.clamp(elapsed / impactTime, 0, 1) or 1
		local fade = math.clamp((elapsed - impactTime) / tail, 0, 1)
		local origin = source.CFrame:PointToWorldSpace(Vector3.new(-1.06, .42, -.85))
		local mark = target.Position + Vector3.yAxis * .42
		local direction = mark - origin
		local basis = CFrame.lookAt(origin, direction.Magnitude > .01 and mark or origin + source.CFrame.LookVector)
		if isChain then
			local reach = progress ^ .72
			local length = direction.Magnitude * reach
			local linkLength = math.clamp(length / 8, .36, 5.4)
			for index, piece in pieces do
				local link = math.floor((index - 1) / 4)
				local bar = (index - 1) % 4
				local u = (link + .5) / 8
				local frame = basis * CFrame.new(0, math.sin(u * math.pi) * (-1.6 + 1.45 * progress), -length * u)
					* CFrame.Angles(0, 0, link * math.pi / 2)
				local width = .30 + .10 * (1 - progress)
				if bar < 2 then
					piece.Size = Vector3.new(.115, .12, linkLength * .82)
					piece.CFrame = frame * CFrame.new(bar == 0 and -width or width, 0, 0)
				else
					piece.Size = Vector3.new(width * 2, .12, .13)
					piece.CFrame = frame * CFrame.new(0, 0, linkLength * (bar == 2 and -.41 or .41))
				end
				piece.Transparency = 1 - math.clamp(progress * 7 - u * .55, 0, 1) * (1 - fade)^2
			end
		elseif kind == "ManaBurn" then
			for i, piece in pieces do
				local u = math.clamp((progress - (i - 1) * .047) / .70, 0, 1)
				local at = mark:Lerp(origin, u) + polar(math.sin(u * math.pi) * .62, i * 2.4 + u * 8, math.sin(u * math.pi) * 1.27)
				piece.Size = Vector3.new(.095, .095, .56)
				piece.CFrame = CFrame.lookAt(at, at - basis.LookVector)
				piece.Transparency = 1 - math.sin(u * math.pi)^.38 * (1 - fade)
			end
		else
			local plane = CFrame.lookAt(mark, mark - basis.LookVector)
			for i, piece in pieces do
				local radius = (i <= 8 and 1.35 or .70) + fade * .42
				local sides = i <= 8 and 8 or 4
				local angle = (i - 1) * tau / sides + progress * .45
				local point = Vector3.new(math.cos(angle) * radius, math.sin(angle) * radius, 0)
				local nextPoint = Vector3.new(math.cos(angle + tau / sides) * radius, math.sin(angle + tau / sides) * radius, 0)
				local center = plane:PointToWorldSpace((point + nextPoint) / 2)
				piece.Size = Vector3.new(.08, .08, (nextPoint - point).Magnitude * .92)
				piece.CFrame = CFrame.lookAt(center, plane:PointToWorldSpace(nextPoint))
				local glow = progress < 1 and .45 * progress or 1 - fade
				piece.Transparency = 1 - glow
			end
		end
	end)
end

local function attackPetal(parent, size)
	local part = Instance.new("Part")
	part.Size = Vector3.one
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = lotus.inner
	part.Transparency = 1
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = size
	mesh.Parent = part
	part.Parent = parent
	return part
end

function Effects.wandererImpact(parent, actor, victim, kind, event)
	local source = actor.PrimaryPart
	if not source or not victim then return end
	local dusk = kind == "ManaBurn"
	local stream = dusk and (event.manaBurned or 0) > 0 or not dusk and (event.healed or 0) > 0
	local strike = kind ~= "Attack" and (event.damage or 0) > 0
	if not stream and not strike then return end
	local elapsed = event.serverTime and math.max(0, Workspace:GetServerTimeNow() - event.serverTime) or 0
	local duration = .42
	if elapsed >= duration then return end
	local holder = Instance.new("Folder")
	holder.Name = dusk and "WandererMana" or stream and "WandererBlood" or "WandererSlash"
	holder.Parent = parent
	local color = dusk and Color3.fromRGB(126, 181, 250) or Color3.fromRGB(226, 65, 103)
	local pieces = {}
	for i = 1, (stream and 7 or 0) do
		local piece = attackPetal(holder, Vector3.new(.115, .072, .67))
		piece.Color = color
		pieces[i] = piece
	end
	local slash = strike and attackPetal(holder, Vector3.new(.07, .13, 2.45))
	if slash then slash.Color = color end
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed >= duration or not holder:IsDescendantOf(game) or not source.Parent or not victim.Parent then
			connection:Disconnect()
			holder:Destroy()
			return
		end
		local mark = victim.Position + Vector3.yAxis * .55
		local palm = source.CFrame:PointToWorldSpace(Vector3.new(-.92, .36, -.56))
		local towards = palm - mark
		local normal = towards.Magnitude > .01 and towards.Unit or source.CFrame.LookVector
		local side = normal:Cross(Vector3.yAxis)
		if slash then
			local diagonal = side * .74 + Vector3.yAxis * .63
			slash.CFrame = CFrame.lookAt(mark, mark + diagonal)
			slash.Transparency = math.clamp(elapsed / .18, 0, 1)
		end
		for i, piece in pieces do
			local t = math.clamp((elapsed - (i-1)*.025) / .25, 0, 1)
			local lift = math.sin(math.pi * t)
			local curve = side * (lift * (.34+.05*i)) + Vector3.yAxis * (lift * .73)
			local at = mark:Lerp(palm, t) + curve
			piece.CFrame = CFrame.lookAt(at, at + normal)
			piece.Transparency = 1 - math.sin(t * math.pi)^.35
		end
	end)
end

function Effects.voidImpact(parent, source, target, kind, event)
	if not source or not target then return end
	local preview = parent:IsA("WorldModel")
	local ward = kind == "VoidWard"
	local knot = kind == "DisarmStrike"
	local duration = ward and .62 or knot and (event.disarmFor or 0) or (event.manaBurned or 0) > 0 and .39 or 0
	local elapsed = event.serverTime and math.max(0, Workspace:GetServerTimeNow() - event.serverTime) or 0
	if duration <= elapsed then return end
	local holder = Instance.new("Folder")
	holder.Name = ward and "VoidShield" or knot and "VoidKnot" or "VoidManaSparks"
	holder.Parent = parent
	local count = ward and 4 or knot and 16 or 6
	local pieces = table.create(count)
	for i = 1, count do
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		part.CastShadow = false
		part.Material = ward and Enum.Material.Glass or Enum.Material.Neon
		part.Color = ward and Color3.fromRGB(141, 161, 231) or knot and Color3.fromRGB(167, 107, 233) or Color3.fromRGB(165, 206, 251)
		part.Transparency = 1
		part.Parent = holder
		pieces[i] = part
	end
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed >= duration or not holder:IsDescendantOf(game) or not target.Parent
			or (not preview and target.Transparency >= .98) then
			connection:Disconnect()
			holder:Destroy()
			return
		end
		local t = elapsed / duration
		local center = target.Position - Vector3.yAxis * .6
		local fade = math.min(1, elapsed * 14, (duration - elapsed) * 7)
		local innerPlane, outerPlane, knotRadius, knotTransparency
		if knot then
			-- The eight segments of each ring share its plane and fade.
			local origin = CFrame.new(center)
			local turn = .5 * elapsed
			innerPlane = origin * CFrame.Angles(.45, turn, 0)
			outerPlane = origin * CFrame.Angles(.45 + 1.08, turn, .41)
			knotRadius = 1.72 + .62 * math.exp(-7 * elapsed)
			knotTransparency = 1 - fade * (elapsed < .24 and .68 or .38)
		end
		for i, piece in pieces do
			if ward then
				local angle = i * tau / 4 + .44 + t * .6
				local at = center + polar(1.05 + t * 1.15, angle, -.8 + t*.7)
				piece.CFrame = CFrame.lookAt(at, center + Vector3.yAxis*.3) * CFrame.Angles(.45,-.08,.18)
				piece.Size = Vector3.new(1.05, 2.15, .12)
				piece.Transparency = 1 - fade * .67
			elseif knot then
				local angle = (i - 1) % 8 * tau / 8 + .6 * elapsed
				local plane = if i <= 8 then innerPlane else outerPlane
				local a = plane:PointToWorldSpace(polar(knotRadius,angle,0))
				local b = plane:PointToWorldSpace(polar(knotRadius,angle+tau/8,0))
				piece.CFrame = CFrame.lookAt((a+b)*.5,b)
				piece.Size = Vector3.new(.075,.075,(b-a).Magnitude)
				piece.Transparency = knotTransparency
			elseif source.Parent then
				local u = math.clamp((elapsed - (i-1)*.025)/.23,0,1)
				local hand = source.CFrame:PointToWorldSpace(Vector3.new(-.88,.5,-.7))
				local direction = hand - center
				if direction.Magnitude < .01 then direction = source.CFrame.LookVector end
				local at = center:Lerp(hand,u) + Vector3.yAxis * (math.sin(u*math.pi) * (.8 + i*.12))
				piece.CFrame = CFrame.lookAt(at, at + direction)
				piece.Size = Vector3.new(.14,.14,.53)
				piece.Transparency = 1 - math.sin(u*math.pi)^.35
			end
		end
	end)
end

local lotusCasts = setmetatable({}, {__mode = "k"})
function Effects.cancelLotusCast(fighter, sequence)
	local cast = lotusCasts[fighter]
	if cast and (sequence == nil or cast.sequence == sequence) then cast.clear() end
end

function Effects.lotusCast(parent, fighter, kind, impactIn, age, sequence)
	local root = fighter.PrimaryPart
	local moon = kind == "HealTeam"
	local ward = kind == "ShieldTeam"
	local elapsed = math.max(0, age or 0)
	local tail = moon and .29 or .23
	if not root or impactIn <= 0 or elapsed >= impactIn + tail then return end
	Effects.cancelLotusCast(fighter)
	local holder = Instance.new("Folder")
	holder.Name = moon and "LotusMoonDisk" or ward and "LotusWardBud" or "LotusHealingBud"
	holder.Parent = parent
	local pieces = {}
	if moon then
		for i = 1, 2 do
			local disc = Instance.new("Part")
			disc.Shape = Enum.PartType.Cylinder
			disc.Anchored, disc.CanCollide, disc.CanTouch, disc.CanQuery = true, false, false, false
			disc.CastShadow = false
			disc.Material = Enum.Material.Neon
			disc.Color = i == 1 and Color3.fromRGB(205, 218, 253) or Color3.fromRGB(251, 213, 237)
			disc.Transparency = 1
			disc.Parent = holder
			pieces[i] = disc
		end
	else
		for i = 1, 5 do
			local petal = attackPetal(holder, Vector3.new(.23, .62, .13))
			local tones = ward and Config.LotusBud.Ward or Config.LotusBud.Heal
			petal.Material = Enum.Material.SmoothPlastic
			petal.Color = tones[(i-1) % #tones + 1]
			pieces[i] = petal
		end
	end
	local connection
	local cast = {sequence = sequence}
	function cast.clear()
		if lotusCasts[fighter] == cast then lotusCasts[fighter] = nil end
		if connection then connection:Disconnect() end
		holder:Destroy()
	end
	lotusCasts[fighter] = cast
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed >= impactIn + tail or not holder:IsDescendantOf(game) or not root.Parent then cast.clear(); return end
		local wind = math.clamp(elapsed / impactIn, 0, 1)
		local fade = math.clamp((elapsed - impactIn) / tail, 0, 1)
		local lift = 1 - (1 - wind)^2
		local opacity = math.min(1, wind * 5) * (1 - fade)^2
		local height = moon and .25 + 2.45 * lift or ward and .30 + .55 * lift or -.68 + .46 * lift
		local origin = root.CFrame * CFrame.new(0, height, moon and -1.12 or -1.28)
		local rig = fighter:FindFirstChild("ImportedHeroRig")
		local left = rig and rig:FindFirstChild("LeftHand")
		local right = rig and rig:FindFirstChild("RightHand")
		if left and right then
			local center = (left.Position + right.Position) * .5
			origin = root.CFrame.Rotation + center + root.CFrame.LookVector * right.Size.Z
			if moon then origin += Vector3.yAxis * right.Size.Y * lift end
		end
		if moon then
			local viewport = parent:FindFirstAncestorOfClass("ViewportFrame")
			local camera = viewport and viewport.CurrentCamera or Workspace.CurrentCamera
			if camera then
				local view = camera.CFrame.Position - origin.Position
				if view.Magnitude > .01 then
					origin = CFrame.lookAt(origin.Position, camera.CFrame.Position)
				end
			end
		end
		for i, piece in pieces do
			if moon then
				local diameter = (.65 + .95 * lift + .40 * fade) * (i == 1 and 1 or .79)
				piece.Size = Vector3.new(.07, diameter, diameter)
				piece.CFrame = origin * CFrame.new(0, i == 2 and .06 or 0, i == 2 and -.06 or 0)
					* CFrame.Angles(0, math.pi / 2, -.24 + .18 * lift)
			else
				local angle = i * tau / #pieces
				local open = math.clamp((wind - .5) * 2, 0, 1)
				local spread = ward and .54 or .36
				piece.CFrame = origin * CFrame.new(polar(.08 + spread * open, angle, .15))
					* CFrame.Angles(0, -angle, -.2 - .84 * open)
			end
			piece.Transparency = 1 - opacity * (moon and i == 1 and .45 or .85)
		end
	end)
end

local lotusFlights = setmetatable({}, {__mode = "k"})
function Effects.endLotusFlight(fighter, sequence)
	local state = lotusFlights[fighter]
	if state and state.sequence == sequence then state.clear() end
end

function Effects.lotusFlight(arena, fighter, target, event)
	local root = fighter.PrimaryPart
	local duration = event.flightDuration
	if not root or duration <= 0 or Workspace:GetServerTimeNow() - event.serverTime >= duration then return end
	local previous = lotusFlights[fighter]
	if previous then
		if previous.sequence >= event.sequence then return end
		previous.clear()
	end
	local arm
	for _, part in fighter:GetChildren() do
		if part:IsA("MeshPart") and part.Name == "ArmR" then
			arm = part
			break
		end
	end
	local rig = fighter:FindFirstChild("ImportedHeroRig")
	arm = (rig and rig:FindFirstChild("RightHand")) or arm or fighter:FindFirstChild("ArmR")
	local from = arm and arm.CFrame:PointToWorldSpace(Vector3.new(0, -arm.Size.Y * .42, 0))
		or root.CFrame:PointToWorldSpace(Vector3.new(1.05, .6, -.9))
	local holder = Instance.new("Folder")
	holder.Name = "LotusPetalFlight"
	holder.Parent = arena
	local petal = attackPetal(holder, Vector3.new(.42, .12, 1.15))
	local connection
	local state = {sequence = event.sequence}
	function state.clear()
		if lotusFlights[fighter] == state then lotusFlights[fighter] = nil end
		if connection then connection:Disconnect() end
		holder:Destroy()
	end
	lotusFlights[fighter] = state
	local function draw()
		local t = math.clamp((Workspace:GetServerTimeNow() - event.serverTime) / duration, 0, 1)
		if t >= 1 or not holder:IsDescendantOf(game) or not target:IsDescendantOf(arena) or not fighter:IsDescendantOf(arena) then
			state.clear()
			return
		end
		local destination = target.Position + Vector3.yAxis * .38
		local position = from:Lerp(destination, t) + Vector3.yAxis * (math.sin(t * math.pi) * .78)
		local direction = destination - from + Vector3.yAxis * (.78 * math.pi * math.cos(t * math.pi))
		if direction.Magnitude < .01 then direction = root.CFrame.LookVector end
		petal.CFrame = CFrame.lookAt(position, position + direction) * CFrame.Angles(0, 0, t * 5)
		petal.Transparency = 0
	end
	connection = RunService.RenderStepped:Connect(draw)
	draw()
end

function Effects.lotusImpact(arena, target)
	local holder = Instance.new("Folder")
	holder.Name = "LotusPetalImpact"
	holder.Parent = arena
	local petals = table.create(5)
	for index = 1, 5 do petals[index] = attackPetal(holder, Vector3.new(.17, .055, .60)) end
	local center = target.Position + Vector3.yAxis * .38
	local elapsed = 0
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		local t = elapsed / .28
		if t >= 1 or not holder:IsDescendantOf(game) then
			connection:Disconnect()
			holder:Destroy()
			return
		end
		for i, petal in petals do
			local angle = i * tau / #petals
			local at = center + polar(.2 + t * 1.72, angle, .87 * math.sin(t * math.pi * .78))
			petal.CFrame = CFrame.lookAt(at, at + polar(1, angle, .5)) * CFrame.Angles(0, 0, t * 3)
			petal.Transparency = t
		end
	end)
end

function Effects.lotusPulse(parent, root, kind, age)
	local ward = kind == "LotusWard"
	local elapsed = math.max(0, age or 0)
	local duration = ward and .68 or .39
	if not root or elapsed >= duration then return end
	local holder = Instance.new("Folder")
	holder.Name = ward and "LotusWard" or "LotusHealingPulse"
	holder.Parent = parent
	local petals = table.create(5)
	for i = 1, 5 do
		local petal = Instance.new("Part")
		petal.Anchored, petal.CanCollide, petal.CanTouch, petal.CanQuery = true, false, false, false
		petal.CastShadow = false
		petal.Transparency = 1
		petal.Size = Vector3.one
		petal.Color = ward and Color3.fromRGB(196, 132, 212)
			or kind == "HealTeam" and Color3.fromRGB(209, 218, 243) or lotus.inner
		petal.Material = ward and Enum.Material.Glass or Enum.Material.Neon
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Scale = ward and Vector3.new(.69, 1.68, .18) or Vector3.new(.23, .065, .91)
		mesh.Parent = petal
		petal.Parent = holder
		petals[i] = petal
	end
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed >= duration or not root.Parent or not holder:IsDescendantOf(game) then
			connection:Disconnect()
			holder:Destroy()
			return
		end
		local progress = elapsed / duration
		local center = root.Position + Vector3.yAxis * (ward and -1.35 + .52 * progress or -1.9 + 1.65 * progress)
		local radius = ward and 1.15 + 1.02 * progress or .6 + 1.85 * progress
		for i, petal in petals do
			local angle = i * tau / #petals + .38 * progress
			local at = center + polar(radius, angle, 0)
			local frame = CFrame.lookAt(at, at + polar(1, angle, .23))
			petal.CFrame = ward and frame * CFrame.Angles(-.55 * progress, 0, 0) or frame
			petal.Transparency = 1 - (ward and .74 or 1) * math.min(1, progress * 8) * (1 - progress)^1.2
		end
	end)
end

local function drawLotus(piece, index, rootFrame, elapsed, seconds, allies)
	local phase = math.clamp(elapsed / seconds, 0, 1)
	local tail = math.clamp((elapsed - seconds) / lotus.afterImpact, 0, 1)
	if index > 18 then
		local slot = index - 19
		local ally = allies[math.floor(slot / 3) + 1]
		if not ally or not ally.Parent or ally.Transparency >= .98 then piece.Transparency = 1 return end
		local travel = math.clamp((phase - .55 - (slot % 3) * .043) / .34, 0, 1)
		local origin = rootFrame:PointToWorldSpace(Vector3.new(0, -2.6, -.35))
		local at = origin:Lerp(ally.Position, travel) + Vector3.yAxis * (math.sin(travel * math.pi) * 2.8)
		piece.CFrame = CFrame.lookAt(at, at + rootFrame.RightVector)
		piece.PetalMesh.Scale = Vector3.new(.23, .065, .54) * (1 + tail * 1.4)
		piece.Transparency = 1 - math.clamp((phase - .53) * 8, 0, .7) * (1 - tail)
		return
	end
	local inner = index > 10
	local layerIndex = inner and index - 11 or index - 1
	local angle = layerIndex * tau / (inner and 8 or 10) + (inner and .24 or 0)
	local open = math.clamp((phase - (inner and .18 or .27)) / .47, 0, 1)
	open = open * open * (3 - 2 * open)
	local radius = (inner and 1.52 or 2.68) * (.22 + .78 * open) + tail * .45
	local height = -2.64 + (inner and .38 or .16) + tail * .36
	local center = polar(radius, angle, height)
	local tilt = (1 - open) * 1.0 + (inner and .34 or .12) + tail * .20
	piece.CFrame = rootFrame * CFrame.lookAt(center, center + polar(1, angle, 0)) * CFrame.Angles(tilt, 0, 0)
	piece.PetalMesh.Scale = Vector3.new(inner and .82 or 1.17, .17, inner and 1.78 or 2.46) * (.38 + open * .62 + tail * .13)
	local pulse = math.max(0, (phase - .87) / .13) * .18
	piece.Transparency = 1 - math.clamp((phase - .12) * 3, 0, .64 + pulse) * (1 - tail)^2
end

local ironData = require(script.Parent:WaitForChild("WardenSigilData"))
local function drawVerdict(piece, index, rootFrame, elapsed, seconds, preview)
	local phase = math.clamp(elapsed / seconds, 0, 1)
	local impact = (elapsed - seconds) / verdict.afterImpact
	local angle = (index - 1) * tau / 20
	local origin = preview and Vector3.new(0,-3.04,0) or Vector3.new(2.15, -3.04, -.6)
	local size, frame, opacity
	if index <= 20 then
		local radius = if impact >= 0 then 1.25 + (preview and ironData.PreviewWave or 19) * impact
			else 1.25 + 2.8 * (1 - phase) * (preview and ironData.PreviewRing or 1)
		frame = CFrame.new(origin + polar(radius, angle, 0)) * CFrame.Angles(0, -angle, 0)
		size = Vector3.new(.12 + .22 * math.max(0, impact), .045, radius * .28)
		opacity = if impact >= 0 then .86 * (1 - impact)^2
			else .48 * math.min(phase * 7, (1 - phase) * 7) * (.8 + .2 * math.cos(angle * 3 - phase * 14))
	else
		local flight = math.max(0, impact)
		angle = (index - 21) * tau / 8 + .17
		local height = .1 + .82 * math.sin(flight * math.pi) * (.5 + .5 * math.sin(index))
		frame = CFrame.new(origin + polar(.6 + flight * (2.1 + (index % 3) * .63), angle, height))
			* CFrame.Angles(flight * 3, angle, flight * 5)
		size = Vector3.new(.12, .09, .18) * (1 + (index % 4) * .42)
		opacity = if impact >= 0 then .8 * (1 - flight)^2 else 0
	end
	piece.CFrame = rootFrame * frame
	piece.Size = size
	piece.Transparency = 1 - opacity
end

function Effects.play(heroId, arena, fighter, duration, age, target, impactOnly, sequence, onCleanup)
	local isVerdict = heroId == "iron_warden"
	local isLotus = heroId == "lotus_healer"
	local style = isVerdict and verdict or isLotus and lotus or styles[heroId]
	local root=fighter and (fighter:IsA("BasePart") and fighter or fighter.PrimaryPart)
	if heroId == "storm_duelist" and arena and root then
		return require(script.Parent.StormEffects).tempest(arena,root,duration,age,onCleanup)
	end
	if heroId == "undead_king" and arena and root then
		return require(script.Parent.FrostTribute).crown(arena, root, "WinterCourt", duration, age, onCleanup)
	end
	if not style or not arena or not root then
		if onCleanup then onCleanup() end
		return function() end
	end
	local holder=Instance.new("Folder")
	holder.Name="Ultimate_"..heroId
	holder.Parent=arena
	local pieces=table.create(style.count)
	local ashEnemies = {}
	local preview = arena:IsA("WorldModel")
	if heroId == "ash_hunter" and target and target.Parent then
		local strikeTeam = target.Parent:GetAttribute("Team")
		if strikeTeam or preview then
			for _, enemy in arena:GetChildren() do
				if enemy:IsA("Model") and enemy.PrimaryPart
					and (preview and enemy.Name == "PracticeOpponent" or strikeTeam and enemy:GetAttribute("Team") == strikeTeam) then
					table.insert(ashEnemies, enemy.PrimaryPart)
				end
			end
		end
	end
	local allies = {}
	if isLotus then
		local team = fighter:GetAttribute("Team")
		for _, model in arena:GetChildren() do
			if model ~= fighter and model:IsA("Model") and model.PrimaryPart
				and (model.Name == "PracticeAlly" or (team and model:GetAttribute("Team") == team)) then
				table.insert(allies, model.PrimaryPart)
			end
		end
	end
	for i=1,style.count do
		local p=Instance.new("Part")
		p.Anchored=true
		p.CanCollide=false
		p.CanTouch=false
		p.CanQuery=false
		p.CastShadow=false
		p.Material=Enum.Material.Neon
		p.Color=style.color
		if heroId == "mahoraga" and i>24 then p.Color=fighter:GetAttribute("SchoolColor") or style.color end
		if heroId == "pale_wanderer" and i <= 16 then
			p.Material = Enum.Material.SmoothPlastic
			p.Color = Color3.fromRGB(117, 41, 64)
		end
		if isVerdict and i > 20 then
			p.Material = Enum.Material.Slate
			p.Color = verdict.dust
		end
		if isLotus then
			p.Size = Vector3.one
			local mesh = Instance.new("SpecialMesh")
			mesh.Name = "PetalMesh"
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
			p.Material = i <= 18 and Enum.Material.SmoothPlastic or Enum.Material.Neon
			p.Color = i > 18 and lotus.leaf or i > 10 and lotus.inner or lotus.color
		end
		p.Transparency=1
		if style.round then p.Shape=Enum.PartType.Ball end
		p.Parent=holder
		pieces[i]=p
	end
	local elapsed=math.max(0, age or 0)
	local connection
	local function cleanup()
		if not connection then return end
		connection:Disconnect()
		connection = nil
		holder:Destroy()
		if onCleanup then onCleanup() end
	end
	local seconds=math.clamp(tonumber(duration) or 3,.15,12)
	local isReaper = heroId == "soul_reaper"
	local byIndex = {}
	if not isVerdict and not isLotus and not isReaper then
		for i = 1, style.count do byIndex[i] = .72 + .12 * math.cos(i) end
	end
	local ashReleased = false
	connection=RunService.RenderStepped:Connect(function(dt)
		elapsed+=dt
		if elapsed >= seconds + (style.afterImpact or 0) or not root.Parent or not holder.Parent then cleanup(); return end
		if isVerdict then
			local frame = root.CFrame
			for i, piece in pieces do drawVerdict(piece, i, frame, elapsed, seconds, preview) end
			return
		end
		if isLotus then
			local frame = root.CFrame
			for i, piece in pieces do drawLotus(piece, i, frame, elapsed, seconds, allies) end
			return
		end
		local t=elapsed/seconds
		local opacity=math.min(t*8,(1-t)*6,1)
		local frame = root.CFrame
		if heroId == "ash_hunter" then
			local releaseAt = seconds * Ashfall.ReleaseFraction
			if not ashReleased and elapsed >= releaseAt and target and target.Parent then
				ashReleased = true
				HeroVisual.releaseAction(fighter, target, {
					sequence=sequence, serverTime=Workspace:GetServerTimeNow() - (elapsed-releaseAt),
					flightDuration=seconds * Ashfall.FlightFraction, arcHeight=Ashfall.ArcHeight,
				}, arena)
			end
			opacity = math.clamp((t-.71)*7,0,1) * math.clamp((1-t)*9,0,1)
		end
		if heroId == "pale_wanderer" or heroId == "void_binder" then
			if not target or not target.Parent then cleanup(); return end
			local direction = root.Position - target.Position
			frame = CFrame.lookAt(target.Position, target.Position + (direction.Magnitude > .01 and direction or root.CFrame.LookVector))
			local intro = heroId == "void_binder" and .47 or .35
			opacity = impactOnly and (1-t)^1.55 or math.clamp((t-intro)*5,0,1) * math.clamp((1-t)*12,0,1)
		end
		local phase = impactOnly and 1 or t
		local reaperIntensity = if isReaper then math.min(1, math.max(0, t-.16)*4) * .63 else nil
		for i,p in pieces do
			local cf,size=style.sample(phase,(i-1)*tau/style.count,i)
			if heroId == "ash_hunter" and target and target.Parent then
				local anchor = #ashEnemies > 0 and ashEnemies[(i-1)%#ashEnemies+1] or target
				p.CFrame = CFrame.new(anchor.Position) * cf
				p.Transparency = anchor.Parent and (preview or anchor.Transparency < .98)
					and 1-opacity*byIndex[i] or 1
			else
				p.CFrame=frame*cf
				local intensity = reaperIntensity or byIndex[i]
				p.Transparency=1-opacity*intensity
			end
			p.Size=size
		end
	end)
	return cleanup
end

return Effects
