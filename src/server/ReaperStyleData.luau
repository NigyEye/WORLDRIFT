-- Жнец душ. Костяная маска, мантия и полумесяц из осколков эха.
local V = Vector3.new
local rgb = Color3.fromRGB
local night = rgb(19, 21, 37)
local cloak = rgb(45, 37, 65)
local plum = rgb(87, 53, 95)
local steel = rgb(74, 85, 109)
local bone = rgb(226, 218, 196)
local brass = rgb(189, 147, 90)
local soul = rgb(91, 248, 201)
local pieces = {}
local grip = CFrame.new(0,0,-.27) * CFrame.Angles(0,math.rad(-68),0)
local function piece(socket, name, size, pos, color, roll, pitch, yaw)
	if socket=="RightHand" then
		pos=(pos-V(.269,0,-.243))*1.17
		size*=1.17
	end
	table.insert(pieces, {
		socket = socket, name = name, size = size, color = color,
		offset = (socket == "RightHand" and grip or CFrame.identity) * CFrame.new(pos) * CFrame.Angles(math.rad(pitch or 0), math.rad(yaw or 0), math.rad(roll or 0)),
	})
end

piece("Head","Cowl",V(1.47,1.33,1.17),V(0,.084,.08),cloak)
piece("Head","Visage",V(.96,.54,.145),V(0,.014,-.55),bone)
piece("Head","Jaw",V(.62,.27,.15),V(0,-.331,-.55),bone)
piece("Head","Nose",V(.094,.094,.038),V(0,-.159,-.625),night,45)
piece("UpperTorso","Surcoat",V(1.75,1.23,.89),V(0,0,0),cloak)
piece("UpperTorso","Scarf",V(1.88,.365,1.16),V(0,.449,0),plum,-6)
piece("UpperTorso","Clasp",V(.375,.375,.104),V(0,.15,-.578),brass,45)
piece("UpperTorso","SoulStone",V(.253,.253,.11),V(0,.15,-.607),soul,45)
piece("LowerTorso","Cord",V(1.787,.32,1.034),V(0,0,0),plum)
piece("LowerTorso","Buckle",V(.378,.27,.088),V(0,0,-.526),brass)
piece("LowerTorso","Inset",V(.261,.15,.07),V(0,0,-.561),night)
for _, s in {-1,1} do
	local limb = s < 0 and "Left" or "Right"
	local arm, wrist = limb.."UpperArm", limb.."LowerArm"
	piece("Head","HoodFold",V(.813,.32,.36),V(s*.323,.507,-.47+s*.006),cloak,-s*19)
	piece("Head","HoodSeam",V(.784,.048,.077),V(s*.304,.381,-.657),plum,-s*19)
	piece("Head","CowlEdge",V(.252,.964,.303),V(s*.583,-.035,-.484),cloak,s*8)
	piece("Head","Socket",V(.321,.207,.048),V(s*.239,.027,-.625),night,s*14)
	piece("Head","SoulEye",V(.194,.068,.048),V(s*.224,.014,-.646),soul,s*14)
	piece("Head","ToothGap",V(.043,.144,.048),V(s*.113,-.401,-.624),night)
	piece("UpperTorso","RibTop",V(.636,.118,.089),V(s*.433,-.079,-.455),steel,s*20)
	piece("UpperTorso","RibBase",V(.567,.1,.087),V(s*.393,-.321,-.455),steel,s*20)
	piece("UpperTorso","Cape",V(1.04,2.7,.148),V(s*.486,-.84,.662),cloak,s*5,-8)
	piece("UpperTorso","Hem",V(.11,2.68,.169),V(s*.927,-.8,.66),plum,s*5,-8)
	piece(arm,"Guard",V(.914,.51,.925),V(s*.064,.196,0),steel,-s*14)
	piece(arm,"LowerGuard",V(.818,.244,.858),V(s*.066,-.114,0),cloak,-s*14)
	piece(arm,"Edge",V(.945,.071,.96),V(s*.02,-.006,0),brass,-s*14)
	piece(arm,"Horn",V(.218,.602,.29),V(s*.352,.521,0),bone,-s*36)
	piece(wrist,"Glove",V(.68,.58,.714),V(0,-.021,0),night)
	for i=-1,1 do
		piece(wrist,"Binding",V(.708,.062,.741),V(0,i*.169,0),i==0 and soul or steel,s*8)
	end
	piece(limb.."UpperLeg","Tabard",V(.774,1.262,.136),V(s*.029,-.047,-.444),cloak,s*3)
	piece(limb.."UpperLeg","TabardTrim",V(.78,.087,.156),V(s*.056,-.59,-.442),plum,s*3)
	piece(limb.."LowerLeg","Boot",V(.73,.911,.865),V(0,-.065,0),night)
	piece(limb.."LowerLeg","Knee",V(.42,.42,.129),V(0,.273,-.407),steel,45)
end

-- Дуга лежит в плоскости жеста правой руки и следует за кистью.
piece("RightHand","EchoRod",V(.126,3.98,.126),V(.269,.432,-.243),steel)
for _,y in {-.482,.489,2.055,2.387,-1.49} do
	piece("RightHand","Ring",V(.186,.107,.186),V(.269,y,-.243),brass)
end
piece("RightHand","Focus",V(.346,.346,.28),V(.269,2.268,-.243),night,45)
piece("RightHand","Ember",V(.229,.229,.317),V(.269,2.268,-.243),soul,45)
for i=0,7 do
	local a = math.rad(65-i*13)
	local thickness = .29-.026*i
	local pos = V(.269,1.173+1.246*math.sin(a),.292-1.246*math.cos(a))
	piece("RightHand","Crescent",V(.142,.306,thickness),pos,steel,0,math.deg(a))
	piece("RightHand","Echo",V(.174,.308,.063),pos+V(0,-math.sin(a),math.cos(a))*thickness*.46,soul,0,math.deg(a))
end
return {
	pieces = pieces,
	body = {LeftUpperArm=plum, RightUpperArm=plum, LeftHand=steel, RightHand=steel},
	default = night,
}
