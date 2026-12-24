-- Native low-memory silhouettes for servers where editable mesh creation is unavailable.
local v,c=Vector3.new,Color3.fromRGB
local slate,oak,metal,brass=c(43,51,60),c(70,43,32),c(119,134,144),c(185,126,60)
return function(room,base,parts,anchor)
	room:SetAttribute("LowMemory",true)
	local function block(label,p,size,tint,material,angle)
		local part=anchor(room,label,p,size,tint,material or Enum.Material.Slate)
		if angle then part.CFrame*=CFrame.Angles(0,0,angle) end
		return part
	end
	local function mark(node)
		node:SetAttribute("PivotAt",base:PointToObjectSpace(node.Position))
		parts[node.Name]=node
	end
	if not parts.Floor then block("Basalt",v(0,-.35,2),v(24,.7,18),slate) end
	if not parts.MasonryA or not parts.MasonryB then
		block("LowWall",v(0,1.8,-4),v(20,3.6,1),slate)
		for _,s in {-1,1} do
			block("Flank",v(7*s,5,-4.1),v(8,10,1.5),slate)
			for _,x in {3.41,8.72} do block("Pier",v(s*x,2.3,-1),v(1.16,4.6,1.27),slate) end
			for i=0,10 do
				local a=i*.146
				block("Rib",v(s*(6.07+math.cos(a)*2.65),4.4+3.46*math.sin(a),-1),v(.668,.52,1.3),slate,nil,s*a)
			end
		end
	end
	for _,s in {-1,1} do
		if not parts[s<0 and "Blades" or "Plate"] then
			for _,y in {.39,2.49} do block("Crossbeam",v(s*5.97,y,-.4),v(3.96,.21,.38),oak) end
			for j=-1,1 do
				local x=s*5.97+1.22*j
				block("Plinth",v(x,1.31,-.42),v(.23,2.65,.42),oak)
				if s==1 then
					block("Helm",v(x,3.25,0),v(.62,.67,.67),metal,Enum.Material.Metal)
					block("Visor",v(x,3.32,.35),v(.56,.08,.08),slate)
					block("Cuirass",v(x,2.24,0),v(.86,1.23,.61),metal,Enum.Material.Metal)
					block("Mantle",v(x,2.66,.08),v(1.11,.18,.72),brass)
				else
					block("Votive",v(x,2.11,0),v(.239,2.61,.12),metal,Enum.Material.Metal)
					block("Sigil",v(x,3.34,0),v(.686,.134,.15),brass)
					block("Handle",v(x,3.7,0),v(.14,.66,.14),oak)
				end
			end
		end
	end
	if not parts.Master then mark(block("Master",v(0,2.31,-.31),v(2.31,3.21,1.52),oak)) end
	if not parts.Head then
		mark(block("Head",v(0,4.22,.31),v(1.36,1.41,1.3),c(124,96,79)))
		for _,s in {-1,1} do
			block("Horn",v(s*.699,4.91,.16),v(.27,1.04,.39),brass,nil,-s*.55)
			block("Eye",v(s*.27,4.21,1.063),v(.182,.063,.078),brass,Enum.Material.Neon)
			block("Brow",v(s*.292,4.39,.988),v(.41,.104,.185),slate,nil,s*.28)
			block("Sleeve",v(s*1.35,3.18,.12),v(.56,1.41,.84),oak,nil,s*.34)
		end
		block("Beard",v(0,3.55,.91),v(.8,.82,.39),metal)
	end
	if not parts.Mallet then mark(block("Mallet",v(-.264,2.56,1.24),v(.61,.85,.67),metal)) end
	if not parts.Hearth then
		block("Anvil",v(-.12,1.86,1.18),v(2.85,.373,1.39),slate)
		block("AnvilStand",v(-.16,.83,1.21),v(1.48,1.69,1.16),slate)
		block("Furnace",v(2.12,.81,.19),v(1.69,1.61,1.59),slate)
	end
end
