-- Только для изолированного Play в Studio. Выполнить на сервере без игроков в матчах.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer() and run:IsRunning())
local server = game.ServerScriptService.Combat
local shared = game.ReplicatedStorage.Shared
local Match, Bot = require(server.Match), require(server.Bot)
local heroData, aspects = require(shared.HeroData), require(shared.AspectData)
local config = require(shared.Config)
local settings = {step = 1/30, seed = 12013, limit = 420, duelRepeats = 6, slice = .065}
local storage = game.ServerStorage
local folder = Instance.new("Folder")
folder.Name = "CombatReview"
assert(not storage:FindFirstChild(folder.Name))
folder.Parent = storage
local ids, teams, stats = {}, {}, {}
for id, def in heroData do if type(def)=="table" and def.skills then table.insert(ids,id) end end
table.sort(ids)
assert(#ids==9)
for i = 1,#ids do
 for j = i+1,#ids do
  for k = j+1,#ids do table.insert(teams,{i,j,k}) end
 end
end
local function roster(indices,aspect,seed)
 local result={}
 for _,index in indices do
  local id=ids[index]
  local variants=aspects.List(id)
  local choice=if aspect==3 then Random.new(seed*100+index):NextInteger(1,#variants) else aspect
  local pick=variants[choice].id
  table.insert(result,{heroId=id, aspect=pick, isBot=true, botSkill=config.BotAI.BaseSkill})
 end
 return result
end
local function save(name,value)
 local entry=Instance.new("StringValue")
 entry.Name=name
 entry.Value=value
 entry.Parent=folder
end
save("Heroes",table.concat(ids,","))
local rows={}
local count=0
local nextYield=os.clock()+settings.slice
local function simulate(a,b,phase,seed)
 local match=Match.new({roster(a,phase,seed),roster(b,phase,seed)})
 local results={}
 for _,unit in match.units do
  local key=unit.heroId.."/"..unit.aspectId.."/"..#a
  if not stats[key] then stats[key]={games=0,wins=0,q1=0,q2=0,ult=0,hits1=0,hits2=0} end
  results[unit.id]=stats[key]
 end
 match.onEvent=function(ev)
  local r=results[ev.caster]
  if not r then return end
  if ev.type=="Cutscene" then r.ult+=1
  elseif ev.type=="SkillCast" then r["q"..ev.index]+=1
  elseif ev.type=="SkillImpact" then r["hits"..ev.index]+=1 end
 end
 local old=config.Rng
 config.Rng=Random.new(settings.seed+seed)
 local success,msg=pcall(function()
  while not match.ended and match.time<settings.limit do
   Bot.Update(match,match.time)
   match:Tick(settings.step)
  end
 end)
 config.Rng=old
 assert(success,tostring(msg))
 assert(match.ended,"Не завершился матч "..count)
 for _,unit in match.units do
  local r=results[unit.id]
  r.games+=1
  if unit.team==match.winner then r.wins+=1 end
 end
 count+=1
 table.insert(rows,string.format("%s,%s,%d,%d,%.2f",table.concat(a),table.concat(b),phase,match.winner or 0,match.time))
 if count%500==0 then save(tostring(count),table.concat(rows,"\n")) table.clear(rows) end
 if os.clock()>nextYield then
  folder:SetAttribute("Count",count)
  task.wait()
  if not folder.Parent then error("Остановлено") end
  nextYield=os.clock()+settings.slice
 end
end
local function main()
 for phase=1,3 do
  for i=1,#ids do for j=1,#ids do if i~=j then
   for rep=1,settings.duelRepeats do simulate({i},{j},phase,rep*100+math.min(i,j)*10+math.max(i,j)) end
  end end end
 end
 for phase=1,3 do
  for i,a in teams do for j,b in teams do
   if phase==3 and (table.find(a,b[1]) or table.find(a,b[2]) or table.find(a,b[3])) then continue end
   simulate(a,b,phase,math.min(i,j)*100+math.max(i,j))
  end end
 end
 if #rows>0 then save(tostring(count),table.concat(rows,"\n")) end
 save("Stats",game.HttpService:JSONEncode(stats))
 folder:SetAttribute("Count",count)
 folder:SetAttribute("Done",true)
end
task.spawn(function()
 local ok,msg=pcall(main)
 if not ok then folder:SetAttribute("Error",tostring(msg)) end
end)
return folder:GetAttributes()
