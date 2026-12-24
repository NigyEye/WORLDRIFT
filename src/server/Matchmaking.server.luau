-- Локальная очередь и межсерверный подбор по скрытому MMR.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local HeroData = require(ReplicatedStorage.Shared.HeroData)
local Config = require(ReplicatedStorage.Shared.Config)
local QueueConfig = require(ReplicatedStorage.Shared.MatchQueueConfig)
local QueueRules = require(script.Parent.MatchQueueRules)
local Match = require(script.Parent.Match)
local MatchRunner = require(script.Parent.MatchRunner)
local ProfileStore = require(script.Parent.ProfileStore)
local Progression = require(script.Parent.Progression)
local QuestService = require(script.Parent.QuestService)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local function newRemote(class, name)
	local r = Instance.new(class)
	r.Name = name
	r.Parent = Remotes
	return r
end

local JoinQueue = newRemote("RemoteFunction", "JoinQueue")
local LeaveQueue = newRemote("RemoteFunction", "LeaveQueue")
local StartPractice = newRemote("RemoteFunction", "StartPractice")
local ReturnFromResults = newRemote("RemoteFunction", "ReturnFromResults")
local QueueStatus = newRemote("RemoteEvent", "QueueStatus")

ReturnFromResults.OnServerInvoke = MatchRunner.ReturnFromResults
ProfileStore.SetBeforeRelease(MatchRunner.ForfeitPlayer)

local queue = {} -- player -> { player, joinedAt, mmr, size }
local dispatch
local cloudEnabled = not RunService:IsStudio() and game.PlaceId > 0 and script:GetAttribute("EnableCrossServer") == true
local reserved = cloudEnabled and game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0

local heroIds = {}
for id in HeroData do
	table.insert(heroIds, id)
end
table.sort(heroIds)

-- Команда игрока: выбранные герои в пределах слотов, иначе первые из ростера.
local function selectedHeroIds(profile)
	local slots = math.min(Config.TeamSize, Progression.SlotCount(profile.level))
	local ids = {}
	for _, id in profile.team do
		if table.find(profile.roster, id) and #ids < slots and not table.find(ids, id) then
			table.insert(ids, id)
		end
	end
	if #ids == 0 then
		for _, id in profile.roster do
			if #ids < slots then
				table.insert(ids, id)
			end
		end
	end
	return ids
end

local function teamEntries(player, profile, ids)
	local entries = {}
	for _, id in ids or selectedHeroIds(profile) do
		table.insert(entries, {
			heroId = id,
			attackType = profile.heroTypes and profile.heroTypes[id],
			aspect = Progression.GetHeroAspect(profile, id),
			owner = player,
			resonance = Progression.BuildNodes(profile, id),
		})
	end
	return entries
end

local function fillWithBots(entries, taken, mmr)
	local pool = {}
	for _, heroId in heroIds do
		if not taken[heroId] then table.insert(pool, heroId) end
	end
	local skill = math.clamp(
		Config.BotAI.BaseSkill + ((mmr or 1000) - 1000) * Config.BotAI.SkillPerMmr,
		Config.BotAI.MinSkill,
		Config.BotAI.MaxSkill
	)
	while #entries < Config.TeamSize and #pool > 0 do
		local i = math.random(1, #pool)
		local id = table.remove(pool, i)
		taken[id] = true
		table.insert(entries, { heroId = id, isBot = true, botSkill = skill })
	end
end

-- Награды, квесты и (в PvP) скрытый рейтинг после матча.
local function finish(match, humans)
	local now = os.time()
	local rated, notices = {}, {}
	for player, teamId in humans do
		local profile = ProfileStore.Get(player)
		if profile then
			local won = match.winner == teamId
			local heroStats = {}
			for _, u in match.units do
				if u.owner == player then
					heroStats[u.heroId] = u.stats
				end
			end
			table.insert(rated, { profile = profile, teamId = teamId })
			if not match.finishReason then
				local reward = Progression.GrantMatchRewards(profile, won, heroStats, now)
				QuestService.RecordMatch(profile, won, heroStats, now)
				notices[player] = { reward = reward, won = won, arenaId = match.arenaId }
			end
		end
	end
	if #rated == 2 and match.winner ~= nil then
		Progression.ApplyElo(rated[1].profile, rated[2].profile, match.winner == rated[1].teamId)
	end
	-- Save rewards, quests and rating together after the mutations.
	for player in humans do
		ProfileStore.SaveSoon(player)
	end
	-- A client notification must not interrupt either player's reward or save.
	for player, notice in notices do
		if player.Parent then
			local ok, failure = pcall(function()
				Remotes.MatchReward:FireClient(player, notice)
			end)
			if not ok then warn("[Matchmaking] reward notification failed:", player.UserId, failure) end
		end
	end
end

local function launch(teams, humans, practice, guided, onReturn)
	local players = {}
	for player in humans do
		queue[player] = nil
		table.insert(players, player)
		QueueStatus:FireClient(player, "found", practice == true)
	end
	local match = Match.new(teams, {rated = not practice})
	match.onReturn = onReturn
	match.guidedPractice = guided == true
	if match.guidedPractice then
		match.byTeam[2][1].target = match.byTeam[1][1]
	end
	local builds = {}
	for _, player in players do
		local profile = ProfileStore.Get(player)
		if profile then builds[player] = Progression.MatchBuilds(profile, match.units, player) end
	end
	MatchRunner.Start(match, players, function(finished)
		finish(finished, humans)
	end, builds)
end

local function completeTeams(first, second, firstMmr, secondMmr)
	local taken = {}
	for _, roster in {first, second} do
		for _, entry in roster do taken[entry.heroId] = true end
	end
	fillWithBots(first, taken, firstMmr)
	fillWithBots(second, taken, secondMmr)
	return { [1] = first, [2] = second }
end

local function startPvp(a, b, onReturn)
	if a.Parent ~= Players or b.Parent ~= Players or MatchRunner.GetMatch(a) or MatchRunner.GetMatch(b) then return false end
	local pa, pb = ProfileStore.Get(a), ProfileStore.Get(b)
	if not pa or not pb or #selectedHeroIds(pa) == 0 or #selectedHeroIds(pb) == 0 then
		return false
	end
	local teams = completeTeams(teamEntries(a, pa), teamEntries(b, pb), pa.mmr, pb.mmr)
	launch(teams, { [a] = 1, [b] = 2 }, false, nil, onReturn)
	return true
end

local function startVsBots(player, guided)
	local profile = ProfileStore.Get(player)
	if not profile then
		return false, "no_heroes"
	end
	local mine = teamEntries(player, profile, guided and Progression.TrainingTeam(profile))
	if #mine == 0 then return false, "no_heroes" end
	launch(completeTeams(mine, {}, profile.mmr, profile.mmr), { [player] = 1 }, true, guided)
	return true
end

StartPractice.OnServerInvoke = function(player)
	if reserved or queue[player] or (dispatch and dispatch:busy(player)) or MatchRunner.GetMatch(player) then return false, "busy" end
	return startVsBots(player, true)
end

local function valid(entry)
	local p = entry.player
	return p.Parent ~= nil and queue[p] == entry and not MatchRunner.GetMatch(p)
end

-- Цикл подбора раз в секунду
task.spawn(function()
	while true do
		task.wait(1)
		local now = os.clock()
		local list = {}
		for _, e in queue do
			local profile = valid(e) and ProfileStore.Get(e.player)
			if profile and #profile.roster > 0 then
				e.size = #selectedHeroIds(profile)
				table.insert(list, e)
			else
				queue[e.player] = nil
			end
		end
		table.sort(list, function(x, y)
			return x.joinedAt < y.joinedAt
		end)

		local used = {}
		for i, a in list do
			if not used[a] then
				local best = QueueRules.bestAfter(list, i, used, now)
				if best then
					used[a], used[best] = true, true
					startPvp(a.player, best.player)
				elseif now - a.joinedAt >= QueueConfig.BotAfter then
					used[a] = true
					startVsBots(a.player)
				end
			end
		end
	end
end)

JoinQueue.OnServerInvoke = function(player)
	local profile = ProfileStore.Get(player)
	if not profile or #profile.roster == 0 then
		return false, "no_heroes"
	end
	if reserved or queue[player] or (dispatch and dispatch:busy(player)) or MatchRunner.GetMatch(player) then
		return false, "busy"
	end
	if dispatch then
		if not dispatch:join(player, #selectedHeroIds(profile), profile.mmr or 1000) then return false, "queue_unavailable" end
		QueueStatus:FireClient(player, "queued")
		return true
	end
	queue[player] = {
		player = player,
		joinedAt = os.clock(),
		mmr = profile.mmr or 1000,
		size = #selectedHeroIds(profile),
	}
	QueueStatus:FireClient(player, "queued")
	return true
end

LeaveQueue.OnServerInvoke = function(player)
	if dispatch and dispatch:busy(player) then
		if not dispatch:cancel(player) then return false, "busy" end
		QueueStatus:FireClient(player, "left")
		return true
	end
	if queue[player] then
		queue[player] = nil
		QueueStatus:FireClient(player, "left")
		return true
	end
	if reserved or MatchRunner.GetMatch(player) or player:GetAttribute("InMatch") == true then
		return false, "busy"
	end
	return true, "not_queued"
end

Players.PlayerRemoving:Connect(function(player)
	queue[player] = nil
end)

if cloudEnabled then
	local MatchDispatch = require(script.Parent.MatchDispatch)
	dispatch = MatchDispatch.new({
		start = function(a, b)
			return startPvp(a, b, function(player) dispatch:returnToLobby(player) end)
		end,
		ready = function(player) return ProfileStore.Get(player) ~= nil end,
		departedSearch = function(player, reason) QueueStatus:FireClient(player, "left", reason) end,
		found = function(player) QueueStatus:FireClient(player, "found", false) end,
		sendToBots = function(player)
			if not startVsBots(player) then QueueStatus:FireClient(player, "left") end
		end,
	})
	if reserved then
		Players.PlayerAdded:Connect(function(player) dispatch:registerArrival(player) end)
		for _, player in Players:GetPlayers() do task.spawn(dispatch.registerArrival, dispatch, player) end
	end
	task.spawn(function()
		while task.wait(QueueConfig.CloudPoll) do
			if reserved then dispatch:pollReserved() else dispatch:pollLobby() end
		end
	end)
end
