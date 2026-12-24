-- Дуэлянт бури. Серебряные пряди, тёмный доспех и раздвоенный плащ.
local V,rgb=Vector3.new,Color3.fromRGB
local void,blue,steel=rgb(23,24,51),rgb(45,60,134),rgb(102,131,197)
local trim,sky,ice=rgb(183,204,245),rgb(40,207,255),rgb(172,252,255)
local hair,shadow,skin=rgb(196,207,237),rgb(115,135,193),rgb(174,109,91)
local violet=rgb(99,60,173)
local pieces={}
local function add(socket,name,size,at,color,z,x)
	table.insert(pieces,{socket=socket,name=name,size=size,color=color,
		offset=CFrame.new(at)*CFrame.Angles(math.rad(x or 0),0,math.rad(z or 0))})
end
add("Head","Nape",V(1.3,1.08,.56),V(0,.09,.37),shadow)
add("Head","Crown",V(1.32,.29,1.17),V(0,.53,.01),hair)
add("Head","Fringe",V(.22,.53,.18),V(-.047,.36,-.58),hair,-24)
add("Head","Smirk",V(.21,.036,.03),V(.034,-.26,-.555),void,7)
add("Head","Scar",V(.043,.29,.028),V(.32,-.079,-.556),trim,-17)
for i=-2,2 do
	add("Head","Sweep",V(.25,.55+.048*i,.79),V(i*.242,.64+.045*i,.045),i==-2 and shadow or hair,-28,30)
end
for _,side in {"Left","Right"} do
	local s=side=="Left" and -1 or 1
	add("Head","Temple",V(.131,.49,.59),V(.572*s,.219,-.101),shadow,7*s,19)
	add("Head","Wisp",V(.135,.139,.69),V(.621*s,.275,-.038),hair,0,-23)
	add("Head","Lock",V(.18,.43,.2),V(.482*s,.325,-.51),hair,s*17)
	add("Head","Brow",V(.31,.059,.03),V(.264*s,.115,-.568),void,14*s)
	add("Head","Eye",V(.25,.114,.036),V(.253*s,.004,-.574),void,9*s)
	add("Head","Spark",V(.159,.075,.038),V(.234*s,.002,-.589),ice,9*s)
	add("Head","Stud",V(.087,.15,.13),V(.623*s,-.193,-.225),sky,45)
	add("UpperTorso","Collar",V(.73,.2,.91),V(.511*s,.514,.015),blue,21*s)
	add("UpperTorso","Chevron",V(.79,.18,.12),V(.447*s,.16,-.417),steel,s*25)
	add("UpperTorso","Flash",V(.71,.055,.13),V(.441*s,.046,-.42),sky,s*25)
	add("UpperTorso","Rib",V(.62,.115,.115),V(.49*s,-.239,-.4),blue,s*24)
	add("UpperTorso","Stream",V(.61,2.52,.092),V(.55*s,-.71,.884),violet,s*13,-17)
	add("UpperTorso","Edge",V(.072,2.53,.1),V(.823*s,-.657,.861),steel,s*13,-17)
	add(side.."Hand","Glove",V(.57,.4,.11),V(0,0,.178),void)
	add(side.."Hand","Sigil",V(.188,.188,.051),V(0,0,.246),steel,45)
	local arm=side.."UpperArm"
	add(arm,"Guard",V(.81,.55,.81),V(.065*s,.207,0),blue,-s*16)
	add(arm,"Crest",V(.91,.17,.89),V(.119*s,.504,0),steel,s*21)
	add(arm,"Glint",V(.91,.058,.9),V(.119*s,.55,0),ice,s*21)
	add(arm,"Fin",V(.195,.737,.524),V(.493*s,.448,0),blue,-s*31)
	add(arm,"FinTip",V(.069,.69,.541),V(.558*s,.419,0),sky,-s*31)
	add(side.."LowerArm","Vambrace",V(.688,.53,.701),V(0,0,0),blue)
	for j=-1,1 do
		add(side.."LowerArm","Coil",V(.706,.055,.721),V(0,j*.183,0),j==0 and sky or steel)
	end
	add(side.."UpperLeg","Skirt",V(.29,.83,.94),V(.306*s,.132,.029),blue,8*s)
	add(side.."UpperLeg","Stripe",V(.068,.824,.97),V(.321*s,.132,.029),steel,8*s)
	add(side.."LowerLeg","Boot",V(.742,1.02,.813),V(0,0,0),blue)
	add(side.."LowerLeg","Knee",V(.404,.404,.125),V(0,.315,-.433),steel,45)
	add(side.."LowerLeg","Rune",V(.126,.502,.087),V(0,-.065,-.479),sky)
	add(side.."Foot","Cap",V(.72,.279,.53),V(0,.025,-.278),steel)
end
add("UpperTorso","StormSeal",V(.432,.432,.104),V(0,.029,-.478),trim,45)
add("UpperTorso","Core",V(.331,.331,.089),V(0,.029,-.539),void,45)
add("UpperTorso","Thunder",V(.17,.17,.059),V(0,.029,-.612),sky,45)
add("LowerTorso","Sash",V(1.767,.27,1.034),V(0,.074,0),violet,-7)
add("LowerTorso","Knot",V(.292,.292,.179),V(.51,0,-.521),trim,45)
return {pieces=pieces,default=void,body={Head=skin,LeftHand=blue,RightHand=blue}}
