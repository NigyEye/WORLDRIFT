-- Для проверки кнопки в одиночном Play. Временно создать серверный Script в ServerScriptService.
-- После парирования нажать вторую способность первого героя. Атрибут GuardReviewResponse фиксирует результат.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer() and game.GameId==0)
local scripts=game.ServerScriptService.Combat
local runner=require(scripts.MatchRunner)
local p=game.Players:GetPlayers()[1] or game.Players.PlayerAdded:Wait()
game.ReplicatedStorage:WaitForChild("Remotes")
task.wait(7)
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
local service = require(scripts.AttackService)
local u=m.units
local hero,focus,attacker = u[1],u[5],u[6]
local trials = 0
local signal=m.onEvent
m.onEvent=function(e)
	signal(e)
	if e.type=="Attack" and e.blocked then
		p:SetAttribute("GuardReviewBlock",e.attacker)
	elseif e.type=="SkillImpact" and e.kind=="ParryStrike" then
		assert(e.target==attacker.id and hero.target==focus and e.damage>0)
		p:SetAttribute("GuardReviewResponse",game.HttpService:JSONEncode({
			target=e.target,focus=hero.target.id,hero=hero.id,damage=e.damage,age=m.time-m.parryTime,
		}))
	end
end
p:SetAttribute("GuardReviewOwner",hero.id)
repeat task.wait(.1) until m.started
while not m.ended and trials < 22 do
	task.wait(4)
	trials+=1
	if m.ended or p:GetAttribute("GuardReviewResponse") then break end
	if not hero.pendingSkill and hero:CanAct(m.time) then
		attacker.nextAttackAt=0
		attacker.target=hero
		local attack=service.BeginAttack(m,attacker,hero,m.time)
		if attack.ok then
			local time=attacker.pendingAttack.impactAt
			m.parryTime=time
			m:Schedule(time-hero:BlockWindowFor(attacker)*.5,function() m:PressBlock(hero) end)
			m:Schedule(time,function() attacker.nextAttackAt=math.huge end)
		end
	end
end