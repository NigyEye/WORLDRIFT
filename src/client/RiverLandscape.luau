-- Constant-level water along the curve between the modeled river banks.
local RiverLandscape = {}

function RiverLandscape.sample(origin, points)
    assert(#points >= 2, "river needs at least two points")
    local level = origin.Y - 12
    local samples = {}
    for i = 1, #points - 1 do
        local a, b = origin + points[i], origin + points[i + 1]
        local span = Vector3.new(b.X-a.X, 0, b.Z-a.Z)
        local steps = math.max(1, math.ceil(span.Magnitude / 3))
        for j = 0, steps - 1 do
            local p = a:Lerp(b, j / steps)
            table.insert(samples, Vector3.new(p.X, level, p.Z))
        end
    end
    local last = origin + points[#points]
    table.insert(samples, Vector3.new(last.X, level, last.Z))

    return samples
end

function RiverLandscape.halfWidth(index)
    return 8.4 + math.sin(index * 0.065) * 1.7 + math.sin(index * 0.19 + 0.7) * 0.65
end

-- A shared shore mask keeps quiet sandy reaches free from the large boulder line.
function RiverLandscape.isSandy(index, side)
    local phase = (index + (side == 1 and 13 or 0)) % 43
    return phase >= 9 and phase <= 18
end

function RiverLandscape.build(terrain, origin, points)
    local samples = RiverLandscape.sample(origin, points)
    for i = 1, #samples - 1 do
        local a, b = samples[i], samples[i+1]
        local length = (b-a).Magnitude
        if length > 0.01 then
            local center = (a+b) * 0.5 - Vector3.new(0, 4, 0)
            local halfWidth = RiverLandscape.halfWidth(i)
            -- All segments share one top level: balls produced swollen water patches.
            terrain:FillBlock(CFrame.lookAt(center, center+(b-a)), Vector3.new(halfWidth*2, 8, length+4), Enum.Material.Water)
        end
        if i % 32 == 0 then task.wait() end
    end
    terrain.WaterColor = Color3.fromRGB(79, 120, 131)
    terrain.WaterTransparency = 0.31
    terrain.WaterReflectance = 0.72
    terrain.WaterWaveSize = 0.18
    terrain.WaterWaveSpeed = 7
    return samples
end

return RiverLandscape
