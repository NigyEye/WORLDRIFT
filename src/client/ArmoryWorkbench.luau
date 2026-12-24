-- Shared station session. Nothing is paid out locally. The server sends a fresh
-- revision and the full inventory after each successful transaction.
local tr = require(script.Parent:WaitForChild("WorldLanguage")).text
local RS=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local Players=game:GetService("Players")
local Market=game:GetService("MarketplaceService")
local Gui=game:GetService("GuiService")
local Shared=RS:WaitForChild("Shared")
local Data=require(Shared:WaitForChild("ArmoryData"))
local Heroes=require(Shared:WaitForChild("HeroData"))
local Buttons=require(script.Parent:WaitForChild("FoundryButtons"))
local Pages=require(script.Parent:WaitForChild("ArmoryPages"))
local M=require(Shared:WaitForChild("MetallurgyData"))
local Bench={}
local rgb=Color3.fromRGB
local white=rgb(229,234,244)
local mist=rgb(164,189,205)
local brass=rgb(237,196,141)
local ink=rgb(4,8,14)
local function panel(parent,name)
	local x=Instance.new("Frame")
	x.Name=name
	x.Size=UDim2.fromScale(1,1)
	x.BackgroundTransparency=1
	x.BorderSizePixel=0
	x.ZIndex=23
	x.Parent=parent
	return x
end
local function label(parent,key)
	local x=Instance.new("TextLabel")
	x.Name=key
	x.BackgroundTransparency=1
	x.BorderSizePixel=0
	x.Font=Enum.Font.GothamMedium
	x.TextWrapped=true
	x.TextXAlignment=Enum.TextXAlignment.Left
	x.TextColor3=white
	x.TextStrokeTransparency=.7
	x.TextStrokeColor3=ink
	x.TextSize=14
	x.Text=""
	x.ZIndex=28
	x.Parent=parent
	return x
end
local reasons={spent=tr("Жила исчерпана"),incomplete=tr("Сначала добудьте все три жилы"),bottom=tr("Все пласты выработаны"),
	tokens=tr("Нет жетонов"),vip=tr("Проверяем доступ в VIP"),fresh=tr("Пласт уже обновлён"),busy=tr("Дождитесь окончания действия"),cooldown=tr("Жила ещё восстанавливается"),hero=tr("Сначала выберите героя в Древе"),
	coins=tr("Не хватает монет"),crystals=tr("Не хватает кристаллов"),owned=tr("Набор уже получен"),same=tr("Уже выбрано"),
	materials=tr("Не хватает материалов"),stale=tr("Запасы обновлены. Проверьте рецепт"),missing=tr("Сначала выкуйте предмет"),
	stars=tr("Нужна следующая звезда героя"),pick=tr("Откройте предыдущую кирку")}
local results={fused=tr("Материалы объединены"),pick=tr("Кирка улучшена"),bundle=tr("Набор получен"),outfit=tr("Облик изменён"),
	forged=tr("Предмет выкован и надет"),equip=tr("Предмет надет"),remove=tr("Предмет снят"),etched=tr("Начертание нанесено")}
function Bench.mount(parent,station,hero,profile,invoke,stage,show,ctx)
	local player=Players.LocalPlayer
	local alive=true
	local links={}
	local root=panel(parent,"Workbench")
	local shade=panel(root,"Soot")
	shade.BackgroundColor3=ink
	shade.BackgroundTransparency=.04
	local fade=Instance.new("UIGradient",shade)
	fade.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.33,.18),NumberSequenceKeypoint.new(1,0)})
	local body=panel(root,"Recipes")
	body.ZIndex=25
	local caption=label(body,"Title")
	caption.Font=Enum.Font.GothamBold
	caption.TextColor3=brass
	local purse=label(body,"Wallet")
	purse.TextColor3=mist
	purse.TextXAlignment=Enum.TextXAlignment.Right
	local note=label(body,"Result")
	note.TextXAlignment=Enum.TextXAlignment.Center
	local list=Instance.new("ScrollingFrame")
	list.Name="Contents"
	list.BackgroundTransparency=1
	list.BorderSizePixel=0
	list.ScrollBarThickness=0
	list.ScrollingDirection=Enum.ScrollingDirection.Y
	list.ElasticBehavior=Enum.ElasticBehavior.WhenScrollable
	list.ZIndex=26
	list.Parent=body
	local down=label(body,"ScrollHint")
	down.TextColor3=mist
	down.TextXAlignment=Enum.TextXAlignment.Center
	down.TextSize=12
	down.Text=tr("Ещё ниже")
	down.Active=false
	local pool,byKey={},{}
	local page=(station=="Mining" and "mine" or station=="Smelting" and "smelt" or "forge")
	local oldPage,confirm
	local count,y,width,short=0,0,0,false
	local render
	local function message(text,color)
		note.Text=text or ""
		note.TextColor3=color or brass
	end
	local function updateView(fresh)
		if fresh and fresh.armory and (not ctx.profile or fresh.armory.revision>=ctx.profile.armory.revision) then
			ctx.profile=fresh
		end
	end
	updateView(profile)
	if not ctx.hero or not Heroes[ctx.hero] then
		ctx.hero=table.find(profile.roster,hero) and hero or profile.roster[1] or hero
	end
	if station=="Plate" then ctx.slot="armor" elseif station=="Blades" then ctx.slot="weapon" end
	ctx.slot=ctx.slot or "weapon"
	ctx.weapons=ctx.weapons or {}
	local function switch(dest,tab)
		if not alive or ctx.busy then return end
		confirm=nil
		if dest and dest~=station then
			ctx.resume=tab
			show(dest)
		else
			page=tab or "forge"
			message()
			render(true)
		end
	end
	page=ctx.resume or page
	ctx.resume=nil
	local function reload()
		local fresh=invoke("GetProfile")
		if not alive then return end
		if fresh and fresh.armory then
			updateView(fresh)
			if not ctx.busy then render() end
		else
			message(tr("Кузница не отвечает. Откройте её ещё раз."))
		end
	end
	local function action(tag,kind,choice,input)
		local profileNow=ctx.profile
		if not alive or ctx.busy or not profileNow or not profileNow.armory then return end
		if tag=="mine" and workspace:GetServerTimeNow()<profileNow.armory.nextMine then return end
		ctx.busy=true
		confirm=nil
		message(tag=="mine" and tr("Добыча…") or tr("Проверка…"),mist)
		if tag=="mine" and not stage.gallery.swing(kind,input) then ctx.busy=false message() return end
		local ok,reason,fresh=invoke("Armory",tag,profileNow.armory.revision,ctx.hero,ctx.slot,kind,choice)
		ctx.busy=false
		updateView(fresh)
		if not alive then return end
		if ok then
			if tag=="mine" then
				local grade=Data.Grades[reason.grade or 1]
				local text=tr("Руда  +")..(reason.ore+(reason.grade==1 and 1 or 0))
				if reason.grade and reason.grade>1 then text..="   ·   "..tr(grade.stone).."  +1" end
				if reason.metal then text..="  ·  "..tr(M.Ingredients[reason.metal].name).." +1" end
				if reason.broken then ctx.readyPick=false text..=tr("  ·  Кирка сломана") end
				message(text,Color3.fromHex(grade.tint))
			elseif tag=="smelt" then
				ctx.ingot=choice
				ctx.batch={}
				stage.gallery.pour(choice)
				message(tr("Слиток готов"))
			elseif tag=="repair" then
				ctx.readyPick=true
				message(tr("Кирка восстановлена"))
			else
				message(results[reason] or tr("Готово"))
				if tag=="forge" or tag=="prefix" or tag=="suffix" or tag=="fuse" then stage.strike() end
			end
		else
			if tag=="mine" then stage.gallery.cancel() end
			message((station=="Mining" and reason=="stale") and tr("Пласты обновились") or reasons[reason] or tr("Действие не выполнено. Попробуйте снова."),rgb(241,173,149))
			if not fresh and reason~="busy" then task.defer(reload) end
		end
		render()
	end
	local function hints()
		down.Visible=list.AbsoluteCanvasSize.Y>list.AbsoluteWindowSize.Y+list.CanvasPosition.Y+10
			and note.Text==""
	end
	local ui={pale=mist,white=white,gold=brass,action=action,switch=switch,stage=stage}
	function ui.decide(key,text,fn)
		if confirm==key then confirm=nil fn() return end
		confirm=key
		message(text)
		render()
	end
	function ui.pack(pack)
		if pack.id and pack.id>0 and table.find(ctx.profile.shop.packs,pack) then
			local ok=pcall(Market.PromptProductPurchase,Market,player,pack.id)
			if not ok then message(tr("Магазин временно недоступен")) end
		end
	end
	function ui.pass(id)
		if id and id>0 and not pcall(Market.PromptGamePassPurchase,Market,player,id) then message(tr("Магазин временно недоступен")) end
	end
	function ui.token(id)
		if id and id>0 and not pcall(Market.PromptProductPurchase,Market,player,id) then message(tr("Магазин временно недоступен")) end
	end
	function ui.refresh()
		message()
		confirm=nil
		render(true)
	end
	local function take(button)
		count+=1
		local item=pool[count]
		if item and item.button~=button then
			item.holder:Destroy()
			item=nil
		end
		if not item then
			item={button=button}
			if button then
				local b=Buttons.water(list," ",UDim2.fromOffset(48,44),UDim2.new(),function()
					if alive and not ctx.busy and item.fn then item.fn() end
				end,"quiet",true)
				b.TextWrapped=true
				b.TextSize=14
				b.ZIndex=29
				item.node=b
				item.holder=b.Parent
			else
				item.node=label(list,"Description")
				item.holder=item.node
			end
			pool[count]=item
		end
		item.holder.Visible=true
		return item
	end
	function ui.line(text,color,size,h)
		local row=take(false)
		local t=row.node
		t.Text=text
		t.TextColor3=color or mist
		t.Font=(size or 14)>=16 and Enum.Font.GothamBold or Enum.Font.GothamMedium
		t.TextSize=math.max(12,(size or 14)-(short and 1 or 0))
		t.Position=UDim2.fromOffset(8,y)
		t.Size=UDim2.new(1,-16,0,h or 26)
		y+=h or 26
	end
	function ui.gap(n) y+=n end
	function ui.buttons(...)
		local group={...}
		local carousel=group[1][1]=="PrevSmithHero"
		local span=math.floor(width/#group)
		local x=0
		local h=short and 44 or 48
		for i,spec in group do
			if carousel then span=i==2 and width-96 or 48 end
			local holder=take(true)
			local t=holder.node
			t.Name=spec[1]
			local isConfirm=confirm==t.Name
			t.Text=isConfirm and tr("ПОДТВЕРДИТЬ") or spec[2]
			t.TextSize=math.clamp(math.floor((span-12)*1.58/math.max(1,utf8.len(t.Text))),12,short and 13 or 15)
			t.TextColor3=isConfirm and brass or spec[4] and white or mist
			t.TextTransparency=(spec[3] or spec[4]) and 0 or .23
			t.Selectable=spec[3]~=nil
			t.Active=spec[3]~=nil
			holder.fn=spec[3]
			holder.holder.Position=UDim2.fromOffset(x+1,y)
			x+=span
			holder.holder.Size=UDim2.fromOffset(span-2,h)
			byKey[t.Name]=t
			local wash=holder.holder.LiquidBody.OnePieceLiquidBody:FindFirstChildOfClass("UIGradient")
			if wash and holder.tone~=spec[4] then
				holder.tone=spec[4]
				wash.Offset=Vector2.zero
				wash.Color=ColorSequence.new(spec[4] and rgb(255,230,199) or rgb(191,211,242),spec[4] and rgb(238,188,140) or rgb(129,166,208))
			end
		end
		y+=h+2
	end
	local function layout()
		local size=parent.AbsoluteSize
		local bottom=size.X<1.16*size.Y
		short=size.Y<550 or bottom
		width=math.max(180,math.floor(math.min(418,bottom and size.X-26 or math.max(286,size.X*.34))))
		local height=math.floor(bottom and size.Y*.54 or math.min(size.Y-30,655))
		body.Size=UDim2.fromOffset(width,height)
		body.AnchorPoint=bottom and Vector2.new(.5,1) or Vector2.new(1,.5)
		body.Position=bottom and UDim2.new(.5,0,1,-57) or UDim2.new(.974,0,.5,0)
		shade.Size=bottom and UDim2.new(1,0,0,height+162) or UDim2.new(0,width*1.58,1,0)
		shade.AnchorPoint=Vector2.one
		shade.Position=UDim2.fromScale(1,1)
		fade.Rotation=bottom and 90 or 0
		local top=short and 35 or 54
		caption.TextSize=short and 16 or 21
		caption.Position=UDim2.fromOffset(8,0)
		caption.Size=UDim2.new(.45,-4,0,top)
		purse.TextSize=short and 12 or 13
		purse.Position=UDim2.fromScale(.45,0)
		purse.Size=UDim2.new(.55,-8,0,top)
		local foot=short and 33 or 46
		list.Position=UDim2.fromOffset(0,top)
		list.Size=UDim2.new(1,0,1,-top-foot)
		note.Position=UDim2.new(0,4,1,-foot)
		note.Size=UDim2.new(1,-8,0,foot)
		note.TextSize=short and 12 or 14
		down.Position,down.Size=note.Position,note.Size
	end
	function render(reset)
		if not alive then return end
		local selected=Gui.SelectedObject
		local toRestore=selected and selected:IsDescendantOf(list) and selected.Name
		count,y=0,0
		table.clear(byKey)
		local p=ctx.profile
		local hasState=p and p.armory
		if hasState then
			purse.Text=p.coins..tr(" монет  ·  ")..(p.crystals or 0)..tr(" крист.")
			stage.gallery.configure(station,p.armory)
			stage.gallery.take(ctx.readyPick==true and M.remaining(p.armory)>0)
			caption.Text=Pages.draw(ui,ctx,station,page)
		else
			caption.Text=tr("Кузница")
			ui.line(tr("Загрузка запасов…"))
			ui.buttons({"Retry",tr("Повторить"),reload})
		end
		for i=count+1,#pool do
			local row=pool[i]
			row.holder.Visible=false
			row.node.Name="Unused"
			row.fn=nil
		end
		list.CanvasSize=UDim2.fromOffset(0,y+3)
		if reset or page~=oldPage then list.CanvasPosition=Vector2.zero end
		oldPage=page
		root:SetAttribute("Page",page)
		if toRestore then
			local focus=byKey[toRestore]
			if not focus or not focus.Selectable then
				for _,row in ipairs(pool) do
					if row.button and row.holder.Visible and row.node.Selectable then focus=row.node break end
				end
			end
			if focus then Gui.SelectedObject=focus end
		end
		hints()
	end
	local function connect(signal,fn)
		table.insert(links,signal:Connect(fn))
	end
	local function close()
		if not alive then return end
		alive=false
		stage.gallery.project=nil
		for _,c in links do c:Disconnect() end
		table.clear(links)
		root:Destroy()
	end
	connect(player:GetAttributeChangedSignal("ShopReceiptRevision"),reload)
	connect(player:GetAttributeChangedSignal("MinePassOwned"),reload)
	connect(parent:GetPropertyChangedSignal("AbsoluteSize"),function() layout() render() end)
	connect(parent.Destroying,close)
	connect(list:GetPropertyChangedSignal("CanvasPosition"),hints)
	connect(list:GetPropertyChangedSignal("AbsoluteCanvasSize"),hints)
	connect(note:GetPropertyChangedSignal("Text"),hints)
	if station=="Mining" then
		local rocks={}
		local nextUpdate=0
		local lastRefresh=0
		local refreshing=false
		connect(Run.Heartbeat,function()
			local now=workspace:GetServerTimeNow()
			if nextUpdate>now or not alive then return end
			nextUpdate=now+.25
			local mine=ctx.profile and ctx.profile.armory and ctx.profile.armory.mine
			if not mine then return end
			local left=math.max(0,math.ceil(mine.endsAt-now))
			if page=="mine" then
				caption.Text=(mine.zone=="vip" and "VIP" or tr("Шахта"))..string.format("  %02d:%02d",math.floor(left/60),left%60)
			end
			if left==0 and not ctx.busy and not refreshing and now-lastRefresh>2 then
				lastRefresh=now
				refreshing=true
				reload()
				refreshing=false
			end
		end)
		for i=1,M.LodeCount do
			local b=Instance.new("TextButton")
			b.Name="Vein"..i
			b.Text=""
			b.BackgroundTransparency=1
			b.AnchorPoint=Vector2.one*.5
			b.ZIndex=24
			b.Visible=false
			b.Parent=root
			local title=label(b,"Seam")
			title.TextXAlignment=Enum.TextXAlignment.Center
			title.TextStrokeTransparency=.18
			title.Font=Enum.Font.GothamBold
			title.Position=UDim2.new(-.07,0,1,-2)
			title.Size=UDim2.new(1.14,0,0,32)
			local trace=panel(b,"Interval")
			trace.BackgroundTransparency=.24
			trace.AnchorPoint=Vector2.new(.5,0)
			trace.Position=UDim2.new(.5,0,1,29)
			connect(b.Activated,function(input)
				if not alive or page~="mine" or ctx.busy then return end
				local _,_,_,spent=M.rock(ctx.profile.armory,i)
				if spent then message(tr("Жила исчерпана")) return end
				ctx.vein=i
				ctx.oddsId=nil
				if M.remaining(ctx.profile.armory)==0 then message(tr("Кирка сломана")) return end
				if not ctx.readyPick then ctx.readyPick=true render() message(tr("Кирка в руках")) return end
				action("mine",i,nil,input)
			end)
			rocks[i]={b,title,trace}
		end
		stage.gallery.project=function(i,p,h)
			local b,title,trace=table.unpack(rocks[i])
			local a=ctx.profile.armory
			local vein,cuts,_,spent=M.rock(a,i)
			b.Visible=page=="mine"
			b.Size=UDim2.fromOffset(h,h)
			b.Position=UDim2.fromOffset(p.X-root.AbsolutePosition.X,p.Y-root.AbsolutePosition.Y)
			local compact=h<119
			local text=spent and tr("Исчерпана") or tr(vein.name).."  "..cuts.."/"..vein.hits
			if compact then text=spent and "✓" or cuts.." / "..vein.hits end
			title.Text=text
			title.TextSize=compact and 12 or math.clamp(math.floor(h*.112),11,15)
			local y0=math.min(p.Y+h*.5,root.AbsoluteSize.Y-104)
			if compact or root.AbsoluteSize.X<1.16*root.AbsoluteSize.Y then
				y0=math.min(p.Y+h*.28,root.AbsoluteSize.Y-98)
				if root.AbsoluteSize.X<1.16*root.AbsoluteSize.Y then
					y0=math.min(y0,body.AbsolutePosition.Y-33)
				end
			end
			title.Position=UDim2.new(-.07,0,.5,math.round(y0-p.Y))
			trace.Position=UDim2.new(.5,0,.5,math.round(y0-p.Y)+28)
			title.TextColor3=spent and mist or Color3.fromHex(vein.tone)
			trace.BackgroundColor3=title.TextColor3
			trace.Visible=not spent and ctx.readyPick==true and M.remaining(a)>0
			trace.Size=UDim2.new(.78*math.clamp(1-(a.nextMine-workspace:GetServerTimeNow())/M.StrikePeriod,0,1),0,0,2)
		end
	end
	layout()
	render(true)
	task.spawn(reload)
	return {close=close,back=function()
		if ctx.busy then return true end
		if confirm then confirm=nil message() render() return true end
		local base=station=="Mining" and "mine" or station=="Smelting" and "smelt" or "forge"
		if page~=base then switch(nil,base) return true end
		return false
	end}
end
return Bench
