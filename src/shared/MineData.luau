-- Mine progression is personal. The only shared state is an absolute UTC phase.
-- Fill these IDs with the pass and developer product from this experience.
local D={
	PassId=0,
	ResetProductId=0,
	CycleSeconds=600,
	MaxDepth=12,
	VipOre=1,
	-- Fixed metal and gemstone schedule for paid branches. All players get
	-- exactly the same outcome, independent of server, clock or paid equipment.
	Seams={{1,2,1},{2,1,2},{2,2,3},{2,3,2},{3,2,4},{2,4,3}},
	Grades={1,2,2,2,3,3},
}
function D.validId(id)
	return type(id)=="number" and id>0 and id<2^53 and id%1==0
end
function D.cycle(now)
	return math.floor(now/D.CycleSeconds)
end
function D.endsAt(cycle)
	return (cycle+1)*D.CycleSeconds
end
function D.hits(base,depth,i)
	-- Each floor adds one strike to one of the three seams in turn.
	return base+math.floor((depth-1+3-i)/3)
end
function D.bonus(depth,zone)
	return math.floor((depth-1)/3)+(if zone=="vip" then D.VipOre else 0)
end
function D.fixed(depth,i)
	local band=math.ceil(depth*#D.Seams/D.MaxDepth)
	local id=D.Seams[band][i]
	local grade=if id==4 then D.Grades[band]+1 elseif i==3 then D.Grades[band] else 1
	return id,grade
end
return table.freeze(D)
