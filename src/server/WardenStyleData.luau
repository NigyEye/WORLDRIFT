-- Железный страж. Знак гарнизона повторяется на щите и кирасе.
local V, rgb = Vector3.new, Color3.fromRGB
local ink, iron, steel = rgb(24,30,44), rgb(55,74,99), rgb(118,149,179)
local edge, brass = rgb(192,217,225), rgb(241,179,73)
local red, wine = rgb(179,43,48), rgb(92,23,42)
local glow = rgb(96,241,245)
local pieces = {}
local function plate(socket,name,size,at,color,roll,pitch)
	table.insert(pieces,{socket=socket,name=name,size=size,color=color,
		offset=CFrame.new(at)*CFrame.Angles(math.rad(pitch or 0),0,math.rad(roll or 0))})
end
local function crest(socket,at,k)
	plate(socket,"Sun",V(.42,.42,.07)*k,at,brass,45)
	plate(socket,"Inset",V(.31,.31,.06)*k,at-V(0,0,.052)*k,ink,45)
	plate(socket,"Heart",V(.18,.18,.05)*k,at-V(0,0,.10)*k,glow,45)
	for s=-1,1,2 do
		plate(socket,"Wing",V(.37,.08,.05)*k,at+V(.34*s,.09,0)*k,brass,s*27)
	end
end

plate("Head","Helm",V(1.33,.4,1.26),V(0,.41,0),steel)
plate("Head","Brow",V(1.38,.085,1.32),V(0,.225,0),brass)
plate("Head","Ridge",V(.16,.47,1.32),V(0,.43,0),edge)
plate("Head","Crest",V(.22,.32,1.03),V(0,.75,.19),red,0,-12)
plate("Head","Plume",V(.20,.29,.69),V(0,.57,.84),wine,0,45)
plate("Head","Faceguard",V(1.16,.41,.19),V(0,-.3,-.56),iron)
plate("Head","Nasal",V(.12,.61,.12),V(0,-.04,-.63),steel)
plate("UpperTorso","Breastplate",V(1.78,1.02,1.01),V(0,-.03,0),iron)
plate("UpperTorso","Mantle",V(1.83,.21,1.14),V(0,.5,0),red)
plate("UpperTorso","Cape",V(1.68,2.67,.1),V(0,-.74,.87),wine,0,-14)
plate("UpperTorso","CapeHem",V(1.7,.1,.12),V(0,-2.01,1.19),brass,0,-14)
crest("UpperTorso",V(0,.06,-.59),1)
plate("LowerTorso","Belt",V(1.79,.27,1.03),V(0,.04,0),wine)
plate("LowerTorso","Clasp",V(.42,.29,.13),V(0,.04,-.52),brass)
for _,side in {"Left","Right"} do
	local s=side=="Left" and -1 or 1
	plate("Head","Eye",V(.32,.08,.04),V(.26*s,.052,-.56),glow,12*s)
	plate("Head","Cheek",V(.18,.74,1.24),V(.58*s,-.15,0),steel)
	for i=1,3 do
		plate("Head","Vent",V(.039,.21,.03),V(s*(.055+i*.11),-.30,-.66),ink,7*s)
	end
	plate("UpperTorso","Collar",V(.79,.25,.12),V(s*.46,.18,-.51),steel,22*s)
	plate("UpperTorso","Rib",V(.74,.08,.08),V(s*.45,-.29,-.51),steel,14*s)
	local arm=side.."UpperArm"
	for i=0,2 do
		local w=.91+i*.08
		local at=V(s*(.096+.045*i),.43-.21*i,0)
		plate(arm,"Pauldron",V(w,.29,1.02),at,i==0 and steel or iron,-s*13)
		plate(arm,"Trim",V(w+.02,.055,1.05),at-V(0,.126,0),i==2 and brass or edge,-s*13)
	end
	plate(side.."LowerArm","Vambrace",V(.72,.58,.77),V(0,0,0),steel)
	plate(side.."LowerArm","Cuff",V(.76,.11,.82),V(0,-.23,0),brass)
	plate(side.."Hand","Glove",V(.63,.31,.64),V(0,.025,0),iron)
	plate(side.."UpperLeg","Tasset",V(.76,.65,.14),V(0,.19,-.45),iron)
	plate(side.."UpperLeg","Border",V(.77,.07,.15),V(0,-.1,-.46),brass)
	plate(side.."LowerLeg","Shin",V(.73,.97,.86),V(0,.01,0),iron)
	plate(side.."LowerLeg","Knee",V(.5,.5,.16),V(0,.36,-.46),steel,45)
	plate(side.."Foot","Sabatons",V(.76,.36,1.08),V(0,.05,0),steel)
end
local arm="LeftLowerArm"
plate(arm,"Guard",V(1.38,1.64,.18),V(-.16,0,-.54),brass)
plate(arm,"Point",V(.97,.97,.17),V(-.16,-.81,-.54),brass,45)
plate(arm,"Field",V(1.21,1.5,.1),V(-.16,0,-.65),wine)
plate(arm,"Tip",V(.855,.855,.1),V(-.16,-.74,-.65),wine,45)
plate(arm,"Spine",V(.083,1.93,.055),V(-.16,-.26,-.73),red)
crest(arm,V(-.16,-.1,-.78),1.08)
return {default=ink,body={LowerTorso=iron},pieces=pieces}
