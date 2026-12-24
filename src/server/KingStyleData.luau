-- Король нежити. Расколотый венец, тройная печать и ледяная мантия.
local V, rgb = Vector3.new, Color3.fromRGB
local midnight, steel, silver = rgb(13,21,34), rgb(49,77,104), rgb(153,196,217)
local velvet, frost = rgb(21,46,74), rgb(59,243,255)
local pieces = {}
local function plate(socket,name,size,at,color,roll,pitch)
	table.insert(pieces,{socket=socket,name=name,size=size,color=color,
		offset=CFrame.new(at)*CFrame.Angles(math.rad(pitch or 0),0,math.rad(roll or 0))})
end
local function seal(socket,at,k)
	for i,tint in ipairs({silver,midnight,frost}) do
		local d=(.56-.115*i)*k
		plate(socket,i==3 and "FrostSeal" or "Setting",V(d,d,.055),at-V(0,0,i*.04),tint,45)
	end
end

plate("Head","Helm",V(1.32,.42,1.22),V(0,.39,0),steel)
plate("Head","Circlet",V(1.36,.1,1.26),V(0,.28,0),silver)
plate("Head","Jaw",V(1.14,.36,.15),V(0,-.32,-.54),steel)
plate("Head","CrownShard",V(.19,.87,.19),V(0,.72,-.63),silver)
seal("Head",V(0,.37,-.70),.75)
plate("UpperTorso","Cuirass",V(1.8,1.03,1),V(0,0,0),steel)
plate("UpperTorso","Collar",V(1.94,.18,1.19),V(0,.51,0),silver)
plate("LowerTorso","Sash",V(1.78,.31,.99),V(0,0,0),velvet)
seal("UpperTorso",V(0,.06,-.66),1.2)
seal("LowerTorso",V(0,0,-.54),.7)
for _,side in {"Left","Right"} do
	local s=side=="Left" and -1 or 1
	plate("Head","Eye",V(.345,.088,.07),V(.29*s,.02,-.56),frost,14*s)
	plate("Head","Visor",V(.69,.13,.14),V(.34*s,.15,-.6),steel,13*s)
	plate("Head","Cheek",V(.2,.62,.22),V(.55*s,-.22,-.51),silver,-10*s)
	plate("Head","CrownShard",V(.16,.76,.27),V(.61*s,.64,-.42),silver,-19*s)
	plate("Head","CrownShard",V(.12,.49,.16),V(.33*s,.60,-.58),steel,-13*s)
	plate("UpperTorso","Mantle",V(1.01,3.35,.15),V(.54*s,-.99,1.07),velvet,6*s,-17)
	plate("UpperTorso","CapeTrim",V(.075,3.35,.17),V(.99*s,-.95,1.08),silver,6*s,-17)
	for i=0,2 do
		plate("UpperTorso","Rib",V(.94,.13,.11),V(.45*s,.25-i*.29,-.53),i==0 and silver or midnight,s*18)
		plate(side.."UpperArm","Pauldron",V(1.07-.09*i,.22,1.12-.065*i),V(.09*s,.48-.19*i,0),i==1 and silver or steel,-s*12)
	end
	plate(side.."UpperArm","CrownShard",V(.18,.67,.24),V(.38*s,.75,0),silver,-28*s)
	seal(side.."UpperArm",V(.1*s,.3,-.56),.72)
	plate(side.."LowerArm","Vambrace",V(.72,.76,.76),V(0,0,0),steel)
	plate(side.."LowerArm","Cuff",V(.77,.15,.8),V(0,-.27,0),silver)
	plate(side.."UpperLeg","Tasset",V(.74,.87,.13),V(0,.05,-.46),velvet)
	plate(side.."LowerLeg","RoyalGreave",V(.72,1,.86),V(0,.02,0),steel)
	seal(side.."LowerLeg",V(0,.29,-.45),.88)
	plate(side.."Foot","Sabatons",V(.74,.38,1.09),V(0,.04,0),steel)
end
return {default=midnight,body={LowerTorso=steel},pieces=pieces}
