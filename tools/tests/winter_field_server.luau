-- Локальная арена без наград. Для проверки включены оба аспекта Короля и отключены автоатаки.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer() and game.GameId==0)
local scripts=game.ServerScriptService.Combat
local runner=require(scripts.MatchRunner)
local p=game.Players:GetPlayers()[1]
assert(p and not runner.GetMatch(p))
local m=require(scripts.Match).new({
 {{heroId="undead_king",aspect="frozen_host",owner=p},{heroId="undead_king",aspect="frost_throne",owner=p},{heroId="void_binder",owner=p}},
 {{heroId="ash_hunter"},{heroId="iron_warden"},{heroId="storm_duelist"}}
})
for _,u in m.units do
 u.nextAttackAt=math.huge
 u.target=m.byTeam[u.team==1 and 2 or 1][2]
end
runner.Start(m,{p})
local send=m.onEvent
m.log={}
m.onEvent=function(e)
 if e.type=="DisarmApplied" or e.type=="Cutscene" or e.type=="WinterWard" or e.type=="WinterShatter" or e.type=="SkillImpact" or e.type=="SkillCancelled" then
  table.insert(m.log,{e.type,e.caster,e.target or e.recipients,e.kind,e.disarmFor})
 end
 send(e)
end
return m.arenaId
