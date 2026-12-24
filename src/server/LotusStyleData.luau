-- Лотосная целительница. Шёлковое одеяние с нефритовыми пластинами и цветами.
local V = Vector3.new
local rgb = Color3.fromRGB
local skin = rgb(244, 198, 169)
local ink = rgb(31, 26, 52)
local hair = rgb(51, 40, 77)
local jade = rgb(26, 105, 108)
local moss = rgb(22, 65, 81)
local mint = rgb(96, 210, 185)
local silk = rgb(252, 235, 218)
local rose = rgb(229, 103, 151)
local pink = rgb(255, 171, 197)
local gold = rgb(239, 191, 99)
local pieces = {}
local function piece(socket, name, size, pos, color, roll, pitch, oval)
	table.insert(pieces, {
		socket = socket, name = name, size = size, color = color,
		offset = CFrame.new(pos) * CFrame.Angles(math.rad(pitch or 0), 0, math.rad(roll or 0)),
		shape = oval and Enum.PartType.Ball or nil,
	})
end

local function bloom(socket, center, scale)
	for i=-2,2 do
		local a = math.rad(i*38)
		local shift = V(math.sin(a)*.155,math.cos(a)*.155,math.abs(i)*.047)
		piece(socket,"Petal",V(.179,.38,.119)*scale,center+shift*scale,
			i==0 and silk or math.abs(i)==1 and pink or rose,-i*38,0,true)
	end
	piece(socket,"Pollen",V(.161,.14,.12)*scale,center+V(0,.034,-.066)*scale,gold,0,0,true)
end

piece("Head","Chignon",V(.91,.776,.81),V(0,.871,.167),hair,0,0,true)
piece("Head","Hairpin",V(1.42,.056,.071),V(0,.861,.179),gold,12)
piece("Head","Crown",V(1.31,.385,1.215),V(0,.488,.018),hair)
piece("Head","Nape",V(1.267,.925,.408),V(0,.014,.417),ink)
piece("Head","Fringe",V(.79,.244,.173),V(-.257,.371,-.54),hair,19)
piece("Head","Parting",V(.608,.214,.175),V(.344,.412,-.542),hair,-23)
piece("Head","Lips",V(.126,.027,.029),V(0,-.254,-.546),rose)
bloom("Head",V(.546,.334,-.648),1.08)
piece("UpperTorso","Kimono",V(1.735,1.189,.814),V(0,0,0),jade)
piece("UpperTorso","Collar",V(.503,.503,.11),V(0,.215,-.39),silk,45)
piece("LowerTorso","Obi",V(1.821,.452,1.016),V(0,.075,0),rose)
piece("LowerTorso","Girdle",V(1.848,.102,1.04),V(0,.075,0),gold)
bloom("LowerTorso",V(0,-.031,-.59),.91)
for _, s in {-1,1} do
	local limb = s < 0 and "Left" or "Right"
	local arm, wrist = limb.."UpperArm", limb.."LowerArm"
	piece("Head","Lock",V(.167,.962,.58),V(s*.591,-.064,-.324),ink,s*6)
	piece("Head","Pendant",V(.102,.244,.098),V(s*.682,-.39,-.417),gold,0,0,true)
	piece("Head","Brow",V(.224,.033,.036),V(s*.245,.13,-.55),hair,-s*7)
	piece("Head","Eye",V(.18,.149,.032),V(s*.245,-.009,-.55),silk)
	piece("Head","Iris",V(.118,.152,.036),V(s*.232,-.008,-.559),jade)
	piece("Head","Lash",V(.229,.048,.045),V(s*.257,.054,-.566),ink,s*7)
	piece("Head","Glint",V(.043,.047,.034),V(s*.231-.021,.011,-.575),silk)
	piece("Head","Blush",V(.139,.033,.029),V(s*.335,-.132,-.549),pink)
	piece("Head","Smile",V(.073,.026,.031),V(s*.091,-.239,-.547),rose,s*23)
	piece("UpperTorso","Lapel",V(.173,1.165,.092),V(s*.255,.021,-.45-s*.012),moss,-s*39)
	piece("UpperTorso","Embroidery",V(.044,1.217,.049),V(s*.279,.02,-.51-s*.009),gold,-s*39)
	piece(arm,"Shoulder",V(.861,.406,.911),V(s*.038,.255,0),moss,-s*11)
	piece(arm,"Edging",V(.884,.067,.944),V(s*.019,.092,0),gold,-s*11)
	bloom(arm,V(0,.131,-.511),.794)
	piece(wrist,"Sleeve",V(.765,.63,.806),V(0,.034,0),silk)
	piece(wrist,"JadeCuff",V(.801,.195,.84),V(0,-.233,0),jade)
	piece(wrist,"Bangle",V(.808,.061,.849),V(0,-.303,0),gold)
	piece(limb.."UpperLeg","Skirt",V(.859,1.82,.991),V(s*.061,-.341,0),jade,s*5)
	piece(limb.."UpperLeg","Border",V(.86,.114,1.006),V(s*.131,-1.16,0),mint,s*5)
	piece(limb.."UpperLeg","Ribbon",V(.184,1.804,.073),V(-s*.158,-.318,-.495),silk,s*5)
	piece(limb.."LowerLeg","Boot",V(.724,.72,.799),V(0,-.158,0),moss)
	piece(limb.."Foot","Sole",V(.714,.128,1.046),V(0,-.251,0),gold)
end
return {
	pieces = pieces, default = moss,
	body = {Head=skin, LeftHand=skin, RightHand=skin, LeftUpperArm=mint, RightUpperArm=mint,
		LeftLowerLeg=silk, RightLowerLeg=silk, LowerTorso=jade},
}
