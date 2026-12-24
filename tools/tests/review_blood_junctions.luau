-- Выполнить в клиенте Studio после полного роста при CombatCoreEnvironmentPreviewSeconds=80.
-- Обход EditableMesh, без доступа к состоянию процедурного генератора.
assert(game:GetService("RunService"):IsStudio())
local me = game.Players.LocalPlayer
local c = require(me.PlayerScripts.LobbyWeatherData).Orb
local lunar = require(me.PlayerScripts.LunarData)
local b = lunar.Blood
local effect = workspace.LobbyScene.BloodConvergence
local orb = effect.BloodOrb
local mesh = assert(orb.MeshContent.Object)
local verts,tri = mesh:GetVertices(),mesh:GetFaces()
table.sort(verts)
local count = #verts
local keys,groups,ports,branches = {},{},{},{}
for i,id in verts do keys[id]=i end
local shell = count
for i in b.Inlets do
	local main = i<=c.MainStreams
	local p = {sides=main and c.MainSides or c.FineSides,length=main and c.Segments or c.FineSegments}
	ports[i]=p
	shell -= p.sides*p.length+1
	if c.Forks[i] then
		for _,sector in c.Forks[i][4] do
			table.insert(branches,{parent=i,sector=sector,sides=#c.ForkColors,length=c.ForkSegments})
			shell -= #c.ForkColors*c.ForkSegments+1
		end
	end
end
local index=shell
local function register(port,i)
	port.first=index+1
	index+=port.sides*port.length+1
	port.tip=index
	for v=port.first,index do groups[v]=i end
	port.shared=0
end
for i,p in ports do register(p,i) end
for i,p in branches do register(p,#ports+i) end
local pos = mesh:BatchGetValues(verts)
local seen,edges,crossing,disconnected = {},0,0,0
local volume,degenerate = 0,0
for _,face in tri do
	local ids = mesh:GetFaceVertices(face)
	local i,j,k = keys[ids[1]],keys[ids[2]],keys[ids[3]]
	local a,l,r=pos[i],pos[j],pos[k]
	local normal = (l-a):Cross(r-a)
	if normal.Magnitude==0 then degenerate+=1 end
	volume+=normal:Dot(a)/6
	for _=1,3 do
		local key = math.min(i,j)*(count+1)+math.max(i,j)
		if seen[key] then
			if seen[key]~=i then crossing+=1 end
			seen[key]=0
		else
			edges+=1
			seen[key]=j
			local p,q = groups[i] or 0,groups[j] or 0
			if p~=q then
				local id=math.max(p,q)
				local port = id>#ports and branches[id-#ports] or ports[id]
				assert(math.min(p,q)==(port.parent or 0),"Чужая развилка")
				port.shared+=1
			end
		end
		i,j,k=j,k,i
	end
end
for _,v in seen do if v~=0 then disconnected+=1 end end
local report={vertices=count,faces=#tri,edges=edges,euler=count-edges+#tri,ports=#ports,
	openEdges=disconnected,reversed=crossing,degenerate=degenerate,volume=volume,
	shared={},forks=#branches,forkBridges={},viewport=tostring(workspace.CurrentCamera.ViewportSize)}
for i,p in ports do report.shared[i]=p.shared end
for i,p in branches do report.forkBridges[i]=p.shared end
local maxSkin,minStem,minBranch,minFront=0,100,100,100
local eye = workspace.LobbyScene.EclipseKeep.Position-require(me.PlayerScripts.LobbyWeatherData).Keep.Position+lunar.CameraOffset
local direction=(eye-orb.Position).Unit
local first=branches[1].first
local previous=workspace:GetAttribute("CombatCoreOrbPreviewSeconds")
local function sample(pass)
	local positions = mesh:BatchGetValues(verts)
	local tips=0
	local broad=0
	local rad=orb.Size.X/orb.MeshSize.X
	for i=1,shell do maxSkin=math.max(maxSkin,positions[i].Magnitude) end
	for j,p in ports do
		local start=p.first+#b.Neck*p.sides
		for i=start,p.tip do
			local v=positions[i]
			assert(v.Magnitude<100)
			minStem=math.min(minStem,v.Magnitude)
			if i>start+5*p.sides then
				local f=orb.CFrame:VectorToWorldSpace(v)
				if f:Dot(direction)>0 then minFront=math.min(minFront,f:Cross(direction).Magnitude) end
			end
		end
		if j==1 then broad=(positions[start]-positions[start+p.sides/2]).Magnitude*rad end
	end
	for _,p in branches do
		if (positions[p.first]-positions[p.tip]).Magnitude>.25 then tips+=1 end
		for k=p.first,p.tip do
			local v=positions[k]
			assert(v.Magnitude<100)
			minBranch=math.min(minBranch,v.Magnitude)
			local f=orb.CFrame:VectorToWorldSpace(v)
			if f:Dot(direction)>0 then minFront=math.min(minFront,f:Cross(direction).Magnitude) end
		end
	end
	local function mid(p,n)
		local ix=p.first+(n-1)*p.sides
		local ctr=Vector3.zero
		for k=ix,ix+p.sides-1 do ctr+=positions[k] end
		ctr/=p.sides
		local w=0
		for k=ix,ix+p.sides-1 do w+= (positions[k]-ctr).Magnitude end
		return ctr,w/p.sides
	end
	local checks,overlaps,closest,worst=0,0,10,0
	local segments={}
	for j,p in ports do
		local list={}
		local prev,r=mid(p,#b.Neck)
		for n=#b.Neck+1,p.length do
			local center,radius=mid(p,n)
			local d=center-prev
			table.insert(list,{prev,d/math.max(1e-12,d:Dot(d)),d,r,radius-r})
			prev,r=center,radius
		end
		segments[j]=list
	end
	for k,p in branches do
		if (positions[p.first]-positions[p.tip]).Magnitude<.25 then continue end
		for n=4,p.length,2 do
			local ctr,w=mid(p,n)
			local gap=100
			for _,entry in segments[p.parent] do
				local rel=ctr-entry[1]
				local u=math.clamp(rel:Dot(entry[2]),0,1)
				local delta=rel-entry[3]*u
				local test=delta.Magnitude-w-(entry[4]+u*entry[5])
				gap=math.min(gap,test)
			end
			checks+=1
			if gap<0 then overlaps+=1 end
			if gap<closest then closest,worst=gap,k end
		end
	end
	local joint=mid(ports[1],math.floor((ports[1].length+1-#b.Neck)*c.ForkRatio)+#b.Neck)
	return {phase=pass,checked=checks,overlap=overlaps,minGap=closest,worst=worst,joint=joint.Magnitude,tips=tips+#ports,firstWidth=broad,extension=(positions[first]-positions[branches[1].tip]).Magnitude*rad}
end
local seq={}
for _,t in {7.4,8.35,8.95,9.3,9.69,10.1,10.35,10.49,10.74,10.85,11.31,11.94,12.5,13.1,13.35,13.55,13.95,15,16,19,21,24,28,33,38,43,48,53,60,67,71,79} do
	workspace:SetAttribute("CombatCoreOrbPreviewSeconds",t)
	task.wait(.10)
	local result=sample(t)
	table.insert(seq,result)
end
workspace:SetAttribute("CombatCoreOrbPreviewSeconds",nil)
local times,last={},nil
local start=os.clock()
while #times<50 and os.clock()-start<12 do
	local v=effect:GetAttribute("UpdateMs")
	if v~=last then times[#times+1]=v last=v end
	game:GetService("RunService").Heartbeat:Wait()
end
workspace:SetAttribute("CombatCoreOrbPreviewSeconds",previous)
table.sort(times)
report.samples=#times
report.medianMs=times[math.ceil(#times*.5)]
report.p95Ms=times[math.ceil(#times*.95)]
report.smallestStemRadius=minStem
report.minBranchRadius=minBranch
report.maxSkinRadius=maxSkin
report.minProjectedFront=minFront
report.sequence=seq
return game:GetService("HttpService"):JSONEncode(report)
