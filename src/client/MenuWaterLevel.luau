local cfg=require(script.Parent:WaitForChild("RiverNoticeData"))
local skin=require(script.Parent:WaitForChild("LiquidSkin"))
local tide=require(script.Parent:WaitForChild("GlassTide"))
return function(control)
	local previous
	local fill=cfg.Rest
	local channel=control:GetAttribute("FlowChannel")
	return function(t,still)
		local dt=math.clamp(t-(previous or t),0,cfg.MaxStep)
		previous=t
		local cursor,inset=skin.pointerPosition()
		local goal=cfg.Rest
		local x,over=.5,false
		if cursor and not still then
			local size=control.AbsoluteSize
			local p=cursor-inset-control.AbsolutePosition
			if size.Y>0 and size.X>0 and p.X>=0 and p.X<=size.X and p.Y>=0 and p.Y<=size.Y then
				goal=math.min(cfg.Max,1-p.Y/size.Y)
				x,over=p.X/size.X,true
				-- A pointer lowered quickly drains the pool through the same response curve.
			end
		end
		local rate=cfg.Rise/(1+cfg.Resistance*fill*fill)
		fill=still and cfg.Rest or fill+math.clamp(goal-fill,-cfg.Drain*dt,rate*dt)
		if channel then tide.set(channel,fill,x,over,dt,still) end
		return fill
	end
end
