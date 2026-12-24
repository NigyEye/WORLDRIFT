-- Связующий пустоты. Разомкнутый венец, маска и печати на запястьях.
local V = Vector3.new
local rgb = Color3.fromRGB
local ink = rgb(21, 17, 40)
local cloth = rgb(53, 38, 89)
local violet = rgb(94, 60, 157)
local silver = rgb(177, 166, 221)
local light = rgb(91, 246, 255)
local pearl = rgb(246, 229, 255)
local pieces = {}
local function piece(socket, name, size, offset, color, roll, pitch, yaw)
	table.insert(pieces, {
		socket = socket, name = name, size = size, color = color,
		offset = CFrame.new(offset) * CFrame.Angles(math.rad(pitch or 0), math.rad(yaw or 0), math.rad(roll or 0)),
	})
end

local function seal(socket, pos, width)
	piece(socket,"SealRim",V(width,width,.06),pos,silver,45)
	piece(socket,"SealVoid",V(width*.82,width*.82,.06),pos-V(0,0,.026),ink,45)
	piece(socket,"SealLight",V(width*.4,width*.4,.06),pos-V(0,0,.052),light,45)
end

-- Печать за спиной разбита на две дуги. Просветы оставляют контур головы читаемым.
for i = 0, 15 do
	if i % 4 ~= 0 then
		local angle = i * math.pi / 8
		local x,y = math.sin(angle),math.cos(angle)
		piece("UpperTorso","Orbit",V(.485,.096,.095),V(x*1.22,1.04+y*1.22,.84),silver,-i*22.5)
	elseif i ~= 8 then
		seal("UpperTorso",V(math.sin(i*math.pi/8)*1.22,1.04+math.cos(i*math.pi/8)*1.22,.84),.30)
	end
end
piece("Head","Hood",V(1.38,1.26,1.07),V(0,.035,.12),cloth)
piece("Head","Diadem",V(1.32,.22,1.24),V(0,.52,.025),violet)
piece("Head","Veil",V(1.17,.43,.13),V(0,-.335,-.538),cloth)
piece("Head","VeilFold",V(.43,.43,.08),V(0,-.315,-.59),violet,45)
seal("Head",V(0,.386,-.624),.234)
piece("UpperTorso","Mantle",V(1.88,.27,1.09),V(0,.475,0),violet)
piece("UpperTorso","Breastplate",V(1.73,1.15,.84),V(0,0,0),cloth)
seal("UpperTorso",V(0,.056,-.547),.49)
piece("LowerTorso","Sash",V(1.84,.39,1.03),V(0,.04,0),violet)
piece("LowerTorso","SashCord",V(1.86,.066,1.05),V(0,.06,0),silver)
seal("LowerTorso",V(0,.05,-.553),.242)
for _, s in {-1,1} do
	local limb = s < 0 and "Left" or "Right"
	local arm, wrist = limb.."UpperArm", limb.."LowerArm"
	piece("Head","HoodEdge",V(.16,1.12,.28),V(s*.594,.014,-.46),violet,-s*6)
	piece("Head","Eye",V(.306,.095,.044),V(s*.274,.037,-.55),light,s*13)
	piece("Head","EyeCore",V(.074,.131,.047),V(s*.252,.037,-.561),pearl)
	piece("Head","Brow",V(.372,.047,.046),V(s*.294,.153,-.553),silver,s*16)
	piece("Head","CrownArc",V(.23,.66,.295),V(s*.725,.526,-.38),violet,-s*32)
	piece("Head","CrownTip",V(.101,.36,.176),V(s*.86,.87,-.38),light,s*13)
	piece("UpperTorso","CrossTrim",V(.112,.91,.065),V(s*.445,.025,-.476),silver,-s*45)
	piece(arm,"Shell",V(.91,.581,.9),V(s*.063,.189,0),violet,-s*14)
	piece(arm,"Ridge",V(.946,.081,.94),V(s*.12,.391,0),silver,-s*14)
	piece(arm,"Inlay",V(.1,.45,.055),V(s*.3,.185,-.47),silver,-s*14)
	piece(arm,"Fin",V(.195,.66,.55),V(s*.415,.424,.04),cloth,-s*34)
	piece(wrist,"Bracer",V(.717,.532,.736),V(0,-.032,0),cloth)
	piece(wrist,"Band",V(.745,.077,.775),V(0,-.237,0),light)
	seal(wrist,V(0,.01,-.4),.256)
	piece(limb.."UpperLeg","Robe",V(.765,1.09,.135),V(s*.046,.011,-.457),cloth,-s*3)
	piece(limb.."UpperLeg","RobeBorder",V(.065,1.07,.04),V(-s*.225,.015,-.539),violet,-s*3)
	piece(limb.."LowerLeg","Boot",V(.756,.96,.85),V(0,-.044,0),ink)
	piece(limb.."LowerLeg","Anklet",V(.759,.075,.873),V(0,.298,0),silver)
	piece(limb.."Foot","Sole",V(.704,.096,1.03),V(0,-.261,0),violet)
end
return {
	pieces = pieces,
	body = {LeftUpperArm=cloth, RightUpperArm=cloth, LeftHand=violet, RightHand=violet},
	default = ink,
}
