-- A plain, short fade is reserved for reduced motion or a failed 3D load.
-- With the passage present no scaled GUI image ever covers a journey.
local D=require(script.Parent:WaitForChild("PassageData"))
return function(cover)
	cover.BackgroundTransparency=1
	cover.BorderSizePixel=0
	return function(edge,u,enabled)
		if not enabled or u<=0 or u>=1 then
			if cover.BackgroundTransparency~=1 then cover.BackgroundTransparency=1 end
			return
		end
		local t=math.clamp((math.abs(u-D.Relay)-D.Black)/D.Cover,0,1)
		cover.BackgroundColor3=D[edge].Shade
		cover.BackgroundTransparency=t*t*(3-2*t)
	end
end
