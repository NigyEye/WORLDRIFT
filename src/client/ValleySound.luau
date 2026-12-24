-- Local weather stems, blended by the same envelope as the actual rain and wind.
-- Each loop fades in and out without creating a stream per weather keyframe.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local D=require(script.Parent:WaitForChild("LobbyWeatherData")).Audio
local function new(kind,name,parent)
	local obj=Instance.new(kind)
	obj.Name=name
	obj.Parent=parent
	return obj
end
return function(root)
	local folder=new("Folder","WeatherAudio",root)
	local function wire(a,b)
		local w=new("Wire","Route",folder)
		w.SourceInstance=a
		w.TargetInstance=b
	end
	local out=new("AudioDeviceOutput","RainAndWind",folder)
	out.Player=Players.LocalPlayer
	local bus=new("AudioFader","Air",folder)
	bus.Volume=D.Master
	wire(bus,out)
	local tracks={}
	local function add(name,spec)
		local p=new("AudioPlayer",name,folder)
		p.Asset="rbxassetid://"..spec.id
		p.Looping=true
		p.Volume=0
		p.PlaybackSpeed=spec.speed
		wire(p,bus)
		tracks[name]={player=p,power=spec.gain,goal=0}
		if Run:IsStudio() then
			local meter=new("AudioAnalyzer",name.."Peak",folder)
			meter.SpectrumEnabled=false
			wire(p,meter)
		end
	end
	for name,spec in D.Stems do add(name,spec) end
	local elapsed=0
	local conn=Run.Heartbeat:Connect(function(dt)
		elapsed+=dt
		if elapsed<D.Step then return end
		for _,t in tracks do
			local p=t.player
			local goal=t.goal*t.power
			if goal>.0005 and not p.IsPlaying then p:Play() end
			local rate=goal>p.Volume and D.Attack or goal==0 and D.Exit or D.Release
			local volume=p.Volume+(goal-p.Volume)*(1-math.exp(-elapsed*rate))
			if volume<.0005 and goal<.0005 then
				volume=0
				if p.IsPlaying then p:Stop() end
			end
			if p.Volume~=volume then p.Volume=volume end
		end
		elapsed=0
	end)
	folder.Destroying:Once(function() conn:Disconnect() end)
	return function(rain,wind,gust,force)
		tracks.Canopy.goal=math.sqrt(rain)*(1-.34*rain)*force
		tracks.Downpour.goal=rain^1.8*force
		tracks.Leaves.goal=math.clamp(wind*.67+gust*.49,0,1)*force
		tracks.Gale.goal=math.clamp((wind-.21)*1.28+gust*.28,0,1)^1.42*force
	end
end
