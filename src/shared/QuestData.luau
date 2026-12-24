-- Квесты. period: daily (сброс в 00:00 UTC), weekly (понедельник 00:00 UTC), monthly (1-е число),
-- event (привязан к обновлению: при смене ActiveEvent набор сбрасывается).
-- kind = "counter": считается из боёв по stat. kind = "state": берётся из профиля (например прокачка героев).
-- Награды: coins (монеты), essence (эссенция, её мало), xp (опыт аккаунта), capsules (капсулы портала).
local QuestData = {}

QuestData.ActiveEvent = "update_1" -- менять с каждым обновлением

QuestData.Quests = {
	-- Ежедневные
	{ id = "d_play", period = "daily", kind = "counter", stat = "matches", target = 3, text = "Сыграть 3 боя", reward = { coins = 40, xp = 80 } },
	{ id = "d_win", period = "daily", kind = "counter", stat = "wins", target = 1, text = "Выиграть 1 бой", reward = { coins = 30, essence = 2 } },
	{ id = "d_damage", period = "daily", kind = "counter", stat = "damage", target = 15000, text = "Нанести 15 000 урона", reward = { coins = 40 } },
	{ id = "d_counter", period = "daily", kind = "counter", stat = "counters", target = 8, text = "Сделать 8 контратак", reward = { coins = 30, xp = 60 } },

	-- Еженедельные
	{ id = "w_win", period = "weekly", kind = "counter", stat = "wins", target = 10, text = "Выиграть 10 боёв", reward = { coins = 200, essence = 8, xp = 300 } },
	{ id = "w_ults", period = "weekly", kind = "counter", stat = "ults", target = 25, text = "Применить 25 ультов", reward = { coins = 150 } },
	{ id = "w_portal", period = "weekly", kind = "counter", stat = "capsules_opened", target = 1, text = "Открыть капсулу портала", reward = { coins = 100, essence = 5 } },

	-- Ежемесячные
	{ id = "m_win", period = "monthly", kind = "counter", stat = "wins", target = 60, text = "Выиграть 60 боёв", reward = { coins = 700, essence = 30, capsules = 1 } },
	{ id = "m_play", period = "monthly", kind = "counter", stat = "matches", target = 200, text = "Сыграть 200 боёв", reward = { coins = 500, essence = 20 } },

	-- Событийные (на обновление)
	{
		id = "e_max3",
		period = "event",
		event = "update_1",
		kind = "state",
		state = "maxedHeroes",
		target = 3,
		text = "Прокачать дерево резонанса минимум 3 героев до максимума",
		reward = { coins = 800, essence = 60, capsules = 2 },
	},
	{ id = "e_win30", period = "event", event = "update_1", kind = "counter", stat = "wins", target = 30, text = "Выиграть 30 боёв за обновление", reward = { coins = 300, essence = 20 } },
}

return QuestData
