-- Cosmetic only. The server owns release, impact and damage.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Flight = {}
local flights = {}
local connection

local function finite(value)
	return typeof(value)=="number" and value==value and math.abs(value)<math.huge
end

local function remove(state)
	if flights[state.owner] ~= state then return end
	flights[state.owner] = nil
	state.model:Destroy()
	if not next(flights) and connection then
		connection:Disconnect()
		connection = nil
	end
end

local function update(state, now)
	if not state.parent.Parent or not state.model:IsDescendantOf(state.parent) or not state.target:IsDescendantOf(state.parent) then
		remove(state)
		return
	end
	local u = math.clamp((now-state.startedAt)/state.duration,0,1)
	local destination = state.target.Position
	local delta = destination-state.origin
	local direction = delta.Magnitude>.001 and delta.Unit or state.direction
	-- Interpolate the leading point, so the arrowhead, rather than its tail,
	-- arrives at the target on the server's impact timestamp.
	local tipStart = state.origin+direction*state.length
	local tip = tipStart:Lerp(destination,u)+Vector3.yAxis*(math.sin(math.pi*u)*state.arcHeight)
	if state.arcHeight>0 then
		local tangent=(destination-tipStart)+Vector3.yAxis*(math.pi*math.cos(math.pi*u)*state.arcHeight)
		if tangent.Magnitude>.001 then direction=tangent.Unit end
	end
	local nock = tip-direction*state.length
	local basis = CFrame.lookAt(nock,nock+direction)
	for _,piece in state.parts do piece.part.CFrame = basis*piece.offset end
	if u >= 1 then remove(state) end
end

function Flight.cancel(archer, sequence)
	local state = flights[archer]
	if state and (sequence==nil or state.sequence==sequence) then remove(state) end
end

function Flight.start(archer, target, context, parent)
	local noop = function() end
	if not RunService:IsClient() or not archer or not context then return noop end
	if typeof(target)~="Instance" or not target:IsA("BasePart") then return noop end
	if typeof(parent)~="Instance" then return noop end
	local preview=parent:IsA("WorldModel") or parent:FindFirstAncestorOfClass("WorldModel")
	if not parent:IsDescendantOf(Workspace) and not preview then return noop end
	if not target:IsDescendantOf(parent) then return noop end
	local duration, startedAt = context.flightDuration, context.serverTime
	if not finite(duration) or duration<=0 or not finite(startedAt) then return noop end
	local now = Workspace:GetServerTimeNow()
	if now-startedAt>=duration then return noop end
	local sequence = context.sequence
	if sequence~=nil and archer.lastFlightSequence==sequence then return noop end
	if finite(sequence) and finite(archer.lastFlightSequence) and sequence<archer.lastFlightSequence then return noop end
	local shaft = archer.arrow
	if not shaft or not shaft.Parent then return noop end
	Flight.cancel(archer)
	archer.lastFlightSequence = sequence
	local direction = shaft.CFrame.LookVector
	local origin = shaft.Position-direction*shaft.Size.Z*.5
	local basis = CFrame.lookAt(origin,origin+direction)
	local model = Instance.new("Model")
	model.Name = "AshArrowFlight"
	local parts = {}
	local length = shaft.Size.Z
	local sources = {shaft,archer.tip}
	for _,feather in archer.feathers or {} do table.insert(sources,feather) end
	for _,source in sources do
		if source and source:IsA("BasePart") then
			local part = source:Clone()
			part.Anchored = true
			part.CanCollide,part.CanTouch,part.CanQuery = false,false,false
			part.Transparency = 0
			part.Parent = model
			local offset = basis:ToObjectSpace(source.CFrame)
			length = math.max(length,-offset.Z+source.Size.Z*.5)
			table.insert(parts,{part=part,offset=offset})
		end
	end
	model.Parent = parent
	local state = {owner=archer,sequence=sequence,model=model,target=target,parent=parent,parts=parts,
		origin=origin,direction=direction,length=length,duration=duration,startedAt=startedAt,
		arcHeight=finite(context.arcHeight) and math.clamp(context.arcHeight,0,20) or 0}
	flights[archer] = state
	update(state,now)
	if next(flights) and not connection then
		connection = RunService.RenderStepped:Connect(function()
			local serverNow = Workspace:GetServerTimeNow()
			for _,active in flights do update(active,serverNow) end
		end)
	end
	return function() remove(state) end
end

return Flight
