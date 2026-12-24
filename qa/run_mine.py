"""Run production mine code with in-memory clock, profile and Marketplace fakes."""
from pathlib import Path
import argparse
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DEFAULT = ROOT.parents[1] / 'CombatCore/qa/runtime/luau-0.750'
parser = argparse.ArgumentParser()
parser.add_argument('--bin', type=Path, default=DEFAULT)
exe = parser.parse_args().bin

# Stub the Roblox module tree, not the mine, armory or receipt algorithms.
preamble = """
local function signal()
    return {Connect=function(self,f) self.cb=f end}
end
local clock=0
local os={clock=function() return clock end}
local Players={PlayerAdded=signal(),PlayerRemoving=signal(),GetPlayers=function() return {} end}
local Market={PromptGamePassPurchaseFinished=signal()}
local Run={studio=false,IsStudio=function(self) return self.studio end}
local Color3={fromRGB=function(...) return {...} end,fromHex=function(value) return value end}
local Shared={Config={},HeroData={},ItemData={},AspectData={GetDefault=function() return "default" end},
    ResonanceData={GetTree=function() return {} end,GetGoals=function() return {} end}}
function Shared:WaitForChild(name) return assert(self[name],name) end
local ReplicatedStorage={Shared=Shared}
local Combat={}
local script={Parent=Combat}
local Enum={ProductPurchaseDecision={NotProcessedYet=false,PurchaseGranted=true}}
local game={GameId=0,Players=Players,MarketplaceService=Market,RunService=Run,ReplicatedStorage=ReplicatedStorage}
function game:GetService(name) return assert(self[name],name) end
local function require(ref) return assert(ref,"missing dependency") end
local waits={}
local task={spawn=function(f,...) f(...) end,
    defer=function(f,...) f(...) end,
    delay=function(dt,f,...) table.insert(waits,{at=clock+dt,fn=f,args=table.pack(...)}) end,
    wait=function(dt) clock+=dt end}
local function advance(dt)
    clock+=dt
    local tasks=waits
    waits={}
    for _,job in tasks do
        if clock>=job.at then job.fn(table.unpack(job.args,1,job.args.n)) else table.insert(waits,job) end
    end
end
local function warn(...) end
"""
def module(group, name):
    source = (ROOT / 'src' / group / (name + '.luau')).read_text(encoding='utf-8-sig')
    folder = 'Shared' if group == 'shared' else 'Combat'
    return ('local function import' + name + '()\nlocal script={Parent=' + folder + '}\n'
        + source + '\nend\n' + folder + '.' + name + '=import' + name + '()\n')

src = [preamble]
for n in ('MineData','MetallurgyData','ArmoryData','ProgressionConfig','ProfilePersistenceConfig'):
    src.append(module('shared', n))
for n in ('ProfileSession','Progression','MineService','MetallurgyService','ArmoryService','ShopData','MineAccess',
          'ReceiptService','ProfileMigration'):
    src.append(module('server', n))
# Exercise the exact server input adapters through their handlers. Stop before
# the first unrelated endpoint. Mock the engine, profile store and unrelated gameplay modules.
net=(ROOT/'src/server/ProgressionNet.server.luau').read_text(encoding='utf-8-sig')
prefix=net.split('newRemote("RemoteFunction", "RedeemPromo")')[0]
assert 'Armory.Change(' in prefix and 'GetProfile.OnServerInvoke' in prefix
src.append("""
local remotes={}
local Instance={new=function(kind)
    assert(kind=="RemoteFunction")
    return setmetatable({},{__newindex=function(t,k,v)
        rawset(t,k,v)
        if k=="Name" then remotes[v]=t end
    end})
end}
function ReplicatedStorage:WaitForChild(name) assert(name=="Remotes") return remotes end
local workspace={GetServerTimeNow=function() return clock end}
local Random={new=function() return {NextInteger=function(_,lo) return lo end} end}
Combat.FounderPass={live={}}
Combat.TeamPresets={}
Combat.QuestService={}
Combat.PromoService={}
Combat.ProfileStore={Get=function(player) return player.profile end,
    SaveSoon=function(player) player.saveCount+=1 end}
do
""" + prefix + "\nend\n")
# Reuse the metallurgy tests that ship with this copy. No Studio or live economy.
existing = (ROOT/'src/server/Tests2.server.luau').read_text(encoding='utf-8-sig')
old = existing.split('-- Ore probabilities, damaged picks and alloy conservation across all recipes.')[1]
old = old.split('print(("[CombatCore] progression tests:')[0]
src.extend([(ROOT/'qa/mine.spec.luau').read_text(encoding='utf-8-sig'), old,
            '\nprint("PASS", tests, "checks including original alloy tests")\n'])
(ROOT/'qa/runtime').mkdir(parents=True,exist_ok=True)
with tempfile.TemporaryDirectory(dir=ROOT/'qa/runtime') as temp:
    spec = Path(temp)/'mine_test.luau'
    spec.write_text('\n'.join(src), encoding='utf-8')
    for args in ([], ['--codegen']):
        print('Luau', args or 'VM', flush=True)
        subprocess.run([exe/'luau.exe', *args, spec], check=True)
    for name in ('ProgressionNet.server','Tests2.server'):
        subprocess.run([exe/'luau-compile.exe','--null',ROOT/'src/server'/(name+'.luau')], check=True)
