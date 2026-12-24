-- Atomic queue state shared by lobby servers. The caller must pass server timestamps,
-- a fresh nonce per join, and a fresh reservation token per attempt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.MatchQueueConfig)
local Rules = require(script.Parent.MatchQueueRules)

local Queue = {}
Queue.__index = Queue

function Queue.new(map)
	return setmetatable({map = map}, Queue)
end

function Queue.live()
	local service = game:GetService("MemoryStoreService")
	return Queue.new(service:GetHashMap(Config.CloudMap))
end

local function clean(state, now)
	local tickets = {}
	for key, saved in state or {} do
		local ticket = table.clone(saved)
		if ticket.assignment and ticket.assignment.expiresAt <= now then
			continue
		end
		if not ticket.assignment and ticket.expiresAt <= now then
			continue
		end
		if ticket.reservation and ticket.reservation.expiresAt <= now then
			ticket.reservation = nil
		end
		tickets[key] = ticket
	end
	-- A ticket may expire before its newer reservation. Release only orphaned
	-- holds after filtering both sides, without resetting the survivor's queue age.
	for _, ticket in tickets do
		local hold = ticket.reservation
		if not hold then continue end
		local partner = tickets[tostring(hold.partner)]
		local other = partner and partner.reservation
		if not other or other.token ~= hold.token or other.partner ~= ticket.userId then
			ticket.reservation = nil
		end
	end
	return tickets
end

function Queue:_update(size, now, transform)
	local ok, result = pcall(self.map.UpdateAsync, self.map, tostring(size), function(old)
		local state = clean(old, now)
		if transform(state) then return state end
		return nil
	end, Config.BucketTtl)
	if not ok then return nil, "queue_unavailable" end
	return result, result == nil and "rejected" or nil
end

function Queue:join(ticket, now)
	local key = tostring(ticket.userId)
	local state, failure = self:_update(ticket.size, now, function(entries)
		local existing = entries[key]
		if existing then return existing.nonce == ticket.nonce end
		local count = 0
		for _ in entries do count += 1 end
		if count >= Config.BucketCapacity then return false end
		entries[key] = {
			userId = ticket.userId, nonce = ticket.nonce, size = ticket.size,
			job = ticket.job, mmr = ticket.mmr, joinedAt = now, expiresAt = now + Config.TicketTtl,
		}
		return true
	end)
	return state and state[key], failure
end

function Queue:refresh(ticket, now)
	local key = tostring(ticket.userId)
	local state, failure = self:_update(ticket.size, now, function(entries)
		local current = entries[key]
		if not current or current.nonce ~= ticket.nonce then return false end
		current.expiresAt = now + Config.TicketTtl
		return true
	end)
	return state and state[key], failure
end

function Queue:cancel(ticket, now)
	return self:_update(ticket.size, now, function(entries)
		local key = tostring(ticket.userId)
		local current = entries[key]
		if not current or current.nonce ~= ticket.nonce or current.assignment then return false end
		local reservation = current.reservation
		if reservation then
			local partner = entries[tostring(reservation.partner)]
			if partner and partner.reservation and partner.reservation.token == reservation.token then
				partner.reservation = nil
			end
		end
		entries[key] = nil
		return true
	end)
end

-- Release only a failed departure. The other player may already be in transit.
function Queue:abandonDeparture(ticket, token, now)
	return self:_update(ticket.size, now, function(entries)
		local key = tostring(ticket.userId)
		local current = entries[key]
		if not current or current.nonce ~= ticket.nonce or current.job ~= ticket.job then return false end
		local assignment = current.assignment
		if not assignment or assignment.token ~= token or assignment.matchJob then return false end
		entries[key] = nil
		return true
	end)
end

function Queue:reserve(size, job, token, now)
	local function belongsToJob(first, candidate)
		return first.job == job or candidate.job == job
	end
	local state, failure = self:_update(size, now, function(entries)
		local available = {}
		for _, ticket in entries do
			if ticket.reservation and ticket.reservation.token == token then return true end
			if not ticket.reservation and not ticket.assignment then table.insert(available, ticket) end
		end
		table.sort(available, function(a, b)
			if a.joinedAt == b.joinedAt then return a.userId < b.userId end
			return a.joinedAt < b.joinedAt
		end)
		for index, first in available do
			local partner = Rules.bestAfter(available, index, {}, now, belongsToJob)
			if partner then
				first.reservation = {token = token, partner = partner.userId, expiresAt = now + Config.ReservationTtl}
				partner.reservation = {token = token, partner = first.userId, expiresAt = now + Config.ReservationTtl}
				return true
			end
		end
		return false
	end)
	if not state then return nil, failure end
	local pair = {}
	for _, current in state do
		if current.reservation and current.reservation.token == token then table.insert(pair, current) end
	end
	table.sort(pair, function(a, b) return a.userId < b.userId end)
	if #pair ~= 2 then return nil, "incomplete_pair" end
	return pair
end

-- A failed allocation frees matching reservations but keeps their queue age.
function Queue:releaseReservation(pair, token, now)
	return self:_update(pair[1].size, now, function(entries)
		local released = false
		for _, saved in pair do
			local current = entries[tostring(saved.userId)]
			if current and current.nonce == saved.nonce and current.reservation
				and current.reservation.token == token then
				current.reservation = nil
				released = true
			end
		end
		return released
	end)
end

function Queue:commit(pair, token, assignment, now)
	local first, second = pair[1], pair[2]
	local state, failure = self:_update(first.size, now, function(entries)
		local a = entries[tostring(first.userId)]
		local b = entries[tostring(second.userId)]
		if not a or not b or a.nonce ~= first.nonce or b.nonce ~= second.nonce then return false end
		if a.assignment and b.assignment then return a.assignment.token == token and b.assignment.token == token end
		if not (a.reservation and b.reservation and a.reservation.token == token and b.reservation.token == token) then return false end
		local ready = {
			token = token, privateServerId = assignment.privateServerId,
			accessCode = assignment.accessCode, expiresAt = now + Config.AssignmentTtl,
			users = {first.userId, second.userId},
		}
		a.assignment, b.assignment = ready, ready
		a.reservation, b.reservation = nil, nil
		return true
	end)
	return state and state[tostring(first.userId)].assignment, failure
end

local function assignmentFor(entries, rider, privateId)
	local ticket = entries[tostring(rider.userId)]
	local assignment = ticket and ticket.assignment
	if not assignment or assignment.token ~= rider.token or assignment.privateServerId ~= privateId then return nil end
	return assignment
end

function Queue:arrival(rider, privateId, now)
	local ok, state = pcall(self.map.GetAsync, self.map, tostring(rider.size))
	if not ok then return nil, "queue_unavailable" end
	return assignmentFor(clean(state, now), rider, privateId)
end

function Queue:claimMatch(first, second, privateId, job, now)
	if first.size ~= second.size or first.userId == second.userId then return false end
	local state = self:_update(first.size, now, function(entries)
		local a = assignmentFor(entries, first, privateId)
		local b = assignmentFor(entries, second, privateId)
		if not a or not b or a.token ~= b.token
			or not table.find(a.users, second.userId) then return false end
		if (a.matchJob and a.matchJob ~= job) or (b.matchJob and b.matchJob ~= job) then return false end
		for _, rider in {first, second} do
			local ticket = entries[tostring(rider.userId)]
			ticket.assignment = table.clone(ticket.assignment)
			ticket.assignment.matchJob = job
		end
		return true
	end)
	local winner = state and assignmentFor(state, first, privateId)
	return winner ~= nil and winner.matchJob == job
end

return Queue
