-- All audio nodes live with the room. One isolated listener, two positional emitters.
local Run=game:GetService("RunService")
local Players=game:GetService("Players")
local mix=require(script.Parent:WaitForChild("FoundrySceneData")).Audio
local function new(class,name,parent)
	local o=Instance.new(class)
	o.Name=name
	o.Parent=parent
	return o
end
local Sound={}
function Sound.attach(room,anvil,coals)
	local function wire(a,b)
		local w=new("Wire","Route",room)
		w.SourceInstance=a
		w.TargetInstance=b
	end
	local function speaker(anchor)
		local node=new("AudioEmitter","ForgeSource",anchor)
		node.AudioInteractionGroup="Tidekeeper"
		node:SetDistanceAttenuation(mix.Falloff)
		return node
	end
	local bell=speaker(anvil)
	local fire=speaker(coals)
	local listener=new("AudioListener","ForgeEars",workspace.CurrentCamera)
	listener.AudioInteractionGroup="Tidekeeper"
	room.Destroying:Once(function() listener:Destroy() end)
	local out=new("AudioDeviceOutput","ForgeOutput",room)
	out.Player=Players.LocalPlayer
	local bus=new("AudioFader","ForgeBus",room)
	local reverb=new("AudioReverb","Chamber",room)
	reverb.DecayTime=mix.Decay
	reverb.WetLevel=mix.Wet
	wire(listener,reverb)
	wire(reverb,bus)
	wire(bus,out)
	if Run:IsStudio() then
		local meter=new("AudioAnalyzer","ForgeMeter",room)
		meter.SpectrumEnabled=false
		wire(bus,meter)
	end
	local function track(name,id,volume,to)
		local player=new("AudioPlayer",name,room)
		player.Asset="rbxassetid://"..id
		player.Volume=volume
		wire(player,to)
		return player
	end
	local crackle=track("BurningCoals",mix.Coals,mix.Crackle,fire)
	crackle.Looping=true
	local rings={}
	for i,id in mix.Rings do rings[i]=track("Strike"..i,id,mix.Impact,bell) end
	local last=track("FinalStrike",mix.Finish,mix.Impact,bell)
	local idx=0
	local rng=Random.new()
	local function update(level)
		if listener.Parent~=workspace.CurrentCamera then listener.Parent=workspace.CurrentCamera end
		bus.Volume=mix.Gain*level
		if level>0 and crackle.IsReady and not crackle.IsPlaying then crackle:Play() end
	end
	local function hit(strength,finish)
		idx=idx%#rings+1
		local a=finish and last or rings[idx]
		if not a.IsReady then
			for _,other in rings do if other.IsReady then a=other break end end
		end
		if not a.IsReady then return end
		a.Volume=mix.Impact*strength
		a.PlaybackSpeed=rng:NextNumber(.91,1.055)-(strength-1)*.075
		a.TimePosition=0
		a:Play()
	end
	return update,hit
end
return Sound
