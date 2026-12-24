local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer() and game.GameId==0)
local scripts=game.ServerScriptService.Combat
local runner=require(scripts.MatchRunner)
local p=game.Players:GetPlayers()[1]
assert(p and not runner.GetMatch(p))
local m=require(scripts.Match).new({
 {{heroId="mahoraga",aspect="magical_wheel",owner=p},{heroId="mahoraga",aspect="physical_wheel",owner=p},{heroId="mahoraga",aspect="spiritual_wheel",owner=p}},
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
 if e.type=="DisarmApplied" or e.type=="Cutscene" or e.type=="Attack" or e.type=="TempestImpact" or e.type=="SkillImpact" or e.type=="SkillCancelled" then
  table.insert(m.log,{e.type,e.caster or e.attacker,e.recipients or e.target,e.kind,e.shieldGain or e.blocked or e.damage})
 end
 send(e)
end
return m.arenaId
