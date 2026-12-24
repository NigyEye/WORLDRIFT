-- Reconstruct the corollas at the exact centres in the authored templates.
-- Adjacent lobes meet at a recessed valley. Both sides share one thin sheet.
local config=require(script.Parent:WaitForChild("CherryWeatherData"))
local petals,printSpec=config.Lobes,config.Print
local v=Vector3.new
local function shape(mesh,data,atlas,withPrint)
	local n,faces=buffer.readu16(data,0),buffer.readu16(data,2)
	local count=if n==12 then 1 else (n-40)/12
	assert(count%1==0 and faces==count*10+(n==12 and 0 or 20),"unexpected sakura petal topology")
	local function point(j)
		local k=4+j*19
		return v(buffer.readi16(data,k),buffer.readi16(data,k+2),buffer.readi16(data,k+4))/8192
	end
	local function normal(j)
		local k=10+j*19
		return v(buffer.readi8(data,k),buffer.readi8(data,k+1),buffer.readi8(data,k+2)).Unit
	end
	local colors,uvs={},{ }
	local function shade(j,power,warmth)
		local k=4+j*19+(atlas and not withPrint and 16 or 9)
		local r=math.min(255,math.round(buffer.readu8(data,k)*power))
		local g=math.min(255,math.round(buffer.readu8(data,k+1)*power*warmth))
		local b=math.min(255,math.round(buffer.readu8(data,k+2)*power*warmth))
		local key=r*65536+g*256+b
		if not colors[key] then colors[key]=mesh:AddColor(Color3.fromRGB(r,g,b),1) end
		return colors[key]
	end
	local blank=withPrint and mesh:AddUV(Vector2.new(.008,.008))
	local function texture(j)
		if not atlas then return end
		if withPrint then return blank end
		local key=buffer.readu32(data,16+j*19)
		if not uvs[key] then uvs[key]=mesh:AddUV(Vector2.new(key%65536,math.floor(key/65536))/65535) end
		return uvs[key]
	end
	local lo,hi=Vector3.one*999,Vector3.one*-999
	local function vertex(pos,nrm,col,uv)
		lo,hi=lo:Min(pos),hi:Max(pos)
		return {mesh:AddVertex(pos),mesh:AddNormal(nrm),col,uv}
	end
	local function tri(a,b,c)
		local f=mesh:AddTriangle(a[1],b[1],c[1])
		mesh:SetFaceNormals(f,{a[2],b[2],c[2]})
		mesh:SetFaceColors(f,{a[3],b[3],c[3]})
		if atlas then mesh:SetFaceUVs(f,{a[4],b[4],c[4]}) end
	end
	-- The four prints sit in quadrants. Share UV indices across corollas and
	-- retain the original diffuse colour at every baked vertex.
	local function petalUV(j,arm,lobe,source)
		if not withPrint then return texture(source) end
		local plate=j%4
		local key=plate*64+arm*#petals+lobe
		if not uvs[key] then
			local uv=Vector2.new(.5+plate%2,.5+math.floor(plate/2))
			if lobe>0 then
				local turn=arm*math.pi*2/5
				local along=Vector2.new(math.cos(turn),math.sin(turn))
				local cross=Vector2.new(-along.Y,along.X)
				local cut=petals[lobe]
				uv+=(along*cut[2]+cross*cut[1])*printSpec.Radius
			end
			uvs[key]=mesh:AddUV(uv*.5)
		end
		return uvs[key]
	end
	local tips={}
	-- A cluster still uses one draw call. Short dark pedicels connect each
	-- flower to the nearest earlier blossom instead of floating in space.
	local stems={}
	local bark=mesh:AddColor(Color3.fromRGB(71,53,49),1)
	local auburn=mesh:AddColor(Color3.fromRGB(116,83,72),1)
	local function stem(a,b,uv,j)
		local line=b-a
		if line.Magnitude<.007 then return end
		local x=(line.Unit:Cross(v(.85,.34,.24))).Unit*.00112
		local y=x:Cross(line.Unit)
		local offset=(x*math.sin(j)*1.8+y*.81)
		local p=a:Lerp(b,.55)+offset
		local a1=vertex(a+x,y.Unit,bark,uv)
		local a2=vertex(a-x,y.Unit,bark,uv)
		local p1=vertex(p+x*.82,y.Unit,auburn,uv)
		local p2=vertex(p-x*.82,y.Unit,bark,uv)
		local b1=vertex(b+x*.47,y.Unit,auburn,uv)
		local b2=vertex(b-x*.47,y.Unit,bark,uv)
		tri(a1,a2,p2) tri(a1,p2,p1)
		tri(p1,p2,b2) tri(p1,b2,b1)
	end
	for j=0,count-1 do
		local start=j*12
		local center=point(start)
		local axis=normal(start)
		local bowl=(point(start+1)-center).Magnitude*printSpec.Concavity
		local pigment=if withPrint then shade(start,printSpec.Strength,printSpec.TipTone) else shade(start,.78,.76)
		local base=vertex(center-axis*bowl,axis,pigment,petalUV(j,0,0,start))
		if j>0 then
			local near,dist=nil,math.huge
			for _,other in stems do
				local d=(center-other).Magnitude
				if d<dist then near,dist=other,d end
			end
			stem(near,center,texture(start),j)
		end
		stems[j+1]=center
		local head,prev
		for i=1,5 do
			local key=start+i
			local arm=point(key)-center
			local cross=axis:Cross(arm)
			local d=arm.Magnitude
			if cross:Dot(point(start+i%5+1)-center)<0 then cross=-cross end
			local tilt=math.sin(j*23.32+i*3.1)
			for k,cut in petals do
				local radial=arm*cut[2]+cross*cut[1]
				local p=center+radial+axis*(d*(cut[3]+tilt*.061*cut[2]))
				local bend=(axis-radial.Unit*(.15+tilt*.06)-cross.Unit*(cut[1]*.83)).Unit
				local current=vertex(p,bend,shade(key,cut[4],1),petalUV(j,i,k,key))
				if prev then tri(base,prev,current) else head=current end
				prev=current
				-- Actual endpoints, not points on the cluster's bounding box.
				if k==5 then table.insert(tips,p) end
			end
		end
		tri(base,prev,head)
	end
	-- Keep the five original leaf blades, removing reverse-face duplicates.
	local first=count*12
	local blades={}
	for j=first,n-1 do
		if (j-first)%8<4 then
			blades[j]=vertex(point(j),normal(j),shade(j,.86,1),texture(j))
		end
	end
	for i=count*10,faces-1 do
		local k=4+n*19+i*6
		local a,b,c=buffer.readu16(data,k),buffer.readu16(data,k+2),buffer.readu16(data,k+4)
		if blades[a] and blades[b] and blades[c] then tri(blades[a],blades[b],blades[c]) end
	end
	local mid=(lo+hi)*.5
	for i,p in tips do tips[i]=p-mid end
	return tips
end
return shape
