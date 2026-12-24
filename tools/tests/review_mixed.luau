-- Изолированная локальная сессия Studio, выполнить на сервере после встроенных тестов.
local run=game:GetService("RunService")
assert(run:IsStudio() and run:IsServer() and run:IsRunning() and game.GameId==0)
local scripts=game.ServerScriptService.Combat
local shared=game.ReplicatedStorage.Shared
local Match,Bot=require(scripts.Match),require(scripts.Bot)
local config,heroes,aspects=require(shared.Config),require(shared.HeroData),require(shared.AspectData)
local seeds={12013,40279,71593}
local label="Teamwork"
local skill=config.BotAI.BaseSkill
local step=1/30
local store=game.ServerStorage
assert(not store:FindFirstChild(label))
local out=Instance.new("Folder")
out.Name=label
out.Parent=store
local names,teams,variants={},{},{}
for name,h in heroes do if type(h)=="table" and h.skills then table.insert(names,name) end end
table.sort(names)
assert(#names==9)
for i,id in names do
 variants[i]=aspects.List(id)
 for j=i+1,#names do for k=j+1,#names do table.insert(teams,{i,j,k}) end end
end
local function roster(indices,seed)
 local squad={}
 local rnd=Random.new(seed*1000+tonumber(table.concat(indices)))
 for _,i in indices do
  local variant=variants[i][rnd:NextInteger(1,#variants[i])]
  table.insert(squad,rnd:NextInteger(1,#squad+1),{heroId=names[i],aspect=variant.id,isBot=true,botSkill=skill})
 end
 return squad
end
local count=0
local nextYield=os.clock()
local function batch(base)
 local agg={}
 local function record(k,won,u,duration)
  local v=agg[k]
  if not v then v={games=0,wins=0,time=0,damage=0,ults=0,counters=0} agg[k]=v end
  v.games+=1
  if won then v.wins+=1 end
  v.time+=duration
  if u then
   v.q1=(v.q1 or 0)+(u.stats.q1 or 0)
   v.q2=(v.q2 or 0)+(u.stats.q2 or 0)
   v.damage+=u.stats.damage
   v.ults+=u.stats.ults
   v.counters+=u.stats.counters
  end
 end
 local function fight(a,b,seed,kind)
  local m=Match.new({roster(a,seed),roster(b,seed)})
  m.onEvent=function(e)
   if e.type=="SkillCast" then
    local u=m.byId[e.caster]
    local key="q"..e.index
    u.stats[key]=(u.stats[key] or 0)+1
   end
  end
  local old=config.Rng
  config.Rng=Random.new(seed)
  local ok,msg=pcall(function()
   while not m.ended and m.time<420 do
    Bot.Update(m,m.time)
    m:Tick(step)
   end
  end)
  config.Rng=old
  assert(ok,tostring(msg))
  assert(m.ended,"Матч без результата")
  for _,u in m.units do
   record(kind..u.heroId,m.winner==u.team,u,m.time)
   record(kind..u.heroId.."/"..u.aspectId,m.winner==u.team,u,m.time)
  end
  if kind=="team/" then
   for side,team in {a,b} do
    for i=1,2 do for j=i+1,3 do
     record("pair/"..names[team[i]].."+"..names[team[j]],m.winner==side,nil,m.time)
    end end
   end
  end
  record(kind.."side1",m.winner==1,nil,m.time)
  count+=1
  if os.clock()>nextYield then
   out:SetAttribute("Count",count)
   task.wait()
   assert(out.Parent)
   nextYield=os.clock()+.065
  end
 end
 for i=1,#names do for j=1,#names do if i~=j then
  for rep=1,6 do fight({i},{j},base+rep*100+math.min(i,j)*10+math.max(i,j),"duel/") end
 end end end
 for i,a in teams do for j,b in teams do
  if not (table.find(a,b[1]) or table.find(a,b[2]) or table.find(a,b[3])) then
   fight(a,b,base+math.min(i,j)*100+math.max(i,j),"team/")
  end
 end end
 local result=Instance.new("StringValue")
 result.Name=tostring(base)
 result.Value=game.HttpService:JSONEncode(agg)
 result.Parent=out
end
task.spawn(function()
 local ok,msg=pcall(function()
  for _,seed in seeds do batch(seed) end
 end)
 if not ok then out:SetAttribute("Error",tostring(msg)) return end
 out:SetAttribute("Count",count)
 out:SetAttribute("Done",true)
end)
return out.Name
