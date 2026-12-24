-- Pure session-record transforms and a small injected DataStore commit boundary.
-- No Players/RunService hooks and no real storage is acquired by this module.
local Session = {}

function Session.Clone(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, item in value do copy[key] = Session.Clone(item) end
	return copy
end

function Session.Owns(record, token)
	return token ~= nil and type(record) == "table" and type(record._session) == "table"
		and record._session.token == token
end

function Session.Claim(record, token, now, ttl, jobId)
	local source = type(record) == "table" and record or {}
	local lock = source._session
	if type(lock) == "table" and lock.token ~= token
		and type(lock.expiresAt) == "number" and lock.expiresAt > now then return nil end
	local claimed = Session.Clone(source)
	claimed._session = {token=token, expiresAt=now+ttl, jobId=jobId}
	return claimed
end

function Session.Write(record, token, snapshot, now, ttl, release)
	if not Session.Owns(record, token) then return nil end
	local saved = Session.Clone(snapshot)
	if release then
		saved._session = nil
	else
		saved._session = Session.Clone(record._session)
		saved._session.expiresAt = now+ttl
	end
	return saved
end

function Session.Commit(store, key, token, snapshot, now, ttl, release)
	local success, result = pcall(function()
		return store:UpdateAsync(key, function(current)
			return Session.Write(current, token, snapshot, now, ttl, release)
		end)
	end)
	if not success then return "error", result end
	if type(result) ~= "table" then return "ownership_lost", result end
	if release then
		if result._session == nil then return "released", result end
	elseif Session.Owns(result, token) then
		return "saved", result
	end
	return "ownership_lost", result
end

return Session
