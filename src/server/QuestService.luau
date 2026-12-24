-- Квесты: периоды, прогресс, награды. Чистая логика на таблице профиля (profile.quests), без DataStore.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local QuestData = require(ReplicatedStorage.Shared.QuestData)
local Progression = require(script.Parent.Progression)

local QuestService = {}

local PERIODS = { "daily", "weekly", "monthly", "event" }

function QuestService.PeriodKey(period, now)
	local t = os.date("!*t", now)
	if period == "daily" then
		return ("%04d-%02d-%02d"):format(t.year, t.month, t.day)
	elseif period == "weekly" then
		-- неделя с понедельника, 1970-01-01 был четвергом
		return "w" .. math.floor((math.floor(now / 86400) + 3) / 7)
	elseif period == "monthly" then
		return ("%04d-%02d"):format(t.year, t.month)
	end
	return QuestData.ActiveEvent
end

-- Сбрасывает периоды, которые закончились.
function QuestService.Ensure(profile, now)
	profile.quests = profile.quests or {}
	for _, period in PERIODS do
		local key = QuestService.PeriodKey(period, now)
		local slot = profile.quests[period]
		if not slot or slot.key ~= key then
			profile.quests[period] = { key = key, progress = {}, claimed = {} }
		end
	end
end

local function isActive(quest)
	return quest.period ~= "event" or quest.event == QuestData.ActiveEvent
end

-- Записывает прогресс по счётчику во все подходящие активные квесты.
function QuestService.Record(profile, stat, amount, now)
	QuestService.Ensure(profile, now)
	for _, q in QuestData.Quests do
		if q.kind == "counter" and q.stat == stat and isActive(q) then
			local slot = profile.quests[q.period]
			slot.progress[q.id] = (slot.progress[q.id] or 0) + amount
		end
	end
end

-- Вызывать в конце матча. heroStats: { [heroId] = { damage, counters, ults, ... } }
function QuestService.RecordMatch(profile, won, heroStats, now)
	QuestService.Record(profile, "matches", 1, now)
	if won then
		QuestService.Record(profile, "wins", 1, now)
	end
	local damage, counters, ults = 0, 0, 0
	for _, s in heroStats or {} do
		damage += s.damage or 0
		counters += s.counters or 0
		ults += s.ults or 0
	end
	if damage > 0 then
		-- Fractional HP loss is real progress. Round only the displayed total, never each match.
		QuestService.Record(profile, "damage", damage, now)
	end
	if counters > 0 then
		QuestService.Record(profile, "counters", counters, now)
	end
	if ults > 0 then
		QuestService.Record(profile, "ults", ults, now)
	end
end

function QuestService.Progress(profile, quest)
	if quest.kind == "state" then
		if quest.state == "maxedHeroes" then
			return Progression.MaxedHeroCount(profile)
		end
		return 0
	end
	local slot = profile.quests[quest.period]
	return slot and slot.progress[quest.id] or 0
end

local function findQuest(questId)
	for _, q in QuestData.Quests do
		if q.id == questId and isActive(q) then
			return q
		end
	end
	return nil
end

function QuestService.Claim(profile, questId, now)
	QuestService.Ensure(profile, now)
	local q = findQuest(questId)
	if not q then
		return false, "unknown_quest"
	end
	local slot = profile.quests[q.period]
	if slot.claimed[q.id] then
		return false, "already_claimed"
	end
	if QuestService.Progress(profile, q) < q.target then
		return false, "not_complete"
	end

	slot.claimed[q.id] = true
	local r = q.reward
	profile.coins += r.coins or 0
	profile.essence += r.essence or 0
	profile.portal.capsules += r.capsules or 0
	if r.xp then
		local credited = Progression.AddXp(profile, r.xp)
		if credited ~= r.xp then
			-- Only the receipt changes. The quest list uses the shared nominal reward.
			r = table.clone(r)
			r.xp = credited
		end
	end
	return true, r
end

-- Список для интерфейса.
function QuestService.List(profile, now)
	QuestService.Ensure(profile, now)
	local out = {}
	for _, q in QuestData.Quests do
		if isActive(q) then
			local slot = profile.quests[q.period]
			local progress = QuestService.Progress(profile, q)
			if q.stat == "damage" then progress = math.floor(progress) end
			table.insert(out, {
				id = q.id,
				period = q.period,
				text = q.text,
				progress = math.min(progress, q.target),
				target = q.target,
				claimed = slot.claimed[q.id] == true,
				reward = q.reward,
			})
		end
	end
	return out
end

return QuestService
