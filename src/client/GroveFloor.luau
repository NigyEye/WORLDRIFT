local data=require(script.Parent:WaitForChild("DeepGroveData"))
local importer=require(script.Parent:WaitForChild("AtmosphereMesh"))
local D=require(script.Parent:WaitForChild("LobbyWeatherData")).ForestFloor
return function(model,origin,onBatch)
	local group=Instance.new("Model")
	group.Name="DeepGrove"
	group.Parent=model
	local fills={}
	for _,spec in D.Bounce do
		local name,offset,color,brightness,reach=table.unpack(spec)
		local root=Instance.new("Part")
		root.Name=name
		root.Transparency=1
		root.Size=Vector3.one*.1
		root.CastShadow=false
		root.Anchored,root.CanCollide,root.CanTouch,root.CanQuery=true,false,false,false
		root.Position=origin+offset
		local light=Instance.new("PointLight")
		light.Color=color
		light.Range=reach
		light.Brightness=brightness
		light.Shadows=false
		light.Parent=root
		root.Parent=group
		table.insert(fills,{light=light,base=color,power=brightness})
	end
	local leaves
	importer.build(group,origin,data,function(obj,index,total)
		if onBatch then onBatch(index,total) end
		if obj.Name=="Petals" then leaves=obj end
	end)
	return function(day,red,rain,hidden)
		if not group.Parent then return end
		for _,source in fills do
			source.light.Enabled=not hidden
			if hidden then continue end
			source.light.Color=source.base:Lerp(D.Eclipse,red*.84)
			source.light.Brightness=source.power*(D.NightPower+day*(1-D.NightPower))*(1-rain*.22)
		end
		if leaves then leaves.Color=Color3.new(1,1,1):Lerp(D.PetalShade,red) end
	end
end
