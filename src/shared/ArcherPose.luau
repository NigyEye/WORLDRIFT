-- Two-bone arm posing for the equipped left-hand bow. Targets are in rig space.
local ArcherPose = {}
local Config = require(script.Parent:WaitForChild("Config"))
local Timing = Config.AttackTiming
local V = Vector3.new
local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x*x*(3-2*x)
end

local function segment(folder, name, color)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide,part.CanQuery,part.CanTouch = false,false,false
	part.CastShadow = false
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = folder
	return part
end

local function line(part,a,b,width,fade)
	local distance = (b-a).Magnitude
	part.Size = V(width,width,math.max(.001,distance))
	if distance > .001 then part.CFrame = CFrame.lookAt((a+b)*.5,b) end
	part.Transparency = fade
end

function ArcherPose.create(rig)
	local folder = Instance.new("Folder")
	folder.Name = "BowMovingParts"
	folder.Parent = rig
	local upper = segment(folder,"UpperString",Color3.fromRGB(106,91,74))
	local lower = segment(folder,"LowerString",Color3.fromRGB(106,91,74))
	local arrow = segment(folder,"NockedArrow",Color3.fromRGB(83,54,34))
	local tip = segment(folder,"ArrowTip",Color3.fromRGB(228,133,57))
	tip.Material = Enum.Material.Metal
	local ember = segment(folder,"BowEmber",Color3.fromRGB(251,127,51))
	ember.Material = Enum.Material.Neon
	ember.Transparency = 1
	local feathers = {}
	for index=1,2 do
		local feather = Instance.new("WedgePart")
		feather.Name = "ArrowFletching"..index
		feather.Anchored = true
		feather.CanCollide,feather.CanQuery,feather.CanTouch = false,false,false
		feather.CastShadow = false
		feather.Color = Color3.fromRGB(169,151,128)
		feather.Parent = folder
		feathers[index] = feather
	end
	return {upper=upper,lower=lower,arrow=arrow,tip=tip,ember=ember,
		feathers=feathers,
		top=rig:GetAttribute("BowStringUpper"),bottom=rig:GetAttribute("BowStringLower"),arrowRest=rig:GetAttribute("BowArrowRest") or V(0,.25,-.30)}
end

local function perpendicular(direction, hint)
	local projected = hint-direction*hint:Dot(direction)
	if projected.Magnitude < .0001 then
		local axis = math.abs(direction.X) < .8 and Vector3.xAxis or Vector3.yAxis
		projected = axis-direction*axis:Dot(direction)
	end
	return projected.Unit
end

local function frame(at, direction, normal)
	local up = direction.Magnitude > .0001 and -direction.Unit or Vector3.yAxis
	local right = up:Cross(perpendicular(up, normal)).Unit
	return CFrame.fromMatrix(at, right, up, right:Cross(up))
end

local function arm(state, side, target, scale, bend, basis, orientation)
	local rig = state.rig
	local shoulder = state.motors[side.."Shoulder"]
	local elbow = state.motors[side.."Elbow"]
	local wrist = state.motors[side.."Wrist"]
	if not shoulder or not elbow or not wrist then return end
	local root = basis or rig.PrimaryPart.CFrame
	local shoulderRest = state.rest[shoulder.Name]
	local elbowRest = state.rest[elbow.Name]
	local wristRest = state.rest[wrist.Name]
	local origin = shoulder.Part0.CFrame:PointToWorldSpace(shoulderRest.Position*scale)
	local handFrame = (orientation or root.Rotation) + root:PointToWorldSpace(target*scale)
	local goal = handFrame:PointToWorldSpace(wrist.C1.Position)
	-- C1 already follows Model:ScaleTo. Rest C0 was captured at base scale.
	-- The upper arm has a lateral shoulder offset, so its rest vector is diagonal.
	local upperVector = elbowRest.Position*scale-shoulder.C1.Position
	local lowerVector = wristRest.Position*scale-elbow.C1.Position
	local upper, lower = upperVector.Magnitude,lowerVector.Magnitude
	if upper < .0001 or lower < .0001 then return handFrame end
	local delta = goal-origin
	local epsilon = math.min(upper,lower)*.001
	local distance = math.clamp(delta.Magnitude, math.abs(upper-lower)+epsilon,upper+lower-epsilon)
	local direction = delta.Magnitude > .0001 and delta.Unit or -root.UpVector
	local plane = perpendicular(direction,root:VectorToWorldSpace(bend))
	local along = (upper*upper-lower*lower+distance*distance)/(2*distance)
	local mid = origin+direction*along+plane*math.sqrt(math.max(0,upper*upper-along*along))
	local endPoint = origin+direction*distance
	local normal = direction:Cross(plane).Unit
	local upperRotation = frame(Vector3.zero,mid-origin,normal).Rotation
		* frame(Vector3.zero,upperVector,Vector3.zAxis).Rotation:Inverse()
	local lowerRotation = frame(Vector3.zero,endPoint-mid,normal).Rotation
		* frame(Vector3.zero,lowerVector,Vector3.zAxis).Rotation:Inverse()
	local upperPart = (upperRotation+origin)*CFrame.new(-shoulder.C1.Position)
	local lowerPart = (lowerRotation+mid)*CFrame.new(-elbow.C1.Position)
	local solvedHand = (handFrame.Rotation+endPoint)*CFrame.new(-wrist.C1.Position)
	local shoulderJoint = shoulder.Part0.CFrame:ToObjectSpace(upperPart*shoulder.C1)
	local elbowJoint = upperPart:ToObjectSpace(lowerPart*elbow.C1)
	local wristJoint = lowerPart:ToObjectSpace(solvedHand*wrist.C1)
	-- Animate rotations only; all three original sockets retain their locations.
	shoulder.C0 = shoulderJoint.Rotation+shoulderRest.Position*scale
	elbow.C0 = elbowJoint.Rotation+elbowRest.Position*scale
	wrist.C0 = wristJoint.Rotation+wristRest.Position*scale
	return solvedHand
end

-- Both palms share a moving frame in torso space, including during a turn.
function ArcherPose.paired(state, scale, time, frame)
	local torso=state.rig.UpperTorso.CFrame
	local cfg=Config.PairedPose
	local center=frame.Position+V(0,cfg.Breath*math.sin(time*cfg.Rate),0)
	for _,side in {"Right","Left"} do
		local sign=side=="Right" and 1 or -1
		local target=center+frame.UpVector*sign*cfg.Spacing
		arm(state,side,target,scale,V(sign,cfg.ElbowY,cfg.ElbowZ),torso,torso.Rotation*frame.Rotation)
	end
end

function ArcherPose.play(state, action, duration, context)
	local age=context and context.serverTime and math.max(0,workspace:GetServerTimeNow()-context.serverTime) or 0
	local span = math.max(.12,duration or .8)
	local release = action == "Cutscene" and Config.AshfallVisual.ReleaseFraction or Timing.ReleaseFraction
	if action ~= "Cutscene" and context and context.releaseIn then release = math.clamp(context.releaseIn/span,.20,.88) end
	state.cancelledAt=nil
	state.shot = {start=os.clock()-age, duration=span, action=action, release=release, kind=context and context.kind,
		charged=context and context.charged==true,
		fromLeft=state.lastLeft or V(-1.34,-.78,-.34),fromRight=state.lastRight or V(1.34,-.78,-.34)}
end

function ArcherPose.cancel(state)
	state.shot=nil
	state.cancelledAt=os.clock()
	state.returnLeft=state.lastLeft or V(-1.34,-.78,-.34)
	state.returnRight=state.lastRight or V(1.34,-.78,-.34)
end

function ArcherPose.pose(archer, state, scale, time, inspect)
	local shot = archer.shot
	local u = shot and (os.clock()-shot.start)/shot.duration or 2
	if u >= 1 then archer.shot=nil end
	local lift = u < 1 and smooth(u/.22)*(1-smooth((u-.76)/.24)) or 0
	local release = shot and shot.release or Timing.ReleaseFraction
	local marked = shot and shot.kind=="MarkStrike"
	local drawStart = marked and .24 or .17
	local drawSpan = math.max(.045,release-drawStart-(marked and .025 or .075))
	local after = u - release
	local draw = u < 1 and smooth((u-drawStart)/drawSpan)*(1-smooth(after/.08)) or 0
	local idle = math.sin(time*1.35)*.012
	local high = shot and (shot.action=="Cutscene" and .63 or shot.action=="Skill2" and .35) or 0
	local guard = shot and shot.action=="BlockPressed"
	local charge = shot and shot.action=="Skill1" and (shot.kind or state.rig.Parent:GetAttribute("Skill1Kind"))=="ChargeNextAttack"
	if guard or charge then draw = 0 end
	local bow = V(-1.34,-.78,-.34):Lerp(guard and V(-.6,.9,-1.24) or V(-.42+.14*draw,1.19+high,-1.31-.33*draw),lift)
	-- Nock starts on the actual straight string, then the hand pulls towards the cheek.
	local nockFraction = math.clamp((archer.top.Y-archer.arrowRest.Y)/(archer.top.Y-archer.bottom.Y),0,1)
	local restString = bow+archer.top:Lerp(archer.bottom,nockFraction)
	local nock = restString:Lerp(V(-.18,1.44+high,-.69),draw)
	local hand = V(1.34,-.78,-.34):Lerp(guard and V(.48,.95,-.60) or charge and V(.45,.85,-.5) or nock,lift)
	if after>0 and not guard and not charge then
		local follow=smooth(after/.06)
		hand=hand:Lerp(V(.38,1.45+high,-.64),follow*lift)
	end
	if charge and u < 1 then
		local sweep = smooth(u / .75)
		hand += V(-.42*sweep,.91*sweep,-.24*math.sin(math.pi*sweep))*lift
	elseif after > 0 and after < .32 and not guard then
		hand += V(.42,.06,.05) * lift * math.sin(math.pi*after/.32)
	end
	if shot and u < .16 then
		local blend = smooth(u/.16)
		bow = shot.fromLeft:Lerp(bow,blend)
		hand = shot.fromRight:Lerp(hand,blend)
	end
	if archer.cancelledAt then
		local recover=smooth((os.clock()-archer.cancelledAt)/.18)
		bow=archer.returnLeft:Lerp(V(-1.34,-.78,-.34),recover)
		hand=archer.returnRight:Lerp(V(1.34,-.78,-.34),recover)
		if recover>=1 then archer.cancelledAt=nil end
	end
	if not shot and not archer.cancelledAt and inspect and inspect > 0 then
		bow += V(.20, .22, -.16) * inspect
		hand += V(-.90, 1.32, -.66) * inspect
	end
	archer.lastLeft,archer.lastRight = bow,hand
	local display = 1-lift
	local rotation = state.rig.PrimaryPart.CFrame.Rotation*CFrame.Angles(0,1.14*display,.34*display)
	local leftFrame = arm(state,"Left",bow+V(.15*display,idle+.35*display,-.44*display),scale,V(-1,-.2,.2),nil,rotation)
	local rightFrame = arm(state,"Right",hand+V(0,idle,0),scale,V(1,.2,.3))
	archer.lift, archer.draw = lift,draw
	local left = leftFrame or state.rig.LeftHand.CFrame
	local right = rightFrame or state.rig.RightHand.CFrame
	local fade = state.fade or 0
	local top = left:PointToWorldSpace(archer.top*scale)
	local bottom = left:PointToWorldSpace(archer.bottom*scale)
	local restNock = top:Lerp(bottom,nockFraction)
	local nockPoint = restNock:Lerp(right.Position,lift*draw)
	if shot and after > .06 and after < .29 and not (guard or charge) then
		local vibration = (after-.06)/.23
		nockPoint += left.LookVector * (.12 * math.sin(vibration*math.pi*5) * (1-vibration)^2 * scale)
	end
	line(archer.upper,top,nockPoint,.018*scale,fade)
	line(archer.lower,nockPoint,bottom,.018*scale,fade)
	local grip = left:PointToWorldSpace(archer.arrowRest*scale)
	local aim = (grip-nockPoint)
	local forward = aim.Magnitude > .04*scale and aim.Unit or state.rig.PrimaryPart.CFrame.LookVector
	local tipPoint = nockPoint+forward*1.78*scale
	local chargedShot = shot and u < 1 and shot.charged
	local loaded = state.rig.Parent:GetAttribute("AshBowCharged") == true
	local ember = marked or high > 0 or chargedShot
	archer.tip.Material = ember and Enum.Material.Neon or Enum.Material.Metal
	archer.tip.Color = chargedShot and Color3.fromRGB(255,199,112) or ember and Color3.fromRGB(255,154,67) or Color3.fromRGB(228,133,57)
	if archer.ember then
		local glow = (loaded or chargedShot and u < release) and .30 or charge and .85 - .55 * lift or 1
		local a = left:PointToWorldSpace(V(0,.01,-.30)*scale)
		local b = left:PointToWorldSpace(V(0,.61,-.39)*scale)
		line(archer.ember,a,b,.027*scale,fade + (1-fade)*glow)
	end
	local arrowFade = (not guard and not charge and u < release and lift > .6) and fade or 1
	line(archer.arrow,nockPoint,tipPoint,.035*scale,arrowFade)
	line(archer.tip,tipPoint-forward*.12*scale,tipPoint,(chargedShot and .125 or .075)*scale,arrowFade)
	local arrowFrame = CFrame.lookAt(nockPoint,tipPoint)
	for index,feather in archer.feathers do
		feather.Size = V(.018,.15,.25)*scale
		feather.CFrame = arrowFrame*CFrame.Angles(0,0,(index-1)*math.pi/2)*CFrame.new(0,.055*scale,-.20*scale)
		feather.Transparency = arrowFade
	end
end

return ArcherPose
