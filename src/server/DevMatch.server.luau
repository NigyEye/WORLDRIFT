-- ТЕСТОВЫЙ запуск: каждому вошедшему игроку даётся бой против ботов, после конца запускается снова.
-- Команда берётся из профиля (если пусто, из тестового набора). Награды и дерево резонанса применяются.
-- Заменить матчмейкингом, затем удалить.
local ENABLE_DEV_MATCH = false
if not ENABLE_DEV_MATCH then
	return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Match = require(script.Parent.Match)
local MatchRunner = require(script.Parent.MatchRunner)
local ProfileStore = require(script.Parent.ProfileStore)
local Progression = require(script.Parent.Progression)

ReplicatedStorage:WaitForChild("Remotes")

local DEV_TEAM = { "mahoraga", "iron_warden", "lotus_healer" }

local function waitProfile(player)
	for _ = 1, 100 do
		local p = ProfileStore.Get(player)
		if p then
			return p
		end
		task.wait(0.1)
	end
end

local function startFor(player)
	if not player.Parent or MatchRunner.GetMatch(player) then
		return
	end
	local profile = waitProfile(player)
	if not profile then
		return
	end

	local heroIds = #profile.team > 0 and profile.team or DEV_TEAM
	local mine = {}
	for _, heroId in heroIds do
		table.insert(mine, {
			heroId = heroId,
			owner = player,
			resonance = Progression.BuildNodes(profile, heroId),
		})
	end

	local match = Match.new({
		[1] = mine,
		[2] = {
			{ heroId = "pale_wanderer", isBot = true },
			{ heroId = "storm_duelist", isBot = true },
			{ heroId = "ash_hunter", isBot = true },
		},
	})

	MatchRunner.Start(match, { player }, function(finished)
		local won = finished.winner == 1
		local heroStats = {}
		for _, u in finished.units do
			if u.owner == player then
				heroStats[u.heroId] = u.stats
			end
		end
		local reward = Progression.GrantMatchRewards(profile, won, heroStats, os.time())
		ReplicatedStorage.Remotes.MatchReward:FireClient(player, { reward = reward, won = won, arenaId = finished.arenaId })
		task.delay(8, function()
			startFor(player)
		end)
	end)
end

local function onPlayer(player)
	task.delay(3, function()
		startFor(player)
	end)
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	onPlayer(player)
end
