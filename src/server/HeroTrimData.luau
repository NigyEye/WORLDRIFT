-- Съёмные слои поверх базового костюма. Координаты локальные для каждой кости.
local V, rgb = Vector3.new, Color3.fromRGB
local cloth, metal, light = Enum.Material.Fabric, Enum.Material.Metal, Enum.Material.Neon
local ink, silver, gold = rgb(26,30,46), rgb(166,198,218), rgb(234,177,89)
local wine, ice, orchid = rgb(127,30,60), rgb(84,222,255), rgb(186,119,255)
local back, head = "UpperTorso","Head"
local all = {}
local function layer(hero)
	local pieces = {}
	all[hero] = pieces
	return function(socket,name,size,at,color,roll,pitch,material,shape)
		table.insert(pieces,{socket=socket,name=name,size=size,color=color,
			offset=CFrame.new(at)*CFrame.Angles(math.rad(pitch or 0),0,math.rad(roll or 0)),
			material=material or metal,shape=shape})
	end
end

local hunter=layer("ash_hunter")
local king=layer("undead_king")
local lotus=layer("lotus_healer")
local warden=layer("iron_warden")
local binder=layer("void_binder")
local reaper=layer("soul_reaper")
local wanderer=layer("pale_wanderer")
local storm=layer("storm_duelist")
local guardian=layer("mahoraga")

-- Свёрнутая походная накидка с двумя стяжками и пряжками.
hunter(back,"Bedroll",V(1.69,.55,.55),V(-.12,-.22,.69),rgb(115,59,43),-12,0,cloth,Enum.PartType.Cylinder)
lotus("LowerTorso","SilkKnot",V(.42,.42,.34),V(0,.01,.68),gold,45)
king(back,"WinterMedallion",V(.72,.72,.16),V(0,-.17,.93),silver,45,-17)
king(back,"FrostSealBack",V(.42,.42,.18),V(0,-.17,1.015),ice,45,-17,light)
warden(back,"SunDisk",V(.69,.69,.1),V(0,-.56,.915),gold,45,-14)
warden(back,"HeartSun",V(.39,.39,.11),V(0,-.56,.965),wine,45,-14)
binder(back,"Eclipse",V(.74,.74,.15),V(0,-.06,.53),ink,45)
binder(back,"SealLightBack",V(.36,.36,.19),V(0,-.06,.61),orchid,45,0,light)
guardian(back,"Spine",V(.35,1.15,.22),V(0,0,.395),ink)
reaper(back,"SoulStoneBack",V(.37,.37,.11),V(0,-.04,.68),orchid,45,-8,light)
storm(back,"Coil",V(.52,.52,.2),V(0,.17,.67),silver,45,-17)
storm(back,"RuneBack",V(.32,.32,.21),V(0,.17,.74),ice,45,-17,light)

for _,side in {"Left","Right"} do
	local s=side=="Left" and -1 or 1
	local arm=side.."UpperArm"
	hunter(back,"BuckleStrap",V(.14,.59,.59),V(-.12+s*.49,-.22-s*.104,.69),ink,-12,0,cloth,Enum.PartType.Cylinder)
	hunter(back,"BuckleStud",V(.19,.18,.07),V(-.12+s*.49,-.22-s*.104,.98),gold,-12)
	hunter(arm,"EmberMount",V(.32,.32,.09),V(.09*s,.27,-.461),ink,45)
	hunter(arm,"EmberInlay",V(.19,.19,.075),V(.09*s,.27,-.514),rgb(255,131,45),45,0,light)
	hunter(head,"HoodTie",V(.075,.52,.12),V(.723*s,-.22,-.255),gold,-9*s)
	hunter(side.."Foot","ToeBinding",V(.728,.12,1.06),V(0,-.133,0),rgb(129,72,48))

	-- Веерные складки оби и подвески с жемчугом.
	lotus("LowerTorso","ObiLoop",V(.88,.52,.25),V(.46*s,.09,.59),wine,17*s,0,cloth)
	lotus("LowerTorso","PetalFold",V(.72,.14,.12),V(.48*s,.095,.747),rgb(246,149,167),17*s,0,cloth)
	lotus("LowerTorso","SilkTrail",V(.29,1.66,.088),V(.4*s,-.82,.805),wine,18*s,-11,cloth)
	lotus(head,"Earring",V(.044,.54,.06),V(.657*s,-.36,-.28),gold)
	lotus(head,"PendantPearl",V(.18,.242,.18),V(.657*s,-.63,-.28),rgb(255,210,210),0,0,light,Enum.PartType.Ball)
	lotus(arm,"EmbroideryLoop",V(.14,.47,.47),V(.454*s,.201,0),gold,0,0,metal,Enum.PartType.Cylinder)
	lotus(arm,"PetalStone",V(.16,.27,.27),V(.487*s,.20,0),wine,0,0,metal,Enum.PartType.Ball)

	king(head,"CrownFin",V(.19,.71,.42),V(.68*s,.303,.21),silver,-17*s,22,metal,Enum.PartType.Wedge)
	king(head,"MaskVent",V(.037,.211,.054),V(.12*s,-.316,-.61),ink,9*s)
	king(arm,"WinterGuard",V(.21,.57,.67),V(.547*s,.303,0),ink,-13*s)
	king(arm,"FrostSealSide",V(.147,.399,.399),V(.646*s,.277,0),ice,-13*s,45,light)
	king(side.."UpperLeg","Tabard",V(.338,1.355,.09),V(-.201*s,-.119,-.569),rgb(12,34,65),0,0,cloth)
	king(side.."UpperLeg","RoyalGreaveBraid",V(.061,1.356,.096),V(-.066*s,-.119,-.578),silver)

	warden(back,"SunRay",V(.75,.11,.08),V(.432*s,-.407,.873),gold,s*26,-14)
	warden(back,"BannerEdge",V(.07,2.52,.07),V(.736*s,-.747,.951),gold,0,-14)
	warden(head,"EarDisc",V(.18,.54,.54),V(.634*s,-.04,.02),gold,0,0,metal,Enum.PartType.Cylinder)
	warden(head,"EarStud",V(.195,.31,.31),V(.645*s,-.04,.02),wine,0,0,metal,Enum.PartType.Cylinder)
	warden(arm,"WingBoss",V(.19,.46,.46),V(.535*s,.328,0),gold,0,0,metal,Enum.PartType.Cylinder)
	warden(arm,"SunRivet",V(.18,.22,.22),V(.591*s,.328,0),silver,0,0,metal,Enum.PartType.Ball)

	binder(head,"DiademTail",V(.119,.97,.189),V(.738*s,.18,.255),silver,-14*s,28)
	binder(head,"CrownTipJewel",V(.212,.212,.212),V(.843*s,.627,.49),orchid,45,0,light)
	binder(back,"Stole",V(.394,2.46,.13),V(.525*s,-.877,.732),rgb(54,27,93),s*13,-13,cloth)
	binder(back,"OrbitLine",V(.052,2.454,.15),V(.525*s,-.877,.74),silver,s*13,-13)
	binder(arm,"VoidCharm",V(.127,.414,.414),V(.468*s,.089,0),ink,0,45)
	binder(arm,"SealLightSide",V(.149,.239,.239),V(.502*s,.089,0),orchid,0,45,light)

	wanderer(back,"CourtTrain",V(.854,2.82,.16),V(.529*s,-.852,.826),wine,8*s,-15,cloth)
	wanderer(back,"CourtBraid",V(.064,2.786,.18),V(.853*s,-.806,.825),gold,8*s,-15)
	wanderer(arm,"Epaulette",V(.168,.32,.94),V(.487*s,.32,0),gold,-9*s)
	for i=-1,1 do
		wanderer(arm,"FringeCord",V(.103,.451-.083*math.abs(i),.123),V(.526*s,.016,i*.261),gold,7*s,0,cloth)
	end
	wanderer(head,"GarnetDrop",V(.122,.272,.132),V(.625*s,-.49,-.236),wine,0,45)

	for i=0,2 do
		local at=V((.28+i*.115)*s,.246-i*.27,.44+i*.085)
		guardian(back,"Vertebra",V(.595,.158,.205),V(.281*s,.309-i*.31,.44),i==1 and gold or silver,22*s)
		reaper(back,"BoneArc",V(.68-i*.07,.094,.084),at+V(0,-.235,.19),rgb(203,187,154),s*28,-8)
		storm(arm,"SparkVane",V(.128,.816-.112*i,.212),V(.443*s,.478-i*.117,.213-i*.235),i==0 and ice or silver,-s*44,29,metal,Enum.PartType.Wedge)
	end
	guardian(arm,"Aegis",V(.172,.54,.541),V(.507*s,.202,0),ink,-14*s,45)
	guardian(arm,"PulseSide",V(.204,.289,.294),V(.534*s,.201,0),gold,-14*s,45,light)
	guardian(head,"CrownRibbon",V(.15,.199,.814),V(.613*s,.178,.504),gold,0,-29)
	reaper(head,"TornVeil",V(.129,.76,.383),V(.677*s,-.302,.226),rgb(75,35,69),-6*s,-26,cloth)
	reaper(arm,"SoulCage",V(.152,.46,.46),V(.468*s,.216,0),ink,0,45)
	reaper(arm,"SoulStoneSide",V(.17,.293,.29),V(.507*s,.216,0),orchid,0,45,light)
	storm(head,"StormEar",V(.162,.44,.44),V(.628*s,-.068,.011),ink,0,0,metal,Enum.PartType.Cylinder)
	storm(head,"SparkDisc",V(.183,.262,.262),V(.64*s,-.068,.011),ice,0,0,light,Enum.PartType.Cylinder)
	storm(back,"RuneTrail",V(.082,2.18,.07),V(.483*s,-.631,.915),ice,13*s,-17)
end
-- Вышивка и чеканка на лицевой стороне костюмов.
local function insignia(id,socket,form,x,y,z,width,height,color,tilt)
	table.insert(all[id],{socket=socket,name="Chased"..form,form=form,
		offset=CFrame.new(x,y,z)*CFrame.Angles(0,0,math.rad(tilt or 0)),
		size=V(width,height,.07),material=metal,color=color})
end
for _,side in {"Left","Right"} do
	local s=side=="Left" and -1 or 1
	local leg=side.."UpperLeg"
	local arm=side.."UpperArm"
	insignia("iron_warden",arm,"Pinions",s*.15,.27,-.531,.78,.28,gold,-13*s)
	insignia("iron_warden",leg,"Pinions",0,.14,-.525,.57,.30,silver)
	insignia("lotus_healer",leg,"Rosette",s*.18,-.8,-.501,.39,.39,rgb(255,199,153),5*s)
	insignia("lotus_healer",side.."LowerArm","Rosette",0,.04,-.42,.37,.31,rgb(199,99,114))
	insignia("ash_hunter",leg,"Thunder",s*.1,.057,-.51,.342,.58,rgb(211,119,63),s*9)
	insignia("ash_hunter",side.."LowerLeg","Pinions",0,.085,-.5,.436,.33,gold)
	insignia("undead_king",leg,"Thunder",s*.144,.06,-.53,.39,.63,silver)
	insignia("undead_king",side.."LowerArm","Thunder",0,.055,-.409,.52,.57,silver)
	insignia("soul_reaper",leg,"Pinions",.029*s,-.257,-.52,.62,.48,orchid)
	insignia("pale_wanderer",side.."LowerArm","Rosette",0,-.045,-.38,.43,.33,gold)
	insignia("pale_wanderer",side.."LowerLeg","Thunder",0,-.07,-.46,.40,.58,gold)
	insignia("void_binder",leg,"Rosette",s*.09,-.18,-.54,.48,.54,orchid)
	insignia("storm_duelist",leg,"Lamellar",-.079*s,.07,-.451,.51,.74,rgb(62,73,137))
	insignia("pale_wanderer",leg,"Pinions",.054*s,.27,-.427,.45,.22,rgb(165,103,63))
	insignia("storm_duelist",arm,"Thunder",s*.062,.2,-.427,.58,.46,ice,-16*s)
	insignia("storm_duelist",side.."LowerArm","Pinions",0,.034,-.385,.57,.28,silver)
	insignia("mahoraga",side.."LowerLeg","Pinions",0,-.065,-.435,.63,.36,gold)
end
insignia("iron_warden","LeftLowerArm","Pinions",-.16,-.58,-.778,.98,.46,gold)
insignia("ash_hunter",back,"Pinions",.45,-.248,-.39,.51,.28,gold)
insignia("undead_king",back,"Filigree",0,.055,-.688,.89,.98,silver)
insignia("soul_reaper",back,"Filigree",0,.09,-.624,.83,.8,rgb(199,148,87))
insignia("storm_duelist",back,"Filigree",0,.048,-.55,.77,.94,ice)
insignia("pale_wanderer",back,"Filigree",0,.219,-.57,.5,.61,gold)
insignia("mahoraga",back,"Filigree",0,.1,-.595,.78,.95,gold)
insignia("lotus_healer",back,"Rosette",0,.207,-.481,.39,.33,wine)
insignia("void_binder",back,"Filigree",0,.09,-.62,.75,.9,orchid)
return table.freeze(all)
