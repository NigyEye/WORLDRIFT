-- Run in Studio with the actual client module and Shared.Config. No services mocked.
return function(timing, config)
	local function near(a,b) assert(math.abs(a-b)<1e-8, tostring(a).." ~= "..tostring(b)) end
	near(timing.describe({kind="Astral"},config).impact,0)
	near(timing.describe({kind="MarkStrike"},config).impact,.68)
	near(timing.describe({kind="Unknown"},config).impact,config.SkillTiming.DefaultImpact)
	near(timing.describe({kind="DamageAll",sceneTime=3},config).impact,3)
	local hot=timing.describe({kind="HealOverTime",duration=4,tickInterval=1,maxHp=.14},config)
	assert(hot.ticks==4); near(hot.interval,1); near(hot.healPerTick,.035); near(hot.firstHeal,1.45)
	local uneven=timing.describe({kind="HealOverTime",duration=5,tickInterval=2,maxHp=.2},config)
	assert(uneven.ticks==2); near(uneven.interval,2.5); near(uneven.healPerTick,.1)
	return "Ability details timing: 11/11 assertions passed"
end
