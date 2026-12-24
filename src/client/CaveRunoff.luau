-- Water beads leave one of three real lips. A bead and the corresponding
-- expanding crest use the same local time, including on a delayed frame.
local D=require(script.Parent:WaitForChild("StarChasmData")).Rill
local paths=require(script.Parent:WaitForChild("RillPathsData"))
local cf,rot,v=CFrame.new,CFrame.Angles,Vector3.new
local UP=Vector3.yAxis
local zero=Vector3.zero
local sin,cos,pi=math.sin,math.cos,math.pi
local function moving(chamber,origin)
	local pieces=Instance.new("Folder")
	pieces.Name="WaterMotion"
	pieces.Parent=chamber
	local ring,bead=chamber.Ripple,chamber.Pearl
	local function make(source,name)
		local part=source:Clone()
		part.Name=name
		part.Parent=pieces
		return part
	end
	local groups={}
	local rng=Random.new(D.Seed)
	for index,mouth in paths do
		local speed=mouth.velocity
		local across=speed:Cross(UP).Unit
		local down=UP*mouth.gravity
		local group={foam={},mist={},flow=speed*D.Drift}
		local width=D.Width[index]
		for i=1,D.Crests do
			local ripple=make(ring,"Wake")
			table.insert(group.foam,{p=ripple,angle=i*2.39})
		end
		-- Each strand has a slightly different water velocity but all
		-- finish on the measured Y of the pool.
		for i=1,D.Beads do
			local span=mouth.seconds
			local launch=speed+across*rng:NextNumber(-.3,.3)+v(0,0,rng:NextNumber(.038,.286))
			local start=origin+mouth.lip+across*rng:NextNumber(-width,width)
			local strike=start+launch*span-down*(.5*span*span)
			if i<=D.Crests then
				local wave=group.foam[i]
				wave.at=strike
				wave.offset=(i-1)/D.Crests*D.RingPeriod
			end
			group.mist[i]={p=make(bead,"Fall"),start=start,speed=launch,gravity=down,span=span,
				hit=strike,width=rng:NextNumber(D.Small,D.Large),period=i<=D.Crests and D.RingPeriod or span+rng:NextNumber(.49,1.08),
				bounce=launch*.37+UP*rng:NextNumber(1.69,2.77),offset=i<=D.Crests and span+group.foam[i].offset or rng:NextNumber()}
		end
		groups[index]=group
	end
	local function place(p,at,direction,width,length,fade)
		p.Transparency=fade
		p.CFrame=cf(at)*CFrame.fromMatrix(zero,direction:Cross(Vector3.xAxis).Unit,direction.Unit)
		p.Size=v(width,length,width)
	end
	local last
	return function(time,still)
		local tick=still and 0 or math.floor(time/D.Frame)
		if last==tick then return end
		last=tick
		local t=tick*D.Frame
		for i,group in groups do
			local mouth=paths[i]
			for j,foam in group.foam do
				local wave=((t+foam.offset)/D.RingPeriod)%1
				local crest=foam.p
				local r=D.Width[i]*1.3+D.Radius*(1-(1-wave)^1.55)
				local at=foam.at+v(0,.045+.011*sin(foam.angle),0)+group.flow*wave
				crest.Size=v(r,.022,r*(.83+.19*sin(foam.angle)))
				crest.CFrame=cf(at)*rot(0,foam.angle+wave*.16,0)
				crest.Transparency=1-(1-wave)^1.05*D.Strength
			end
			for j,drop in group.mist do
				local a=(t+drop.offset)%drop.period
				local rise=drop.bounce.Y*2/mouth.gravity
				if a<drop.span then
					local pos=drop.start+drop.speed*a-drop.gravity*(a*a*.5)
					local vel=drop.speed-drop.gravity*a
					place(drop.p,pos,vel,drop.width,drop.width*(1+a*D.Stretch),.39)
				elseif a<drop.span+rise then
					local life=a-drop.span
					local pos=drop.hit+drop.bounce*life-drop.gravity*(life*life*.5)
					local vel=drop.bounce-drop.gravity*life
					place(drop.p,pos,vel,drop.width,drop.width*1.29,.17+.75*(life/rise)^3)
				else
					drop.p.Transparency=1
				end
			end
		end
	end
end

return moving
