-- Одежда и лицо на стандартных сегментах боевого R15. Координаты локальны для сустава.
local V = Vector3.new
local rgb = Color3.fromRGB
local palette = {
	skin = rgb(232, 204, 189), shadow = rgb(51, 30, 45), ruby = rgb(219, 31, 65),
	ice = rgb(248, 242, 240), silver = rgb(202, 202, 222), ash = rgb(148, 143, 171),
	coat = rgb(82, 27, 55), wine = rgb(143, 32, 61), lining = rgb(50, 20, 42),
	plate = rgb(51, 45, 70), black = rgb(29, 24, 42), gold = rgb(215, 164, 94),
}
local pieces = {}
local function piece(socket, name, size, pos, color, roll, pitch, yaw)
	table.insert(pieces, {
		socket = socket, name = name, size = size, color = palette[color],
		offset = CFrame.new(pos) * CFrame.Angles(math.rad(pitch or 0), math.rad(yaw or 0), math.rad(roll or 0)),
	})
end
local function gem(socket, pos, size)
	piece(socket,"Setting",V(size,size,.07),pos,"gold",45)
	piece(socket,"Garnet",V(size*.69,size*.69,.09),pos - V(0,0,.035),"ruby",45)
end

piece("Head","HairCrown",V(1.31,.37,1.21),V(0,.52,.025),"silver")
piece("Head","HairBack",V(1.25,.84,.34),V(0,.12,.48),"ash")
piece("Head","Fringe",V(.75,.24,.23),V(-.22,.39,-.52),"ice",14)
piece("Head","Forelock",V(.23,.44,.17),V(-.29,.34,-.6),"silver",-26)
piece("Head","Parting",V(.53,.21,.23),V(.37,.45,-.5),"silver",-19)
piece("Head","Smile",V(.205,.033,.036),V(.048,-.255,-.55),"shadow",5)
piece("Head","Smirk",V(.085,.032,.036),V(.176,-.229,-.55),"shadow",27)
piece("Head","Fang",V(.044,.067,.035),V(.124,-.275,-.55),"ice")
piece("UpperTorso","Waistcoat",V(1.73,1.18,.81),V(0,0,0),"plate")
piece("UpperTorso","Cravat",V(.31,.63,.1),V(0,.25,-.437),"silver")
gem("UpperTorso",V(0,.235,-.53),.235)
piece("LowerTorso","Belt",V(1.79,.32,1.04),V(0,.045,0),"black")
gem("LowerTorso",V(0,.045,-.55),.255)
for _, side in {-1,1} do
	local prefix = side < 0 and "Left" or "Right"
	local arm, wrist = prefix.."UpperArm", prefix.."LowerArm"
	piece("Head","Temple",V(.16,.59,.78),V(side*.574,.208,.02),"silver",0,-9)
	piece("Head","Brow",V(.294,.055,.036),V(.273*side,.112,-.552),"shadow",side*16)
	piece("Head","Eye",V(.233,.108,.038),V(.269*side,.005,-.55),"ice",side*7)
	piece("Head","Iris",V(.095,.111,.044),V(.24*side,.005,-.559),"ruby")
	piece("Head","Pupil",V(.04,.087,.042),V(.237*side,.005,-.567),"shadow")
	piece("Head","Lid",V(.267,.037,.04),V(.274*side,.055,-.573),"shadow",side*9)
	piece("UpperTorso","Collar",V(.21,.76,.98),V(side*.705,.69,.08),"wine",-side*23)
	piece("UpperTorso","Lapels",V(.5,1.22,.16),V(side*.594,0,-.413),"coat")
	piece("UpperTorso","Facing",V(.225,1.18,.105),V(side*.33,0,-.493),"wine",-side*21)
	piece("UpperTorso","Braid",V(.032,1.18,.055),V(side*.235,-.03,-.54),"gold",-side*21)
	piece(arm,"Pauldron",V(.94,.49,1.01),V(.056*side,.28,0),"plate",-side*9)
	piece(arm,"Trim",V(.96,.066,1.035),V(.026*side,.066,0),"gold",-side*9)
	piece(arm,"Underplate",V(.81,.27,.87),V(0,-.077,0),"lining",-side*9)
	gem(arm,V(.066*side,.29,-.53),.215)
	piece(wrist,"Cuff",V(.69,.45,.73),V(0,-.086,0),"plate")
	piece(wrist,"CuffTrim",V(.71,.061,.75),V(0,-.27,0),"gold")
	piece(prefix.."UpperLeg","Coattail",V(.83,1.67,.17),V(0,-.18,.56),"coat",side*4, -8)
	piece(prefix.."LowerLeg","Boot",V(.756,.85,.857),V(0,-.112,0),"black")
	piece(prefix.."LowerLeg","BootRim",V(.78,.106,.88),V(0,.292,0),"coat")
end
return {
	pieces = pieces,
	body = {Head = palette.skin, UpperTorso = palette.coat, LowerTorso = palette.coat,
		LeftUpperArm = palette.coat, RightUpperArm = palette.coat,
		LeftLowerArm = palette.wine, RightLowerArm = palette.wine,
		LeftFoot = palette.black, RightFoot = palette.black},
	default = palette.black,
}

