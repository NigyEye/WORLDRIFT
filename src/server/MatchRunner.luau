-- Запускает матч: Heartbeat-тик, боты, рассылка снимков состояния клиентам (10 раз в секунду).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Bot = require(script.Parent.Bot)
local ArenaService = require(script.Parent.ArenaService)

local SkillService = require(script.Parent.SkillService)
local MatchRunner = {}

local SNAPSHOT_INTERVAL = 0.1
local activeByPlayer = {}

function MatchRunner.GetMatch(player)
	return activeByPlayer[player]
end

local function returnToLobby(player, match)
	if activeByPlayer[player] ~= match then return false end
	activeByPlayer[player] = nil
	if player.Parent then
		player:SetAttribute("InMatch", false)
		player:SetAttribute("MatchArenaId", nil)
		player:SetAttribute("GuidedPractice", nil)
		if match.onReturn then match.onReturn(player) end
	end
	return true
end

function MatchRunner.ReturnFromResults(player, arenaId)
	local match = activeByPlayer[player]
	if not match or not match.ended or type(arenaId) ~= "number" or match.arenaId ~= arenaId then return false end
	return returnToLobby(player, match)
end

function MatchRunner.ForfeitPlayer(player)
	local match = activeByPlayer[player]
	if match and match:ForfeitPlayer(player) then match.finishOnce() end
end

local function buildSnapshot(match)
	local now = match.time
	local units = {}
	local ashMarks
	for _, unit in match.units do
		if unit.heroId == "ash_hunter" then ashMarks = unit.marks; break end
	end
	for _, u in match.units do
		local statuses = {}
		for name in u.statuses do
			if u:HasStatus(name, now) then
				table.insert(statuses, name)
			end
		end
		local mark = ashMarks and ashMarks[u.id]
		if not u.alive or (mark and mark.expiresAt <= now) then mark = nil end
		local replyUntil
		if u.alive and u.lastParryTargetId then
			local _, remaining = SkillService.ParryTarget(u, match, now, u.def.skills and u.def.skills[2])
			replyUntil = remaining and workspace:GetServerTimeNow() + remaining
		end
		table.insert(units, {
			replyUntil = replyUntil,
			id = u.id,
			heroId = u.heroId,
			aspectId = u.aspectId,
			team = u.team,
			autoSkills = match.autoSkills[u.owner] == true,
			ownerId = u.owner and u.owner.UserId or 0,
			hp = u.hp,
			maxHp = u.maxHp,
			mana = u.mana,
			maxMana = u.maxMana,
			shield = u.shield,
			gold = math.floor(u.gold),
			alive = u.alive,
			targetId = u.target and u.target.id or 0,
			statuses = statuses,
			ashMarkHits = mark and mark.hitsRemaining,
			ashMarkMax = mark and mark.maxHits,
			ultIn = math.max(0, u.ultReadyAt - now),
			skillsIn = { math.max(0, (u.skillReadyAt[1] or 0) - now), math.max(0, (u.skillReadyAt[2] or 0) - now) },
			pendingSkill = u.pendingSkill and { index=u.pendingSkill.index, remaining=math.max(0,u.pendingSkill.impactAt-now) } or nil,
			guardCharges = u.guardCharges,
			guardFocus = math.floor(u.guardFocus * 100 + .5),
			guardBreakIn = math.max(0, u.guardBrokenUntil - now),
			guardRegenIn = u.guardRegenAt < math.huge and math.max(0, u.guardRegenAt - now) or nil,
			inventory = u.inventory,
			inventoryVersion = u.inventoryVersion,
		})
	end
	return {
		time = now, units = units, arenaId = match.arenaId, started = match.started,
		serverTime = match.guidedPractice and workspace:GetServerTimeNow() or nil,
	}
end

-- players: список Player в матче. onFinished(match) вызывается один раз при конце матча.
function MatchRunner.Start(match, players, onFinished, builds)
	local Remotes = ReplicatedStorage:WaitForChild("Remotes")
	local arena = ArenaService.Build(match)
	match.arenaId = arena:GetAttribute("ArenaId")
	match.started = false
	local startsAt = workspace:GetServerTimeNow() + Config.MatchWarmup
	match.players = players
	local teamsByPlayer = {}
	for _, unit in match.units do
		if unit.owner then teamsByPlayer[unit.owner] = unit.team end
	end
	local finished = false
	match.finishOnce = function()
		if finished then return end
		finished = true
		if onFinished then onFinished(match) end
	end
	for _, p in players do
		activeByPlayer[p] = match
		p:SetAttribute("MatchArenaId", match.arenaId)
		p:SetAttribute("GuidedPractice", match.guidedPractice == true)
		p:SetAttribute("InMatch", true) -- клиент по нему переключает лобби и боевой HUD
	end

	match.onEvent = function(event)
		if event.recipient then
			local recipient = event.recipient
			event.recipient = nil
			if recipient.Parent then Remotes.MatchEvent:FireClient(recipient, event) end
			return
		end
		ArenaService.PlayEvent(match, event)
		for _, p in players do
			if p.Parent then
				local message = event
				if event.type == "MatchEnded" then
					message = table.clone(event)
					message.arenaId = match.arenaId
					message.playerTeam = teamsByPlayer[p]
					message.elapsed = match.time
					message.heroes = {}
					for _, unit in match.units do
						if unit.team == message.playerTeam then
							table.insert(message.heroes, {
								name = unit.def.name,
								taken = math.round(unit.resultTaken or 0),
								dealt = math.round(unit.resultDealt or 0),
								owned = unit.owner == p,
							})
						end
					end
				end
				Remotes.MatchEvent:FireClient(p, message)
			end
		end
	end

	-- Publish contact after mitigation through the existing damage hook, including area skills.
	for _, unit in match.units do
		unit:AddHook("TookDamage", function(target, hit)
			if not match.started or match.ended or not target.alive or not hit.source
				or hit.source.team == target.team or hit.tag == "reflect" then return end
			local fraction = hit.final / target.maxHp
			if fraction < Config.BattlePresentation.HitReaction.MinHealthFraction then return end
			match:Emit({
				type = "FighterHit",
				target = target.id,
				source = hit.source.id,
				healthFraction = fraction,
				serverTime = workspace:GetServerTimeNow(),
			})
		end)
	end

	local lastSentPhase
	local sinceSnapshot = SNAPSHOT_INTERVAL
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		if match.started then
			Bot.Update(match, match.time)
			match:Tick(dt)
		elseif not match.ended and workspace:GetServerTimeNow() >= startsAt then
			match.started = true
			for _, p in players do
				if p.Parent then Remotes.MatchStarted:FireClient(p, match.arenaId) end
			end
		end

		-- Finalize before presentation: a failed snapshot must not strand the match.
		if match.ended then
			connection:Disconnect()
			-- Даём 6 секунд посмотреть итог и награды, потом возвращаем в лобби
			task.delay(Config.ResultsSeconds, function()
				for _, p in players do
					-- A failed player-specific return must not block the rest.
					local ok, failure = pcall(returnToLobby, p, match)
					if not ok then warn("[MatchRunner] automatic return failed:", p.UserId, failure) end
				end
				task.delay(1, function() ArenaService.Destroy(match) end)
			end)
			match.finishOnce()
		end

		sinceSnapshot += dt
		if sinceSnapshot >= SNAPSHOT_INTERVAL or match.ended then
			sinceSnapshot = 0
			local snapshot = buildSnapshot(match)
			ArenaService.ApplySnapshot(match, snapshot)
			-- Сборки не входят в общий снимок. Повторяем при переходе из подготовки в бой.
			local sendPlans = builds and lastSentPhase ~= snapshot.started
			lastSentPhase = snapshot.started
			for _, p in players do
				if p.Parent then
					if sendPlans and builds[p] then
						Remotes.Snapshot:FireClient(p, snapshot, builds[p])
					else
						Remotes.Snapshot:FireClient(p, snapshot)
					end
				end
			end
		end
	end)
end

return MatchRunner
