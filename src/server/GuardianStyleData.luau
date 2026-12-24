-- Страж адаптации. Крылья и кольцо из авторской модели движутся независимо.
local V,rgb=Vector3.new,Color3.fromRGB
local onyx,slate=rgb(28,27,42),rgb(57,61,73)
local shell,ivory=rgb(181,192,185),rgb(232,230,212)
local gold,bronze=rgb(233,184,99),rgb(138,94,58)
local sash,fire=rgb(116,40,52),rgb(255,97,65)
local pieces={}
local function add(socket,name,size,at,color,z,x)
	table.insert(pieces,{socket=socket,name=name,size=size,color=color,
		offset=CFrame.new(at)*CFrame.Angles(math.rad(x or 0),0,math.rad(z or 0))})
end
add("Head","Crown",V(1.32,.34,1.19),V(0,.438,0),shell)
add("Head","Mask",V(1.12,.39,.2),V(0,-.309,-.52),ivory)
add("Head","Seal",V(.224,.224,.098),V(0,.235,-.669),gold,45)
add("Head","Ember",V(.127,.127,.072),V(0,.235,-.741),fire,45)
add("Head","Jaw",V(.57,.064,.03),V(0,-.32,-.635),onyx)
for i=-2,2 do
	add("Head","Tooth",V(.043,.134,.034),V(i*.117,-.31,-.64),onyx,8*i)
end
for _,side in {"Left","Right"} do
	local s=side=="Left" and -1 or 1
	add("Head","Brow",V(.667,.24,.191),V(.337*s,.24,-.545),ivory,21*s)
	add("Head","Gaze",V(.349,.059,.046),V(.263*s,.004,-.554),fire,18*s)
	add("Head","Cheek",V(.213,.53,.442),V(.517*s,-.202,-.38),shell,-s*16)
	add("Head","Temple",V(.164,.46,.59),V(.621*s,.10,.01),gold,s*17)
	add("Head","Crest",V(.153,.659,.586),V(.733*s,.344,.001),ivory,-s*32,25)
	add("UpperTorso","Plate",V(.773,.48,.227),V(.413*s,.204,-.402),ivory,s*9)
	for i=1,3 do
		add("UpperTorso","Rib",V(.639-.067*i,.119,.176),V(.334*s,.039-.157*i,-.37),shell,s*17)
	end
	local arm=side.."UpperArm"
	local armColor=s==1 and slate or ivory
	add(arm,"Pauldron",V(.924,.45,.915),V(.066*s,.277,0),armColor,-s*16)
	add(arm,"Border",V(.95,.071,.951),V(.102*s,.117,0),gold,-s*16)
	add(arm,"Crest",V(.26,.26,.097),V(.04*s,.313,-.48),s==1 and fire or bronze,45)
	local fore=side.."LowerArm"
	add(fore,"Cuff",V(.719,.58,.751),V(0,0,0),armColor)
	for i=-1,1 do
		add(fore,"Band",V(.764,.074,.784),V(0,i*.205,0),i==0 and (s==1 and fire or bronze) or gold,s*6)
	end
	add(side.."Hand","Gauntlet",V(.63,.296,.624),V(0,.05,0),armColor)
	add(side.."UpperLeg","Cloth",V(.735,.96,.197),V(.074*s,.003,-.428),slate,s*9)
	add(side.."UpperLeg","Braid",V(.74,.069,.209),V(.134*s,-.377,-.437),gold,s*9)
	add(side.."LowerLeg","Shin",V(.716,.884,.821),V(0,-.033,0),shell)
	add(side.."LowerLeg","Knee",V(.429,.429,.169),V(0,.309,-.424),ivory,45)
	add(side.."LowerLeg","Band",V(.741,.109,.872),V(0,-.376,0),bronze)
	add(side.."Foot","Toe",V(.722,.34,.57),V(0,.026,-.263),slate)
end
add("UpperTorso","Core",V(.383,.383,.128),V(0,.125,-.54),onyx,45)
add("UpperTorso","Inset",V(.259,.259,.092),V(0,.125,-.62),gold,45)
add("UpperTorso","Pulse",V(.136,.136,.049),V(0,.125,-.695),fire,45)
add("LowerTorso","Belt",V(1.806,.329,1.069),V(0,.043,0),sash,6)
add("LowerTorso","Clasp",V(.342,.342,.185),V(-.394,.026,-.535),gold,45)
add("LowerTorso","Tail",V(.337,1.271,.133),V(-.668,-.514,-.63),sash,-24)
-- Центральная линия спины. Позвонки шевелятся вместе с нагрудником.
add("UpperTorso","Spine",V(.27,1.24,.19),V(0,.01,.421),onyx)
for i=0,5 do
	local y=.51-i*.197
	local w=.45-i*.029
	local z=.539+.079*math.sin(math.pi*i/5)
	add("UpperTorso","Vertebra",V(w,.174,.254),V(0,y,z),i==0 and gold or shell)
	add("UpperTorso","Pivot",V(.103,.103,.08),V(0,y,z+.145),i%2==0 and gold or bronze,45)
end
add("LowerTorso","SpinalLock",V(.32,.32,.16),V(0,.04,.57),gold,45)
add("LowerTorso","Seal",V(.213,.213,.178),V(0,.04,.596),onyx,45)
return {pieces=pieces,default=onyx,body={LeftUpperArm=shell,LeftHand=shell,LeftLowerArm=shell,LowerTorso=slate}}
