-- The arc-length coordinate is baked into the river ribbon, including the
-- exact sample on which the old crossing rests. Paint the moving front into
-- the albedo, never over the normal map or the specular wake.
local assets=game:GetService("AssetService")
local gui=game:GetService("GuiService")
local enc=game:GetService("EncodingService")
local studio=game:GetService("RunService"):IsStudio()
local config=require(script.Parent:WaitForChild("LobbyWeatherData")).Undertow
local freeze=require(script.Parent:WaitForChild("StaticPaint"))
local River={}
local function ease(t)
	t=math.clamp(t,0,1)
	return t*t*(3-2*t)
end
function River.density(blood,fog)
	return ease((blood-config.BloodLift)/config.BloodWidth)*ease((fog-config.FogLift)/config.FogWidth)
end

-- Cache a grey, diffuse version of the turbulent density fields used for
-- the eclipse, leaving the colour of the low vapour independent of the orb.
local plates
local function evaporate()
	if plates then return plates end
	local D=require(script.Parent:WaitForChild("BloodMistData"))
	local dim=Vector2.one*D.size
	local out={}
	for _,raw in D.sprites do
		local data=enc:DecompressBuffer(enc:Base64Decode(buffer.fromstring(raw)),Enum.CompressionAlgorithm.Zstd)
		for px=0,buffer.len(data)-4,4 do
			local r=buffer.readu8(data,px)
			buffer.writeu8(data,px+1,math.floor(r*.43))
			buffer.writeu8(data,px+2,math.floor(r*.54))
		end
		local image=assets:CreateEditableImage({Size=dim})
		if not image then break end
		image:WritePixelsBuffer(Vector2.zero,dim,data)
		table.insert(out,freeze(image))
	end
	if #out>0 then plates=out end
	return out
end

local function marsh(part,ribbon)
	local clouds={}
	local textures=evaporate()
	if #textures==0 then return function() end end
	local cursor=2
	for i,raw in config.Veils do
		local v,u,w,h,p=table.unpack(raw)
		while cursor<#ribbon and ribbon[cursor].v<v do cursor+=1 end
		local a,b=ribbon[cursor-1],ribbon[cursor]
		local t=math.clamp((v-a.v)/(b.v-a.v),0,1)
		local at=a.left:Lerp(a.right,u)
		local to=b.left:Lerp(b.right,u)
		local home=at:Lerp(to,t)+Vector3.yAxis*(h*.22)
		local node=Instance.new("Attachment")
		node.Name="RiverBreath"
		node.Parent=part
		node.WorldPosition=home
		local guiLayer=Instance.new("BillboardGui")
		guiLayer.Name="EclipseSilt"
		guiLayer.Size=UDim2.fromScale(w,h)
		guiLayer.Enabled=false
		guiLayer.AlwaysOnTop=false
		guiLayer.LightInfluence=.1
		guiLayer.Brightness=1.28
		guiLayer.MaxDistance=420
		guiLayer.Parent=node
		local image=Instance.new("ImageLabel")
		image.Name="ColdCondensate"
		image.BackgroundTransparency=1
		image.Size=UDim2.fromScale(1,1)
		image.ImageColor3=config.VeilTint
		image.ImageContent=textures[1+i%#textures]
		image.Parent=guiLayer
		table.insert(clouds,{node=node,home=home,axis=(at-to).Unit,cloud=guiLayer,image=image,phase=p})
	end
	local asleep=true
	return function(t,amount)
		if asleep and amount==0 then return end
		asleep=amount<=0
		if studio then part:SetAttribute("RiverVeil",amount) end
		for i,c in clouds do
			c.cloud.Enabled=not asleep
			if asleep then continue end
			local beat=if gui.ReducedMotionEnabled then c.phase else c.phase+t*.29
			local drift=math.sin(beat)*3.3
			c.node.WorldPosition=c.home+c.axis*drift+Vector3.yAxis*(math.sin(beat*1.6)*.52)
			c.image.ImageTransparency=1-amount*(.63+.18*math.sin(beat*.96+i*.38))
		end
	end
end

function River.attach(part,ribbon,dim,colors,slices)
	local vapour=marsh(part,ribbon)
	local bridge=ribbon[math.floor(#ribbon*config.BridgeFraction)].v
	local original=buffer.create(buffer.len(colors))
	buffer.copy(original,0,colors)
	local width,depth=dim.X,dim.Y
	local stride=width/config.Lateral
	local count=depth*config.Lateral
	local strengths=buffer.create(count)
	local shifts=buffer.create(count*4)
	local sources=buffer.create(depth*4)
	local function rgb(v)
		return math.round(v.X)+math.round(v.Y)*256+math.round(v.Z)*65536
	end
	-- Each strand has a different lag at the bank. Manually previewed time
	-- jumps still produce exactly the same colour as continuous playback.
	for y=0,depth-1 do
		local v=(y+.5)/depth
		local delay=math.max(0,bridge-v)/bridge
		local up=ease(1-math.max(v-bridge,0)/config.SiltBackflow)
		buffer.writef32(sources,y*4,up)
		for j=0,config.Lateral-1 do
			local u=(j+.5)/config.Lateral
			local ripple=math.noise(u*5.2,v*29,.385)*.062
			local bank=(2*u-1)^2
			buffer.writef32(shifts,4*(y*config.Lateral+j),
				delay*config.Span + delay*(1-delay)*(.26*bank+ripple-.112))
		end
	end
	local last,draining={},{}
	local function ink(g)
		return config.Deep:Lerp(config.Shallow,math.clamp((g-46)/107,0,1))
	end
	local lookup={}
	for g=0,255 do lookup[g]=ink(g) end
	local function paint(slice,phase,wash)
		if last[slice]==phase and draining[slice]==wash then return end
		local dry=last[slice]==nil
		last[slice],draining[slice]=phase,wash
		if phase==0 and dry then return end
		local rows=depth/slices
		local head=if wash then 1-phase else phase
		for y=(slice-1)*rows,slice*rows-1 do
			local up=buffer.readf32(sources,4*y)
			if up==0 then continue end
			for j=0,config.Lateral-1 do
				local n=y*config.Lateral+j
				local f=ease((head-buffer.readf32(shifts,4*n))/config.EdgeWidth)
				local level=math.round(up*config.Steps*(if wash then 1-f else f))
				if buffer.readu8(strengths,n)==level then continue end
				buffer.writeu8(strengths,n,level)
				local start=n*stride*4
				if level==0 then
					buffer.copy(colors,start,original,start,4*stride)
					continue
				end
				local k=level/config.Steps
				for o=start,start+4*stride-4,4 do
					local g=buffer.readu8(original,o+1)
					local base=Vector3.new(buffer.readu8(original,o),g,buffer.readu8(original,o+2))
					local c=base:Lerp(lookup[g],k)
					buffer.writeu32(colors,o,rgb(c)+buffer.readu8(original,o+3)*16777216)
				end
			end
		end
	end
	local function pigment(offset,base,white)
		local n=math.floor(offset/(4*stride))
		local level=buffer.readu8(strengths,n)
		if level==0 then return base,white end
		local k=level/config.Steps
		return base:Lerp(lookup[base.Y],k),white:Lerp(config.Crest,k)
	end
	local function finish(t,phase,fog)
		vapour(t,River.density(phase,fog))
		if studio then
			local function read(v)
				return buffer.readu8(strengths,math.floor(depth*v)*config.Lateral+math.floor(config.Lateral*.5))/config.Steps
			end
			part:SetAttribute("DyeAtBridge",read(bridge))
			part:SetAttribute("DyeAtFord",read(.351))
			part:SetAttribute("DyeAtMouth",read(.142))
			part:SetAttribute("DyeUpstream",read(.66))
		end
	end
	return paint,pigment,finish
end
return River
