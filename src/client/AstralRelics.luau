-- Mesh surfaces stay in the local star volume. An invisible mould costs
-- no new rendering pass. Each inspected talent is a genuine mesh in front
-- of the camera, with one transparent input surface in screen space.
local manifest=require(script.Parent:WaitForChild("AstralBoughData"))
local Import=require(script.Parent:WaitForChild("AtmosphereMesh"))
local D=require(script.Parent:WaitForChild("TalentDriftData"))
local art=require(script.Parent:WaitForChild("GlyphSeatsData"))
local cf,rot,v=CFrame.new,CFrame.Angles,Vector3.new
local R={}
local shelf
function R.prepare(sky,origin)
	local box=Instance.new("Folder")
	box.Name="AstralMoulds"
	box.Parent=sky
	local nextShelf={box=box,items={},limbs={}}
	local ok,reason=pcall(Import.build,box,origin,manifest,function(part)
		local name=part.Name
		local item={base=part,size=part.Size,offset=part.Position-origin-art.Origins[name]}
		item.graft=art.Grafts[name]
		if name=="Bough" or item.graft then
			table.insert(nextShelf.limbs,item)
		else
			nextShelf.items[name]=item
		end
	end)
	if not ok then
		box:Destroy()
		warn("[AstralRelics] Engravings unavailable",reason)
		return
	end
	if not box.Parent then return end
	shelf=nextShelf
	box.Destroying:Once(function() if shelf==nextShelf then shelf=nil end end)
end
function R.glyph(effect,tier,choice)
	local key=art.Branches[tier][choice]
	for mod in effect.mods or {} do
		if D.Marks[mod] then return D.Marks[mod] end
	end
	if effect.stats and effect.stats.Lifesteal then return "Thirst" end
	return key
end
function R.open(nodes)
	local current=shelf
	if not current or not current.box.Parent then return end
	local live=Instance.new("Folder")
	live.Name="ResonantCanopy"
	live.Parent=current.box.Parent
	local branches,byId,lamps={},{},{}
	for _,node in nodes do
		byId[(node.tier-1)*2+node.option]=node
	end
	-- Grazing lights expose the undercuts when the branches twist behind a seal.
	-- The effect belongs to this tree. Leaving the view destroys both lamps.
	for _,side in {-1,1} do
		local source=Instance.new("Part")
		source.Anchored,source.CanQuery,source.CanCollide,source.CanTouch=true,false,false,false
		source.Transparency=1
		source.CastShadow=false
		source.Name=if side<0 then "EveningKey" else "MoonKey"
		source.Size=v(.1,.1,.1)
		local light=Instance.new("PointLight")
		light.Color=if side<0 then D.PearlLight else D.SkyLight
		light.Range=D.KeyRange
		light.Brightness=0
		light.Shadows=false
		light.Parent=source
		source.Parent=live
		lamps[side]={m=source,light=light}
	end
	local function duplicate(item)
		local copy=item.base:Clone()
		copy.Parent=live
		return {m=copy,offset=item.offset,raw=item.size}
	end
	for _,item in current.limbs do
		local branch=duplicate(item)
		if item.graft then
			branch.graft=item.graft
			branch.target=byId[branch.graft.id]
			branch.m:SetAttribute("Socket",branch.target.hit.Name)
		end
		table.insert(branches,branch)
	end
	for _,node in nodes do
		local item=current.items[node.glyph]
		if item then
			node.gem=duplicate(item)
			node.gem.m.Name=node.hit.Name
			node.gem.m:SetAttribute("Engraving",node.glyph)
			node.hit.Text=""
		end
	end
	local function place(shape,frame,scale,opacity,color)
		local part=shape.m
		if scale~=shape.scale then
			shape.scale=scale
			part.Size=shape.raw*scale
		end
		part.CFrame=frame*cf(shape.offset*scale)
		if opacity~=shape.opacity then
			shape.opacity=opacity
			part.Transparency=1-math.clamp(opacity,0,1)
		end
		if color~=shape.tint then shape.tint=color part.Color=color end
	end
	local function projection(cam,viewport,origin,span,alpha,dim)
		-- All scales are measured at the unprojected depth, so the engraved
		-- jewels really move towards the viewer as they approach.
		local k=2*math.tan(math.rad(cam.FieldOfView*.5))/viewport.Y
		local q=origin-viewport*.5
		local base=cam.CFrame
		local d=D.BackgroundDepth
		local frame=base*cf(q.X*k*d,-q.Y*k*d,-d)
		local width=math.min(span.X,span.Y)
		local scale=v(span.X,span.Y,width)*k*d
		local fade=alpha*(1-dim)
		for sign,lamp in lamps do
			local p=v(sign*3.48*span.X,1.71*span.Y,2.4*width)*k*d
			lamp.m.CFrame=frame*cf(p)
			lamp.light.Brightness=fade*D.KeyBrightness
		end
		for _,branch in branches do
			local joint=branch.graft
			if not joint then
				place(branch,frame,scale,fade,D.Branches)
				continue
			end
			local n=branch.target
			-- The root is fixed in the bark. The other end follows the same
			-- projected socket as the seal, even on a narrow portrait screen.
			-- Detach only when the player opens a separate inspection.
			local a=v(q.X*k*d,-q.Y*k*d,-d)+joint.base*scale
			local point=q+n.socket
			local z=D.Depth+D.BarkDepth-D.ReachDepth*n.intensity
			local b=v(point.X*k*z,-point.Y*k*z,-z)
			local spanAB=b-a
			local right=spanAB.Unit
			local up=Vector3.zAxis:Cross(right).Unit
			local aim=base*CFrame.fromMatrix(a,right,up)
			local thickness=k*width*d
			local dims=v(spanAB.Magnitude/joint.length,thickness,thickness)
			place(branch,aim,dims,fade,D.Branches:Lerp(D.Bright,n.intensity))
		end
		local factor=k*D.Depth
		for _,node in nodes do
			local jewel=node.gem
			if not jewel then continue end
			local point=q+node.relative
			local depth=D.Depth/node.zoom
			local pose=base*cf(point.X*k*depth,-point.Y*k*depth,-depth)*rot(node.pitch,node.yaw,node.roll)
			place(jewel,pose,Vector3.one*(node.diameter*factor/1.76),node.alpha,node.tint)
		end
	end
	return {parts=live,project=projection}
end
return R
