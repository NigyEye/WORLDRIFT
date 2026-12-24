-- Studio Play, клиент. Установить мышь в нужное место и не двигать 2,5 секунды.
local pl=game.Players.LocalPlayer
local gui=pl.PlayerGui
local b=gui:FindFirstChild("Menu_heroes",true)
local face=b.Parent.LiquidBody.OnePieceLiquidBody
local img=face.ImageContent.Object
local title=b.VectorTitle
local pointer=b:GetAttribute("LiquidHover") or false
local report={frames=0,hover=pointer,button=tostring(b.AbsoluteSize),title=tostring(title.AbsoluteSize),font=b.TextSize,position=tostring(b.AbsolutePosition),badBounds=0,leaks=0,flows=0,visible=0,drift=0,layerCount=0}
local start=os.clock()
local initial=b.AbsolutePosition
local lo,hi=math.huge,0
local thread
for _,v in gui:GetDescendants() do
	if v.Name=="WaterThreads" and v.Visible then
		thread=v
		report.layerCount+=1
		assert(not v.Active and not v.Selectable and not v.Interactable)
	end
end
local previous
repeat
	game:GetService("RunService").RenderStepped:Wait()
	local w,h=face.ImageRectSize.X,face.ImageRectSize.Y
	local raw=img:ReadPixelsBuffer(face.ImageRectOffset,face.ImageRectSize)
	local height=0
	for y=0,h-1 do
		height+=buffer.readu8(raw,4*(y*w+w/2)+3)/255
		if buffer.readu8(raw,4*y*w+3)>0 or buffer.readu8(raw,4*(y*w+w-1)+3)>0 then report.leaks+=1 end
	end
	for x=0,w-1 do
		if buffer.readu8(raw,4*x+3)>0 or buffer.readu8(raw,4*((h-1)*w+x)+3)>0 then report.leaks+=1 end
	end
	lo,hi=math.min(lo,height),math.max(hi,height)
	if tostring(b.AbsoluteSize)~=report.button or tostring(title.AbsoluteSize)~=report.title or b.TextSize~=report.font then report.badBounds+=1 end
	report.drift=math.max(report.drift,(b.AbsolutePosition-initial).Magnitude)
	if thread and thread.Visible then
		local pixels=img:ReadPixelsBuffer(thread.ImageRectOffset,thread.ImageRectSize)
		local sum=0
		for i=3,buffer.len(pixels)-1,4 do sum+=buffer.readu8(pixels,i) end
		if sum>0 then report.visible+=1 end
		if previous and sum~=previous then report.flows+=1 end
		previous=sum
	end
	report.frames+=1
until os.clock()-start>2.5
report.centerMin=lo
report.centerMax=hi
return game:GetService("HttpService"):JSONEncode(report)
