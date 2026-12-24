local CELL_SIZE = 12
local Ground = {}

function Ground.new()
	local cells = {}
	local function key(x, z)
		return tostring(x) .. ":" .. tostring(z)
	end

	local function add(a, b, c)
		local ab, ac = b - a, c - a
		local normal = ab:Cross(ac)
		if math.abs(normal.Y) < 0.00001 then return end
		local triangle = {
			origin = a,
			along = ab,
			across = ac,
			depth = 1 / (ab.X * ac.Z - ab.Z * ac.X),
			normal = normal.Y > 0 and normal.Unit or -normal.Unit,
		}
		for x = math.floor(math.min(a.X, b.X, c.X) / CELL_SIZE), math.floor(math.max(a.X, b.X, c.X) / CELL_SIZE) do
			for z = math.floor(math.min(a.Z, b.Z, c.Z) / CELL_SIZE), math.floor(math.max(a.Z, b.Z, c.Z) / CELL_SIZE) do
				local cellKey = key(x, z)
				local cell = cells[cellKey]
				if not cell then
					cell = {}
					cells[cellKey] = cell
				end
				table.insert(cell, triangle)
			end
		end
	end

	local function at(x, z)
		local cell = cells[key(math.floor(x / CELL_SIZE), math.floor(z / CELL_SIZE))]
		if not cell then return nil end
		local highest, normal
		for _, t in cell do
			local dx, dz = x - t.origin.X, z - t.origin.Z
			local u = (dx * t.across.Z - dz * t.across.X) * t.depth
			local v = (t.along.X * dz - t.along.Z * dx) * t.depth
			if u >= -1e-6 and v >= -1e-6 and u + v <= 1 + 1e-6 then
				local y = t.origin.Y + u * t.along.Y + v * t.across.Y
				if not highest or y > highest then
					highest, normal = y, t.normal
				end
			end
		end
		return highest, normal
	end

	return add, at
end

return Ground
