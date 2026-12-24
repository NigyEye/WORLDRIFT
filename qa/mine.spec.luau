-- Executed by qa/run_mine.py using the production modules.
local Progression=Combat.Progression
local Armory=Combat.ArmoryService
local Mine=Combat.MineService
local Receipt=Combat.ReceiptService
local Migration=Combat.ProfileMigration
local clone=Combat.ProfileSession.Clone
local M,A,D=Shared.MetallurgyData,Shared.ArmoryData,Shared.MineData
for id in A.Kits do Shared.HeroData[id]={} end
local tests=0
local function check(msg,result)
    assert(result,msg)
    tests+=1
end
local function equal(a,b)
    if a==b then return true end
    if type(a)~="table" or type(b)~="table" then return false end
    for k,item in a do if not equal(item,b[k]) then return false end end
    for k in b do if a[k]==nil then return false end end
    return true
end
local function fixture()
    local p=Progression.NewProfile({"ash_hunter"})
    return p,p.armory
end
local function rng(roll)
    return {calls=0,NextInteger=function(self,lo,hi)
        assert(lo==1 and hi==100000 and roll,"unexpected random draw")
        self.calls+=1
        return roll
    end}
end
local function change(p,t,r,action,kind,choice,vip,revision)
    return Armory.Change(p,t,r,action,revision or p.armory.revision,"ash_hunter","weapon",kind,choice,vip)
end
local function reject(p,t,r,msg,action,kind,choice,vip,revision)
    local saved=clone(p)
    local ok,why=change(p,t,r,action,kind,choice,vip,revision)
    check(action.." expected "..msg.." got "..tostring(why),not ok and why==msg and equal(p,saved))
end

-- Enumerate every spawn and grade roll, not just the two extrema.
do
    local count={}
    local grades={}
    for i=1,4 do grades[i]={} end
    for k=1,100000 do
        local id=Armory.vein(k)
        count[id]=(count[id] or 0)+1
        for i=1,4 do
            local grade=Armory.roll(k,i)
            grades[i][grade]=(grades[i][grade] or 0)+1
        end
    end
    check("spawn weights",equal(count,{80000,16000,3600,400}))
    for i=1,4 do
        for g=1,#A.Grades do check("weight", (grades[i][g] or 0)==A.Odds[i][g]) end
    end
    check("mithril floor and mythic boost",not grades[4][1] and grades[4][5]==10*grades[1][5])
end

-- Three paths. A break must not pay twice, must preserve loot across
-- migration, and must not unlock an incomplete floor.
local function journey(mode)
    local p,a=fixture()
    local t=600
    local vip=mode=="vip"
    local fixed=mode~="normal"
    local r=rng(if fixed then nil else 100000)
    Armory.Snapshot(p,t,r,{vip=vip})
    reject(p,t,r,"tokens","resetMine")
    if mode=="reset" then
        Mine.grantToken(a)
        reject(p,t,r,"fresh","resetMine")
        assert(change(p,t,r,"mine",1))
        t=a.nextMine
        assert(change(p,t,r,"resetMine"))
        check("one token",a.mine.tokens==0)
    elseif vip then
        assert(change(p,t,r,"zone","vip",nil,true))
    else
        reject(p,t,r,"vip","zone","vip")
        reject(p,t,r,"zone","zone","secret")
        reject(p,t,r,"same","zone","normal")
    end
    local swings,repairs=0,0
    for depth=1,12 do
        check("depth",a.mine.depth==depth and a.mine.deterministic==fixed and a.mine.endsAt==1200)
        check("bonus",a.mine.bonus==math.floor((depth-1)/3)+(vip and 1 or 0))
        for i=1,3 do
            local v,cuts,id,spent=M.rock(a,i)
            check("new seam",v.hits==M.Veins[id].hits+math.floor((depth+2-i)/3) and cuts==0 and not spent)
            if fixed then
                local wanted,grade=D.fixed(depth,i)
                check("fixed schedule",id==wanted and v.fixedGrade==grade)
            else
                check("normal seam identity",id==(depth==1 and 1 or 4) and not v.fixedGrade)
            end
            reject(p,t,r,"incomplete","descend",nil,nil,vip)
            for k=1,v.hits do
                if M.remaining(a)==0 then
                    reject(p,t,r,"broken","mine",i,nil,vip)
                    assert(change(p,t,r,"repair",nil,nil,vip))
                    check("repair delay",math.abs(a.nextMine-t-2.2)<.00001)
                    t=a.nextMine
                    repairs+=1
                end
                local rev,bank,wear,rate=a.revision,clone(a.bank),a.wear,A.rate(a)
                local ok,out=change(p,t,r,"mine",i,nil,vip)
                local last=k==v.hits
                check("hit",ok and out.ore==rate and out.index==i and out.vein==id and out.broke==last)
                check("durability",a.wear==wear+1 and out.broken==(M.remaining(a)==0))
                check("revision",a.revision==rev+1 and math.abs(a.nextMine-t-.78)<.00001)
                if last then
                    check("break reward",out.grade==(fixed and v.fixedGrade or #A.Grades) and out.metal==v.metal)
                    local g=A.Grades[out.grade].id
                    bank[g]=(bank[g] or 0)+1
                    if v.metal then
                        local m=M.Ingredients[v.metal].id
                        bank[m]=(bank[m] or 0)+1
                    end
                else check("no early reward",not out.grade and not out.metal) end
                bank.ore+=rate
                check("conservation",equal(a.bank,bank))
                reject(p,t,r,"stale","mine",i,nil,vip,rev)
                if not last and M.remaining(a)>0 then reject(p,a.nextMine-.001,r,"cooldown","mine",i,nil,vip) end
                t=a.nextMine
                swings+=1
            end
            check("spent",a.mine.cleared==i and a.veins[i].spent)
            reject(p,t,r,"spent","mine",i,nil,vip)
            local copy=clone(p)
            Migration.reconcile(copy,Progression.NewProfile())
            check("rejoin preserves mine",equal(copy.armory,p.armory))
        end
        if depth<12 then assert(change(p,t,r,"descend",nil,nil,vip))
        else reject(p,t,r,"bottom","descend",nil,nil,vip) end
    end
    check("random budget",r.calls==(fixed and 0 or 69))
    local rev,balance,wear,hits=a.revision,clone(a.bank),a.wear,a.hits
    local nextR=rng(1)
    local ok,why=change(p,1200,nextR,"mine",1,nil,vip)
    check("server reset first",not ok and why=="stale" and a.revision==rev+1 and a.mine.depth==1 and a.mine.cleared==0)
    check("timer assets",a.mine.endsAt==1800 and not a.mine.reset and equal(a.bank,balance) and a.wear==wear and a.hits==hits)
    local _,changed=Armory.Snapshot(p,1199.9,nextR,{vip=vip})
    check("wall clock rollback",not changed and a.mine.endsAt==1800 and a.revision==rev+1)
    check("excess RNG",nextR.calls==(vip and 0 or 3))
    print(mode,swings,"hits",repairs,"repairs",math.round((t-600)*100)/100,"seconds",a.bank.ore,"ore")
end
journey("normal")
journey("vip")
journey("reset")
local function user()
    return {Parent=Players,UserId=76,profile=fixture(),saveCount=0,
        attrs={},GetAttribute=function(self,k) return self.attrs[k] end,
        SetAttribute=function(self,k,v) self.attrs[k]=v end}
end
do
    clock=620
    local actor=user()
    local snapshot=remotes.GetProfile.OnServerInvoke
    local request=remotes.Armory.OnServerInvoke
    local p=snapshot(actor)
    check("snapshot",p.armory.mine.endsAt==1200 and p.armory.mine.passId==0 and p.armory.mine.productId==0)
    local ok,reason,fresh=request(actor,"mine",0,nil,nil,2)
    check("committed hit",ok and reason.index==2 and fresh.armory.revision==1 and actor.saveCount==1)
    local _,reject=request(actor,"mine",1,nil,nil,2)
    check("network throttle",reject=="busy" and actor.saveCount==1)
    advance(.26)
    local _,sleep,update=request(actor,"mine",1,nil,nil,2)
    check("cooldown snapshot",sleep=="cooldown" and update.armory.revision==1 and actor.saveCount==1)
    advance(.6)
    actor.attrs.InMatch=true
    local _,ingame=request(actor,"mine",1,nil,nil,2)
    check("no workbench in combat",ingame=="busy" and actor.saveCount==1)
    actor.attrs.InMatch=false
    actor.attrs.MinePassOwned=true
    local _,denied=request(actor,"zone",1,nil,nil,"vip")
    check("no attribute eligibility",denied=="vip" and actor.saveCount==1)
    clock=1200
    local _,expired,reloaded=request(actor,"mine",1,nil,nil,2)
    check("stale rollover persists",expired=="stale" and reloaded.armory.revision==2 and actor.saveCount==2)
    check("no extra wear",reloaded.armory.wear==1 and reloaded.armory.veins[2].cuts==0)
    clock=1800
    check("snapshot persists reset",snapshot(actor).armory.revision==3 and actor.saveCount==3)
    check("idempotent refresh",snapshot(actor).armory.revision==3 and actor.saveCount==3)
    Players.PlayerRemoving.cb(actor)
end
do
    local p,a=fixture()
    local r=rng(60000)
    Armory.Snapshot(p,100,r,{vip=true})
    assert(change(p,100,r,"mine",3,nil,true))
    local first=clone(a.veins)
    assert(change(p,100,r,"zone","vip",nil,true))
    reject(p,100,r,"cooldown","mine",1,nil,true)
    assert(change(p,101,r,"mine",1,nil,true))
    local vip=clone(a.veins)
    local copied=clone(p)
    Migration.reconcile(copied,Progression.NewProfile())
    check("two independent checkpoints",equal(copied.armory,a))
    local exposed=Armory.Snapshot(copied,101,r,{vip=true,passId=25,productId=26})
    check("private reserve",not exposed.mine.reserve and exposed.mine.vip and exposed.mine.passId==25 and exposed.mine.productId==26)
    assert(change(copied,102,r,"zone","normal",nil,true))
    check("free checkpoint",equal(copied.armory.veins,first))
    assert(change(copied,102,r,"zone","vip",nil,true))
    check("paid checkpoint",equal(copied.armory.veins,vip))
    local ok,why=change(copied,103,r,"mine",2,nil,false)
    check("pass loss",not ok and why=="stale" and copied.armory.mine.zone=="normal" and equal(copied.armory.veins,first))
    Armory.Snapshot(copied,610,r,{vip=false})
    check("cycle clears both",not copied.armory.mine.reserve and copied.armory.mine.depth==1)
end
do
    local p,a=fixture()
    local session={Data=p,LastSavedData={},active=true,IsActive=function(self) return self.active end,
        Save=function(self) self.LastSavedData=clone(self.Data) end}
    local products={[22]={mineReset=true},[23]={crystals=150},[24]={essence=5}}
    local function pay(id,purchase)
        return Receipt.Process(session,{ProductId=id,PurchaseId=purchase},products)
    end
    check("unknown product",not pay(25,"test") and not a.mine)
    check("malformed receipt",not pay(22,"") and not a.mine)
    check("grant",pay(22,"A") and a.mine.tokens==1 and a.revision==1)
    check("idempotent",pay(22,"A") and a.mine.tokens==1 and a.revision==1)
    check("conflicting receipt",not pay(23,"A") and p.crystals==0)
    check("other payouts",pay(23,"C") and pay(24,"D") and p.crystals==150 and p.essence==5 and a.mine.tokens==1)
    session.active=false
    check("inactive",not pay(22,"E") and a.mine.tokens==1)
    session.active=true
    local commit=session.Save
    session.Save=function() error("offline session fixture") end
    check("unsaved stays pending",not pay(22,"E") and a.mine.tokens==2)
    session.Save=function() end
    check("timeout stays pending",not pay(22,"E") and a.mine.tokens==2)
    session.Save=function(self)
        check("no recursive save",not pay(22,"E"))
        commit(self)
    end
    check("retry commits once",pay(22,"E") and a.mine.tokens==2 and session.LastSavedData.armory.mine.tokens==2)
    local r=rng(1)
    assert(change(p,100,r,"mine",1))
    local retained=a.bank.ore
    assert(change(p,101,r,"resetMine"))
    reject(p,101,r,"fresh","resetMine")
    check("only active path resets",a.mine.tokens==1 and a.wear==1 and a.bank.ore==retained)
    Armory.Snapshot(p,670,r,{vip=false})
    check("tokens survive reset",a.mine.tokens==1 and not a.mine.reset)
end
do
    local p,a=fixture()
    local random=rng(1)
    Armory.Snapshot(p,100,random,{vip=false})
    for i=2,#A.Picks do
        reject(p,100,random,"coins","pick",i,"coins")
        reject(p,100,random,"crystals","pick",i,"crystals")
        reject(p,100,random,"currency","pick",i,"gold")
        local currency=if i==3 then "crystals" else "coins"
        p[currency]=A.Picks[i][currency]
        assert(change(p,100,random,"pick",i,currency))
        check("pick price",p[currency]==0 and a.pick==i and M.remaining(a)==M.Durability[i])
        reject(p,100,random,"pick","pick",i,currency)
    end
    for i=1,#A.Grades-1 do
        local low,high=A.Grades[i].id,A.Grades[i+1].id
        local cost=A.Grades[i+1].fuse
        a.bank[low]=cost-1
        reject(p,100,random,"materials","fuse",nil,i)
        a.bank[low]+=1
        assert(change(p,100,random,"fuse",nil,i))
        check("fusion",a.bank[low]==0 and a.bank[high]==1)
    end
    for i,b in ipairs(A.Offers) do
        p.crystals=b.cost
        local seals,stones=a.seals,a.bank[A.Grades[b.grade].id] or 0
        assert(change(p,100,random,"bundle",nil,i))
        check("bundle",a.offers[b.skin] and a.seals==seals+b.seals and a.bank[A.Grades[b.grade].id]==stones+b.stones and p.crystals==0)
        reject(p,100,random,"owned","bundle",nil,i)
        assert(change(p,100,random,"outfit",nil,i))
    end
    for _,g in A.Grades do a.bank[g.id]=500 end
    for hero,kinds in A.Kits do
        p.roster={hero}
        p.heroes[hero]={starCount=0}
        for _,kind in {kinds[1],kinds[2],"armor"} do
            local slot=kind=="armor" and "armor" or "weapon"
            local function upgrade(tag,choice)
                return Armory.Change(p,100,random,tag,a.revision,hero,slot,kind,choice)
            end
            for stars=0,3 do
                p.heroes[hero].starCount=stars
                for rank=(A.LevelCap[stars] or 0)+1,A.LevelCap[stars+1] do
                    local g=A.Grades[rank]
                    local before=a.bank[g.id]
                    assert(upgrade("forge"))
                    check("forge price",a.equipment[hero].items[kind].grade==rank and a.bank[g.id]==before-g.price)
                end
                local ok,msg=upgrade("forge")
                check("star limit",not ok and msg=="stars")
            end
            assert(upgrade("prefix",1))
            assert(upgrade("suffix",2))
            local item=a.equipment[hero].items[kind]
            local present=false
            for _,node in Progression.BuildNodes(p,hero) do
                if node.gear==slot then present=equal(node.stats,A.stats(slot,item,3)) end
            end
            check("battle nodes",present)
        end
    end
end
-- Market fakes are intentionally restricted to this process.
do
    local actor=user()
    check("local sale disabled",not Combat.ShopData.MinePassId and not Combat.ShopData.MineResetId)
    local config=table.clone(D)
    Shared.MineData=config
    config.PassId=24
    config.ResetProductId=25
    game.GameId=1000
    Run.studio=true
    local studio=importShopData()
    check("Studio sale disabled",not studio.MinePassId and not studio.MineResetId)
    Run.studio=false
    config.ResetProductId=config.PassId
    check("collision",not importShopData().MineResetId)
    config.ResetProductId=25
    local original=Combat.ShopData
    Combat.ShopData=importShopData()
    check("synthetic product",Combat.ShopData.Products[25].mineReset)
    local access=importMineAccess()
    local calls=0
    local owns=nil
    function Market:UserOwnsGamePassAsync(playerId,id)
        assert(playerId==76 and id==24)
        calls+=1
        if owns==nil then error("offline") end
        return owns
    end
    Players.PlayerAdded.cb(actor)
    local pending=access.forPlayer(actor)
    check("fail closed",not pending.vip and not pending.passId)
    owns=false
    for _=1,20 do access.forPlayer(actor) end
    check("no retry storm",calls==1)
    advance(5)
    local fresh=access.forPlayer(actor)
    check("failed ownership check retried",calls>1 and not fresh.vip and fresh.passId==24)
    actor.attrs.MinePassOwned=true
    check("forged attribute ignored",not access.forPlayer(actor).vip)
    owns=true
    Market.PromptGamePassPurchaseFinished.cb(actor,96,true)
    check("wrong entitlement",not access.forPlayer(actor).vip)
    owns=nil
    Market.PromptGamePassPurchaseFinished.cb(actor,24,true)
    check("no stale purchase prompt",not access.forPlayer(actor).passId and not access.forPlayer(actor).vip)
    owns=true
    advance(5)
    check("verified",access.forPlayer(actor).vip)
    local backup=user()
    owns=nil
    local prev=calls
    Players.PlayerAdded.cb(backup)
    advance(5)
    advance(20)
    advance(59)
    for _=1,18 do access.forPlayer(backup) end
    check("outage rate limit",calls==prev+3)
    advance(1)
    for _=1,18 do access.forPlayer(backup) end
    check("coalesced lookup",calls==prev+4)
    advance(60)
    owns=true
    access.forPlayer(backup)
    check("refresh recovery",calls==prev+5 and access.forPlayer(backup).vip)
    local lost=user()
    owns=nil
    Players.PlayerAdded.cb(lost)
    lost.Parent=nil
    prev=calls
    advance(5)
    check("cancel on disconnect",prev==calls and not access.forPlayer(lost).vip)
    actor.attrs.TemporaryStudioProfile=true
    local temp=access.forPlayer(actor)
    check("sandbox",not temp.vip and not temp.passId and not temp.productId)
    actor.attrs.TemporaryStudioProfile=false
    owns=nil
    access.check(actor)
    check("preserve positive on outage",access.forPlayer(actor).vip)
    Shared.MineData=D
    Combat.ShopData=original
    game.GameId=0
end

-- Exhaust all ordered recipes. Confirm exchange and stat contributions on both slots.
do
    local p,a=fixture()
    local r=rng(nil)
    local count,seen=0,{}
    for _,metal in M.Ingredients do a.bank[metal.id]=10000 end
    for i=1,12 do
        for j=1,12 do
            for k=1,12 do
                local key=M.key({i,j,k})
                local bank=clone(a.bank)
                local total=(a.alloys[key] or 0)
                for _,metal in {i,j,k} do bank[M.Ingredients[metal].id]-=1 end
                check("alloy transaction",change(p,220,r,"smelt",nil,key) and equal(a.bank,bank) and a.alloys[key]==total+1)
                if not seen[key] then
                    seen[key]=true
                    count+=1
                end
                for _,name in {"armor","weapon"} do
                    local actual=M.apply({},key,name)
                    local expected={}
                    for _,metal in {i,j,k} do
                        for stat,v in M.Ingredients[metal][name] do
                            expected[stat]=(expected[stat] or 0)+v/3
                        end
                    end
                    local match=true
                    for stat,v in expected do if not actual[stat] or math.abs(actual[stat]-v)>1e-8 then match=false end end
                    for stat in actual do if not expected[stat] then match=false end end
                    check("alloy shares",match)
                end
            end
        end
    end
    check("all recipes",count==364 and a.revision==1728 and r.calls==0)
end
