-- Оболочка и все притоки образуют одну замкнутую поверхность.
-- Полярная ось направлена к камере лобби, устья лежат вдоль видимого края.
local AssetService = game:GetService("AssetService")
local blood = require(script.Parent:WaitForChild("LunarData")).Blood
local cfg = require(script.Parent:WaitForChild("LobbyWeatherData")).Orb
local Fluid = {}
local material = require(script.Parent:WaitForChild("OrbMaterialData"))
local tau = 2 * math.pi
local columns, rows = blood.Meridians, blood.Parallels

local function direction(x,y)
	local a,b = tau*x/columns, math.pi*(y/rows-.5)
	local tangent = Vector3.new(-math.sin(a),math.cos(a),0)
	local d = Vector3.new(math.cos(a)*math.cos(b),math.sin(a)*math.cos(b),math.sin(b))
	return d,tangent
end

local function surface(d)
	local radial=.946
	for _,lobe in material.lobes do
		radial+=lobe[3]*math.exp((d:Dot(lobe[1])-1)*lobe[2])
	end
	local edge=(1-math.abs(d.Z))^2
	local wet=math.max(0,d:Dot(blood.Light))
	local tint=blood.Dark:Lerp(blood.Bright,.25+.29*edge+.41*wet^2)
	local glint=math.max(0,d:Dot(Vector3.new(-.38,.54,.75).Unit))
	return radial,tint:Lerp(blood.Glint,.62*glint^53+.08*edge)
end

local function coating()
	local image=AssetService:CreateEditableImage({Size=Vector2.one*material.size})
	if not image then return end
	local encoder=game:GetService("EncodingService")
	local packed=encoder:Base64Decode(buffer.fromstring(material.map))
	local raw=encoder:DecompressBuffer(packed,Enum.CompressionAlgorithm.Zstd)
	image:WritePixelsBuffer(Vector2.zero,image.Size,raw)
	return image
end

-- Пропускаем ячейки под устьями. Их внешние рёбра переходят в первую
-- секцию струи, поэтому на стыке нет торца, двойных граней или зазора.
function Fluid.inlet(spec)
	return direction(spec[1],rows/2+spec[2])
end

local function layOut(flows)
	local cuts,boundary = {},{}
	for i,flow in flows do
		local x,y = flow.spec[1],rows/2+flow.spec[2]
		local span = i<=cfg.MainStreams and blood.MainCut or blood.FineCut
		local normal,right = Fluid.inlet(flow.spec)
		flow.normal,flow.right,flow.up = normal,right,normal:Cross(right)
		flow.opening = span*math.sqrt(tau/columns*math.pi/rows)*1.09
		flow.perimeter = {}
		for j=-span,span-1 do
			for k=-span,span-1 do
				local id = (y+j)*columns+(x+k)%columns
				assert(not cuts[id],"Пересечение устьев")
				cuts[id] = true
			end
		end
		for j=0,8*span-1 do
			local angle = tau*j/(8*span)
			local cx,cy = math.cos(angle),math.sin(angle)
			-- Равномерный обход квадрата с началом на правой стороне.
			local side = math.floor((j+span)/(span*2))
			local offset = (j+span)%(span*2)-span
			local dx = math.round(span*math.cos(side*math.pi/2)-offset*math.sin(side*math.pi/2))
			local dy = math.round(span*math.sin(side*math.pi/2)+offset*math.cos(side*math.pi/2))
			local id = (y+dy)*columns+(x+dx)%columns
			assert(not boundary[id],"Общие углы соседних устьев")
			boundary[id] = (normal+(right*cx+flow.up*cy)*flow.opening).Unit
			flow.perimeter[j+1] = id
		end
	end
	return cuts,boundary
end

local function build(mesh,flows,skin)
	local uv={}
	local plain=mesh:AddUV(Vector2.new(.008,.008))
	local cuts,boundary = layOut(flows)
	local ids,normals,colors,points,highlights = {},{},{},{},{}
	local function vertex(point,color)
		local id = mesh:AddVertex(point)
		normals[id] = mesh:AddNormal()
		colors[id] = color
		return id
	end
	local function face(a,b,c)
		local f = mesh:AddTriangle(a,b,c)
		mesh:SetFaceNormals(f,{normals[a],normals[b],normals[c]})
		mesh:SetFaceColors(f,{colors[a],colors[b],colors[c]})
		if uv[a] and uv[b] and uv[c] then
			mesh:SetFaceUVs(f,{uv[a],uv[b],uv[c]})
		else
			mesh:SetFaceUVs(f,{plain,plain,plain})
		end
	end
	local function point(x,y)
		local index = y*columns+((y==0 or y==rows) and 0 or x%columns)
		if ids[index] then return ids[index] end
		local d = boundary[index] or direction(x,y)
		local radial,tint = surface(d)
		if skin then tint=Color3.fromRGB(228,216,218) end
		local color = mesh:AddColor(tint,1)
		local id = vertex(d*radial,color)
		if skin then
			local r=math.sqrt(d.X^2+d.Y^2)
			local factor=.462*math.atan2(r,math.abs(d.Z))*2/math.pi/math.max(1e-6,r)
			uv[id]=mesh:AddUV(Vector2.new(.5+d.X*factor,.5-d.Y*factor))
		end
		ids[index] = id
		local az = 4*d.Y+3*d.X-5*d.Z
		local p = {id=id,dir=d,base=radial,a=math.cos(az),b=math.sin(az),tint=tint,color=color}
		-- Свет проходит по спиральным складкам и затухает в тёмных ложбинах.
		local spiral = 5*d.Y+3*d.X+7*d.Z+radial*17
		p.u,p.v = math.cos(spiral),math.sin(spiral)
		-- Только точки рядом с устьем получают импульс. Привязка постоянна.
		local range = blood.WaveRadius
		for _,flow in flows do
			local distance = (flow.normal-d).Magnitude
			if distance<range then
				p.flow = flow
				range = distance
			end
		end
		if p.flow then
			local blend = 1-range/blood.WaveRadius
			local phase = math.max(0,range-p.flow.opening)*11
			p.weight = blend*blend*p.flow.density
			p.cos,p.sin = math.cos(phase),math.sin(phase)
			local f = p.flow
			local side = d:Dot(f.right)
			local around = d:Dot(f.up)
			local streak = math.abs(side+.39*around+1.23*around*around)
			p.trail = math.max(0,1-streak/.095)*(1-range/blood.WaveRadius)
		end
		points[#points+1] = p
		return id
	end
	for y=0,rows-1 do
		for x=0,columns-1 do
			if not cuts[y*columns+x] then
				local a,b,c,d = point(x,y),point(x+1,y),point(x+1,y+1),point(x,y+1)
				if y>0 then face(a,b,c) end
				if y<rows-1 then face(a,c,d) end
			end
		end
	end
	-- Сшиваем кольца разных размеров, следуя за углом следующей вершины.
	local function join(outer,inner)
		local m,n = #outer,#inner
		local i,j = 0,0
		while i<m or j<n do
			local a,b = outer[1+i%m],inner[1+j%n]
			if (2*i+1)*n <= (2*j+1)*m then
				i += 1
				face(a,outer[1+i%m],b)
			else
				j += 1
				face(a,inner[1+j%n],b)
			end
		end
	end
	local tones = {}
	for i,c in cfg.Tones do
		tones[i] = mesh:AddColor(Color3.fromHex(string.format("%06x",c)),1)
	end
	for i,flow in flows do
		local prev = flow.perimeter
		for k,index in prev do prev[k] = assert(ids[index]) end
		flow.sections,flow.offsets = {},{}
		local sides = i<=cfg.MainStreams and cfg.MainSides or cfg.FineSides
		for k=1,sides do
			local a = tau*(k-1)/sides
			flow.offsets[k] = Vector2.new(math.cos(a),math.sin(a))
		end
		for j=1,flow.count do
			local ring = table.create(sides)
			local small = flow.opening*(1-j/(flow.count+1))
			for k,uv in flow.offsets do
				local d = (flow.normal+(flow.right*uv.X+flow.up*uv.Y)*small).Unit
				local ci = i<=cfg.MainStreams and cfg.MainTones[k] or cfg.FineTones[k]
				local color = tones[ci]
				if j<=#blood.Neck then
					local _,base = surface(d)
					local wet = mesh:GetColor(color)
					color = mesh:AddColor(base:Lerp(wet,(j/#blood.Neck)^.8),1)
				end
				if ci==4 or ci==11 or ci==8 or ci==2 then
					local tint = mesh:GetColor(color)
					color = mesh:AddColor(tint,1)
					highlights[#highlights+1] = {
						color=color,flow=flow,base=tint:Lerp(blood.Dark,ci==4 and .66 or .31),
						shine=tint:Lerp((ci==4 or ci==11) and blood.Glint or blood.Bright,
							ci==4 and .72 or ci==11 and .38 or .43),ring=j,offset=k*1.14,
					}
				end
				ring[k] = vertex(d,color)
			end
			if flow.fork and j==flow.cut+1 then
				-- Пропускаем два сектора для каждой ветви. У ветви и ствола
				-- одни и те же шесть вершин в основании развилки.
				local omitted = {}
				for _,branch in flow.branches do
					local k = branch.sector
					local b,c = k%sides+1,(k+1)%sides+1
					assert(not omitted[k] and not omitted[b])
					omitted[k],omitted[b] = true,true
					branch.seam = {prev[k],prev[b],prev[c],ring[c],ring[b],ring[k]}
				end
				for k=1,sides do
					if not omitted[k] then
						local b = k%sides+1
						face(prev[k],prev[b],ring[k])
						face(prev[b],ring[b],ring[k])
					end
				end
			else
				join(prev,ring)
			end
			flow.sections[j],prev = ring,ring
		end
		flow.tip = vertex(flow.normal,tones[1])
		for k,id in prev do face(id,prev[k%#prev+1],flow.tip) end
		flow.base = surface(flow.normal)
	end
	for _,flow in flows do
		for _,branch in flow.branches do
			local prev = branch.seam
			branch.sections,branch.offsets,branch.coating = {},{},{}
			for k in cfg.ForkColors do
				local a = tau*(k-1)/#cfg.ForkColors
				branch.offsets[k] = Vector2.new(math.cos(a),math.sin(a))
				local source=colors[prev[k]]
				local tint=mesh:GetColor(source)
				branch.coating[k]={src=source,color=mesh:AddColor(tint,1),base=tint,
					wet=mesh:GetColor(tones[cfg.ForkColors[k]])}
			end
			for j=1,cfg.ForkSegments do
				local ring = {}
				for k,ci in cfg.ForkColors do
					ring[k] = vertex(flow.normal,branch.coating[k].color)
				end
				join(prev,ring)
				branch.sections[j],prev = ring,ring
			end
			branch.tip = vertex(flow.normal,branch.coating[2].color)
			for k,id in prev do face(id,prev[k%#prev+1],branch.tip) end
		end
	end
	return points,highlights
end

-- Reserve one empty mesh while the lobby has headroom, populate it only
-- after terrain work is finished. Release the reservation on cancelled loads.
function Fluid.reserve(model)
	local ok,mesh=pcall(AssetService.CreateEditableMesh,AssetService)
	if not ok or not mesh then return end
	local slot={mesh=mesh}
	model.Destroying:Once(function()
		if slot.mesh then slot.mesh:Destroy() slot.mesh=nil end
	end)
	return slot
end
function Fluid.createFluid(flows,slot)
	local points,highlights
	local mesh=slot and slot.mesh or AssetService:CreateEditableMesh()
	if not mesh then error("BloodOrb mesh budget exhausted") end
	if slot then slot.mesh=nil end
	local loaded,image=pcall(coating)
	if not loaded then warn('BloodOrb material',image) image=nil end
	local ok,result = pcall(function()
		points,highlights = build(mesh,flows,image)
		mesh:RemoveUnused()
		local orb=AssetService:CreateMeshPartAsync(Content.fromObject(mesh))
		if image then orb.TextureContent=Content.fromObject(image) end
		return orb
	end)
	if not ok then mesh:Destroy() if image then image:Destroy() end error(result) end
	if image then result.Destroying:Once(function() image:Destroy() end) end
	result:SetAttribute("Marbled",image~=nil)
	result:SetAttribute("Faces",#mesh:GetFaces())
	result.Anchored = true
	result.CanCollide,result.CanTouch,result.CanQuery,result.CastShadow = false,false,false,false
	-- Обновляем позиции пакетом. Изменяемая сетка не обязана выдавать
	-- последовательные идентификаторы, поэтому индексы собираем один раз.
	local vertices = mesh:GetVertices()
	local index = {}
	for i,id in vertices do index[id]=i end
	local positions = mesh:BatchGetValues(vertices)
	local colorIds,tints = {},{}
	for _,p in points do
		p.id = index[p.id]
		colorIds[#colorIds+1] = p.color
		p.color = #colorIds
	end
	local colorIndex = {}
	for _,h in highlights do
		colorIndex[h.color] = #colorIds+1
		colorIds[#colorIds+1] = h.color
		h.color = #colorIds
	end
	for _,f in flows do
		for _,ring in f.sections do
			for i,id in ring do ring[i]=index[id] end
		end
		f.tip = index[f.tip]
		for _,branch in f.branches do
			for k,id in branch.seam do
				branch.seam[k]=index[id]
				local layer=branch.coating[k]
				layer.src=colorIndex[layer.src]
				colorIds[#colorIds+1]=layer.color
				layer.color=#colorIds
			end
			for _,ring in branch.sections do
				for k,id in ring do ring[k]=index[id] end
			end
			branch.tip=index[branch.tip]
		end
	end
	local function commit(t)
		for _,h in highlights do
			local f=h.flow
			local s=f.along[h.ring] or 0
			local wave=.5+.5*math.sin(f.angle+s*29+h.offset*.27)
			local fleck=.5+.5*math.sin(h.offset+s*91+t*7.2)
			local wet=.07+.61*wave^4+.23*fleck^6+.15*f.merge
			tints[h.color]=h.base:Lerp(h.shine,math.min(1,wet)*f.growth)
		end
		for _,flow in flows do
			for _,branch in flow.branches do
				local amount=math.min(1,branch.extent*3)
				for _,layer in branch.coating do
					local source=tints[layer.src] or layer.base
					tints[layer.color]=source:Lerp(layer.wet,amount)
				end
			end
		end
		mesh:BatchSetValues(vertices,positions)
		mesh:BatchSetValues(colorIds,tints)
	end
	local function deform(t)
		local a,b = blood.Ripple*math.sin(2*t),blood.Ripple*math.cos(2*t)
		local sa,sb = math.cos(t*1.6),math.sin(t*1.6)
		for _,p in points do
			local swirl = .5+.5*(sa*p.u+sb*p.v)
			local r = p.base+a*p.a+b*p.b+.035*swirl^2
			local shine = .18*swirl^5
			local f = p.flow
			if f then
				local wave = .5+.5*(p.cos*f.sine-p.sin*f.cosine)
				local weight = p.weight*f.growth*(1+.4*f.merge)
				r += blood.Swell*weight*(.45+wave)
				local streak = p.trail*f.growth*wave*wave
				r += .026*streak
				shine += weight*.26*wave^3+.22*streak
			end
			if image then
				local wave=.82+.17*swirl+.46*shine
				tints[p.color]=Color3.new(math.min(1,wave),math.min(1,wave*.91),math.min(1,wave*.94))
			else
				tints[p.color]=p.tint:Lerp(blood.Glint,shine)
			end
			positions[p.id] = p.dir*r
		end
		for _,f in flows do
			local d = f.normal
			local az = 4*d.Y+3*d.X-5*d.Z
			local pressure = blood.Swell*f.density*f.growth*(.45+f.pressure)*(1+.4*f.merge)
			f.radius = f.base+a*math.cos(az)+b*math.sin(az)+pressure*(1-f.opening/blood.WaveRadius)^2
		end
	end
	return result,deform,mesh,positions,commit
end

return Fluid
