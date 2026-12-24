-- На клиенте локального Play с тестовым профилем. Требуется готовая команда.
assert(game:GetService("RunService"):IsStudio() and game.GameId==0)
local r=game.ReplicatedStorage.Remotes
local p=game.Players.LocalPlayer
local before=r.GetProfile:InvokeServer()
assert(#before.team>0 and #before.roster>1)
local id=before.roster[1]==before.team[1] and before.roster[2] or before.roster[1]
assert(r.StartPractice:InvokeServer())
task.wait(.75)
assert(p:GetAttribute("InMatch"))
local checked={}
for name,args in {SetItemBuild={id,{"Splitter"}},TeamPreset={"save",1},SetTeam={{id}},ChooseStarters={before.roster},SetHeroAspect={id,"default"},AscendHero={id,1},SwapHero={id,"iron_warden"},ChooseNode={id,1,1},ResetTree={id},SetHeroType={id,"Physical"}} do
 local ok,reason=r[name]:InvokeServer(table.unpack(args))
 assert(not ok and reason=="busy",name..": "..tostring(reason))
 table.insert(checked,name)
end
local after=r.GetProfile:InvokeServer()
assert(table.concat(before.team,",")==table.concat(after.team,","))
return checked
