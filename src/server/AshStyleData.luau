-- Охотник пепла. Тёмный капюшон, медные пластины и шарф цвета углей.
local V,rgb=Vector3.new,Color3.fromRGB
local coal,slate,ash=rgb(31,28,39),rgb(57,57,76),rgb(125,130,148)
local leather,trim=rgb(99,51,42),rgb(188,108,58)
local scarf,flame,sun=rgb(177,48,23),rgb(247,92,24),rgb(255,199,76)
local skin,hair=rgb(192,119,78),rgb(43,27,34)
local pieces={}
local function add(socket,name,size,at,color,z,x)
	table.insert(pieces,{socket=socket,name=name,size=size,color=color,
		offset=CFrame.new(at)*CFrame.Angles(math.rad(x or 0),0,math.rad(z or 0))})
end
add("Head","Hood",V(1.43,1.3,1.06),V(0,.04,.16),slate)
add("Head","Crown",V(1.27,.22,1.19),V(0,.63,.03),coal)
add("Head","Mask",V(1.16,.41,.19),V(0,-.32,-.52),coal)
add("Head","Fringe",V(.22,.38,.09),V(-.12,.33,-.57),hair,-23)
add("Head","Streak",V(.105,.32,.07),V(.09,.35,-.59),ash,-23)
for _,side in {"Left","Right"} do
	local s=side=="Left" and -1 or 1
	add("Head","HoodFold",V(.24,1.09,.52),V(.59*s,.02,-.40),slate,s*6)
	add("Head","Peak",V(.79,.25,.4),V(.34*s,.48,-.51),slate,-s*17)
	add("Head","Piping",V(.76,.044,.08),V(.34*s,.375,-.714),trim,-s*17)
	add("Head","Brow",V(.32,.058,.035),V(s*.264,.156,-.56),hair,s*13)
	add("Head","Eye",V(.198,.132,.04),V(s*.26,.044,-.562),coal)
	add("Head","Iris",V(.094,.10,.03),V(s*.25,.042,-.588),sun)
	add("Head","Ember",V(.044,.145,.036),V(s*.47,-.316,-.614),trim,-9*s)
	add("UpperTorso","Lapel",V(.16,1.03,.095),V(.68*s,-.06,-.37),leather)
	local arm=side.."UpperArm"
	for i=0,1 do
		local at=V(.08*s,.34-.28*i,0)
		add(arm,"Mantle",V(.86,.32,.88),at,i==0 and slate or coal,-15*s)
		add(arm,"Rim",V(.88,.052,.90),at-V(0,.14,0),i==0 and trim or flame,-15*s)
	end
	local wrist=side.."LowerArm"
	add(wrist,"Bracer",V(.66,.53,.69),V(0,0,0),leather)
	for j=-1,1 do
		add(wrist,"Wrap",V(.696,.077,.731),V(0,.19*j,0),j==0 and trim or coal)
	end
	add(side.."UpperLeg","Flap",V(.57,.98,.15),V(.101*s,.08,-.43),slate,s*9)
	add(side.."UpperLeg","Seam",V(.56,.064,.17),V(.17*s,-.32,-.43),trim,s*9)
	add(side.."LowerLeg","Boot",V(.72,.93,.84),V(0,-.06,0),leather)
	add(side.."LowerLeg","Greave",V(.53,.79,.095),V(0,0,-.44),coal)
	add(side.."LowerLeg","Band",V(.77,.125,.92),V(0,.35,0),trim)
	add(side.."Foot","Sole",V(.72,.135,1.05),V(0,-.25,0),leather)
end
add("UpperTorso","Sash",V(1.94,.26,.1),V(0,.001,-.461),leather,30)
add("UpperTorso","Buckle",V(.37,.37,.09),V(.15,.082,-.531),trim,30)
add("UpperTorso","Inset",V(.24,.24,.05),V(.15,.082,-.60),coal,30)
add("UpperTorso","Coal",V(.13,.13,.06),V(.15,.082,-.64),sun,30)
add("UpperTorso","Scarf",V(1.75,.28,1.21),V(0,.51,0),scarf,-5)
add("UpperTorso","Fold",V(1.55,.14,1.25),V(0,.611,0),flame,5)
add("UpperTorso","Tail",V(.46,2.38,.13),V(.74,-.45,.89),scarf,19,-18)
add("UpperTorso","Tassel",V(.29,1.65,.11),V(.83,-.06,1.01),flame,32,-28)
add("LowerTorso","Belt",V(1.73,.26,1),V(0,.04,0),leather)
for i=-1,1 do
	add("LowerTorso","Pouch",V(.31,.36,.25),V(.38*i-.30,.04,-.55),trim)
	add("LowerTorso","Closure",V(.33,.145,.09),V(.38*i-.30,.129,-.67),leather)
end
return {pieces=pieces,default=coal,body={Head=skin,UpperTorso=slate,LeftHand=leather,RightHand=leather}}
