-- Замкнутые профили колеса в формате HeroBake v2. Ось вращения — Y.
-- Последний сектор каждого обода делит вершины с первым.
local V = Vector3
local gold = {242,178,61}
local light = {255,223,135}
local bronze = {153,82,28}
local dark = {67,40,33}
local tau = math.pi*2

return function(section)
	local verts,faces = {},{}
	local function vertex(pos,n,c)
		table.insert(verts,{pos,n,c})
		return #verts-1
	end
	local function quad(a,b,c,d)
		table.insert(faces,{a,b,c})
		table.insert(faces,{a,c,d})
	end
	local function radial(angle)
		return V.new(math.cos(angle),0,math.sin(angle))
	end
	local function rim(radius,thickness,color,steps)
		local base=#verts
		local sides=8
		for i=0,steps-1 do
			local r=radial(tau*i/steps)
			for j=0,sides-1 do
				local v=tau*j/sides
				local n=r*math.cos(v)+V.yAxis*math.sin(v)
				vertex(r*radius+n*thickness,n,color)
			end
		end
		for i=0,steps-1 do
			local a,b=base+i*sides,base+(i+1)%steps*sides
			for j=0,sides-1 do
				local k=(j+1)%sides
				quad(a+j,a+k,b+k,b+j)
			end
		end
	end
	-- Продольный профиль луча, включая оправу и жемчужину на конце.
	local profile={
		{.0,.102,bronze},{.25,.102,gold},{.33,.073,light},
		{.65,.046,gold},{.90,.056,gold},{1.04,.092,light},
		{1.13,.098,bronze},{1.15,.115,light},{1.21,.115,gold},{1.25,.087,bronze},
	}
	local function spoke(r)
		local side=r:Cross(V.yAxis)
		local base=#verts
		local sides=8
		for i,p in profile do
			for j=0,sides-1 do
				local a=j*tau/sides
				local n=V.yAxis*math.cos(a)+side*math.sin(a)
				vertex(r*p[1]+n*p[2],n,p[3])
			end
			if i>1 then
				local b=base+(i-1)*sides
				for j=0,sides-1 do
					local k=(j+1)%sides
					quad(b-sides+j,b-sides+k,b+k,b+j)
				end
			end
		end
	end
	local function pearl(center,size,color)
		local sides,rows=14,9
		local bottom=vertex(center-V.yAxis*size,-V.yAxis,color)
		for j=1,rows-1 do
			local lat=math.pi*(j/rows-.5)
			for i=0,sides-1 do
				local n=radial(i*tau/sides)*math.cos(lat)+V.yAxis*math.sin(lat)
				vertex(center+n*size,n,color)
			end
		end
		local top=vertex(center+V.yAxis*size,V.yAxis,color)
		for i=0,sides-1 do
			local k=(i+1)%sides
			table.insert(faces,{bottom,bottom+1+i,bottom+1+k})
			table.insert(faces,{top,top-sides+k,top-sides+i})
			for j=0,rows-3 do
				local b=bottom+1+j*sides
				quad(b+i,b+sides+i,b+sides+k,b+k)
			end
		end
	end
	if section=="WingL" or section=="WingR" then
		-- Маховые пластины с фасками, перья второго ряда и золотые ости.
		-- Сохраняем единый буфер и старые имена сокетов для поз и звёзд.
		local sign=section=="WingL" and -1 or 1
		local ink={32,27,42}
		local shell=sign<0 and {239,231,211} or {65,66,87}
		local edge=sign<0 and {255,250,231} or {134,140,165}
		local mid=sign<0 and {170,163,155} or {40,39,58}
		local function plate(x,y,z,dx,dy,w,d,col,lip)
			local span=V.new(dx*sign,dy,0)
			local axis=span.Unit
			local across=V.zAxis:Cross(axis)
			local start=V.new(sign*x,y,z)
			local function at(u,v,h)
				return start+span*u+across*(v*w)+V.zAxis*(h*d)
			end
			local function face(a,b,c,e,tint)
				local n=(b-a):Cross(c-a).Unit
				quad(vertex(a,n,tint),vertex(b,n,tint),vertex(c,n,tint),vertex(e,n,tint))
			end
			local levels={{0,.38,.32},{.12,.5,.5},{.90,.43,.5},{1,.35,.29}}
			local last
			for i,row in levels do
				local u,r,h=table.unpack(row)
				local nextRow={at(u,-r,-h),at(u,r,-h),at(u,r,h),at(u,-r,h)}
				if last then
					for j=1,4 do
						local k=j%4+1
						local tint=(i==4 or j==2 or j==4) and lip or col
						face(last[j],last[k],nextRow[k],nextRow[j],tint)
					end
				else
					face(nextRow[4],nextRow[3],nextRow[2],nextRow[1],mid)
				end
				last=nextRow
			end
			face(last[1],last[2],last[3],last[4],lip)
		end
		plate(.14,1.08,.54,1.51,1.13,.53,.41,mid,gold)
		for j=0,6 do
			local x,y,z=.76+.052*j,2.01-.147*j,.79+.065*j
			local dx,dy=2.79-.057*j-.025*j*j,1.09-.315*j
			plate(x,y,z,dx,dy,.45,.21,j%2==0 and shell or edge,mid)
			for _,side in {-1,1} do
				plate(x+.22*dx,y+.22*dy,z+side*.111,dx*.64,dy*.64,.049,.024,j%2==0 and gold or mid,edge)
				plate(x-.21,y-.07,z+side*.235,dx*.61,dy*.69,.328,.162,mid,ink)
				plate(x-.16,y-.04,z+side*.30,dx*.53,dy*.62,.226,.069,shell,edge)
				plate(x+.01,y-.02,z+side*.351,dx*.23,dy*.24,.062,.047,gold,light)
			end
		end
		for i=0,3 do
			local x,y=.44+i*.35,1.63+i*.23
			plate(x,y,.76,.53,.42,.327,.83,mid,gold)
			for _,side in {-1,1} do
				plate(x+.11,y+.08,.76+side*.43,.24,.22,.21,.067,gold,bronze)
				plate(x+.156,y+.12,.76+side*.47,.14,.13,.115,.041,ink,light)
			end
		end
	else
		rim(1.11,.072,gold,80)
		rim(.96,.025,light,80)
		rim(.268,.061,gold,32)
		rim(.184,.046,dark,32)
		pearl(V.zero,.168,light)
		for i=0,7 do
			local r=radial(i*tau/8)
			spoke(r)
			pearl(r*1.35,.157,gold)
		end
	end
	local bytes=buffer.create(4+12*#verts+6*#faces)
	buffer.writeu16(bytes,0,#verts)
	buffer.writeu16(bytes,2,#faces)
	local offset=4
	for _,v in verts do
		local pos,n,color=v[1],v[2],v[3]
		for j,axis in {"X","Y","Z"} do
			buffer.writei16(bytes,offset+(j-1)*2,math.round(pos[axis]*1024))
			buffer.writei8(bytes,offset+5+j,math.round(n[axis]*127))
			buffer.writeu8(bytes,offset+8+j,color[j])
		end
		offset+=12
	end
	for _,face in faces do
		for _,index in face do
			buffer.writeu16(bytes,offset,index)
			offset+=2
		end
	end
	return bytes
end
