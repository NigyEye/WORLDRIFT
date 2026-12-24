local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.MatchQueueConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config)
local Queue = require(script.Parent.CrossServerQueue)
local Dispatch = {}
Dispatch.__index = Dispatch

function Dispatch.readJoin(data, universeId, placeId, userId)
	if data.SourceGameId ~= universeId or data.SourcePlaceId ~= placeId then return nil end
	local payload = data.TeleportData
	if type(payload) ~= "table" or type(payload.token) ~= "string" or #payload.token ~= 36 then return nil end
	local size = payload.size
	if type(size) ~= "number" or size ~= math.floor(size) or size < 1 or size > CombatConfig.TeamSize then return nil end
	return {token = payload.token, size = size, userId = userId}
end

function Dispatch.new(options)
	local self = setmetatable({
		queue = Queue.live(), tickets = {}, pending = {}, arrivals = {}, reserveAfter = {},
		placeId = game.PlaceId, job = game.JobId, privateId = game.PrivateServerId,
		start = options.start, ready = options.ready, departedSearch = options.departedSearch,
		sendToBots = options.sendToBots, found = options.found,
	}, Dispatch)
	TeleportService.TeleportInitFailed:Connect(function(player, result, _, placeId, teleportOptions)
		local pending = self.pending[player]
		if pending and pending.inFlight and placeId == self.placeId and teleportOptions then
			local sent, failed = pending.options:GetTeleportData(), teleportOptions:GetTeleportData()
			if (sent == nil and failed == nil) or (sent and failed and sent.token == failed.token) then
				pending.inFlight = false
				pending.terminal = result ~= Enum.TeleportResult.Failure and result ~= Enum.TeleportResult.Flooded
				pending.retryAt = os.clock() + (result == Enum.TeleportResult.Flooded and Config.TeleportFloodRetry or Config.TeleportRetry)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local ticket = self.tickets[player]
		self.tickets[player], self.pending[player], self.arrivals[player] = nil, nil, nil
		if ticket then self.queue:cancel(ticket, os.time()) end
	end)
	return self
end

function Dispatch:busy(player)
	return self.tickets[player] ~= nil or self.pending[player] ~= nil
end

function Dispatch:join(player, size, mmr)
	if self:busy(player) then return false end
	local ticket = {userId = player.UserId, nonce = HttpService:GenerateGUID(false), job = self.job, size = size, mmr = mmr}
	self.tickets[player] = ticket
	local joined = self.queue:join(ticket, os.time())
	if not joined or player.Parent ~= Players or self.tickets[player] ~= ticket then
		self.queue:cancel(ticket, os.time())
		if self.tickets[player] == ticket then self.tickets[player] = nil end
		return false
	end
	return true
end

function Dispatch:cancel(player)
	local ticket = self.tickets[player]
	if not ticket then return not self.pending[player] end
	if not self.queue:cancel(ticket, os.time()) then return false end
	if self.tickets[player] == ticket then self.tickets[player] = nil end
	return true
end

function Dispatch:_send(player, accessCode, payload, expiresAt)
	if self.pending[player] then return end
	local options = Instance.new("TeleportOptions")
	if accessCode then options.ReservedServerAccessCode = accessCode end
	if payload then options:SetTeleportData(payload) end
	local ticket = accessCode and self.tickets[player]
	local pending = {options = options, inFlight = false, retryAt = os.clock()}
	self.pending[player] = pending
	task.spawn(function()
		local attempts = 0
		while self.pending[player] == pending and player.Parent == Players and os.time() < expiresAt do
			if not pending.inFlight then
				if pending.terminal or attempts >= Config.TeleportAttempts then break end
				if os.clock() < pending.retryAt then
					task.wait(math.min(Config.CloudPoll, pending.retryAt - os.clock()))
					continue
				end
				attempts += 1
				pending.inFlight = true
				local ok = pcall(TeleportService.TeleportAsync, TeleportService, self.placeId, {player}, options)
				if not ok then
					pending.inFlight = false
					pending.retryAt = os.clock() + Config.TeleportRetry
				end
			else
				task.wait(Config.CloudPoll)
			end
		end
		if self.pending[player] == pending and ticket and not pending.inFlight and os.time() < expiresAt then
			self.queue:abandonDeparture(ticket, payload.token, os.time())
		end
		if self.pending[player] == pending then
			self.pending[player] = nil
			self.tickets[player] = nil
			if player.Parent == Players then
				if accessCode then self.departedSearch(player, "teleport_failed") else player:Kick("Не удалось вернуться в лобби. Войди в игру снова.") end
			end
		end
		options:Destroy()
	end)
end

function Dispatch:returnToLobby(player)
	self:_send(player, nil, nil, os.time() + Config.AssignmentTtl)
end

function Dispatch:pollLobby()
	local sizes = {}
	for player, ticket in self.tickets do
		if self.pending[player] then continue end
		local current, reason = self.queue:refresh(ticket, os.time())
		if self.tickets[player] ~= ticket or player.Parent ~= Players then continue end
		if current and current.assignment then
			local assignment = current.assignment
			self.found(player)
			self:_send(player, assignment.accessCode, {token = assignment.token, size = ticket.size}, assignment.expiresAt)
		elseif current and not current.reservation and os.time() - current.joinedAt >= Config.CloudBotAfter then
			if self:cancel(player) and player.Parent == Players then self.sendToBots(player) end
		elseif current then
			sizes[ticket.size] = true
		elseif reason == "rejected" then
			self.tickets[player] = nil
			self.departedSearch(player)
		end
	end
	for size in sizes do
		if os.clock() < (self.reserveAfter[size] or 0) then continue end
		local token = HttpService:GenerateGUID(false)
		local pair = self.queue:reserve(size, self.job, token, os.time())
		if pair then
			local ok, code, id = pcall(TeleportService.ReserveServerAsync, TeleportService, self.placeId)
			if ok and type(code) == "string" and code ~= "" and type(id) == "string" and id ~= "" then
				self.queue:commit(pair, token, {accessCode = code, privateServerId = id}, os.time())
			else
				self.reserveAfter[size] = os.clock() + Config.ReservationRetry
				self.queue:releaseReservation(pair, token, os.time())
			end
		end
	end
end

function Dispatch:registerArrival(player)
	local rider = Dispatch.readJoin(player:GetJoinData(), game.GameId, self.placeId, player.UserId)
	if self.started or not rider then self:returnToLobby(player); return end
	self.arrivals[player] = {rider = rider, deadline = os.time() + Config.ArrivalTimeout}
end

function Dispatch:pollReserved()
	if self.started then return end
	local verified = {}
	for player, arrival in self.arrivals do
		local assignment = self.queue:arrival(arrival.rider, self.privateId, os.time())
		if player.Parent ~= Players then
			self.arrivals[player] = nil
		elseif os.time() >= arrival.deadline then
			self.arrivals[player] = nil
			self:returnToLobby(player)
		elseif assignment and self.ready(player) then
			verified[player.UserId] = {player = player, rider = arrival.rider, assignment = assignment}
		end
	end
	for _, entry in verified do
		local users = entry.assignment.users
		local first, second = verified[users[1]], verified[users[2]]
		if first and second and first.player.Parent == Players and second.player.Parent == Players
			and self.queue:claimMatch(first.rider, second.rider, self.privateId, self.job, os.time()) then
			if not self.start(first.player, second.player) then
				self:returnToLobby(first.player)
				self:returnToLobby(second.player)
			end
			self.started = true
			table.clear(self.arrivals)
			return
		end
	end
end

return Dispatch
