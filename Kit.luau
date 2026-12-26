-- Shared module. Each plugin embeds its own copy.
return function(plugin, title, widgetId)
	local selection = game:GetService("Selection")
	local history = game:GetService("ChangeHistoryService")
	local tween = game:GetService("TweenService")
	local studio = settings().Studio
	local id = "Workbench_" .. title:gsub(" ", "")
	local icons = {
		["Smart Renamer"] = "rbxassetid://116129589540076",
		["Asset Tracker"] = "rbxassetid://119152095855641",
		["Map Doctor"] = "rbxassetid://85474362362110",
		["Instance Counter"] = "rbxassetid://113793855830091",
		["Quick Favorites"] = "rbxassetid://100512901244247",
	}
	local toggle = plugin:CreateToolbar(title):CreateButton(widgetId and "UIChecker" or id, "Open " .. title, widgetId and "rbxasset://textures/StudioSharedUI/Search.png" or icons[title] or "", title)
	toggle.ClickableWhenViewportHidden = true
	local dock = plugin:CreateDockWidgetPluginGuiAsync(widgetId or id .. "_1",
		DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right,false,false,380,560,280,240))
	dock.Title, dock.Name = title, widgetId and "CheckerPanel" or id
	local ui = {dock=dock, selection=selection}
	local connections, paints, active = {}, {}, {}
	local serial, order, recording = 0, 0, nil
	local function listen(signal, fn)
		local c = signal:Connect(fn)
		table.insert(connections,c)
		return c
	end
	ui.listen = listen
	local function new(kind,parent,props)
		local node = Instance.new(kind)
		for key,value in props do node[key]=value end
		node.Parent=parent
		return node
	end
	local function round(node)
		new("UICorner",node,{CornerRadius=UDim.new(0,5)})
	end
	local palette
	local function theme()
		local bg = studio.Theme:GetColor(Enum.StudioStyleGuideColor.MainBackground)
		local ink = studio.Theme:GetColor(Enum.StudioStyleGuideColor.MainText)
		local dark = bg.R < .5
		palette = {bg=bg, ink=ink, muted=bg:Lerp(ink,.72), field=bg:Lerp(ink,.074),
			line=bg:Lerp(ink,.16), accent=Color3.fromHex(dark and "2364CD" or "125CCE"),
			link=Color3.fromHex(dark and "80BEFF" or "0956AA"),
			warn=Color3.fromHex(dark and "F5BE67" or "864900"), good=Color3.fromHex(dark and "63DBAD" or "006749"),
			bad=Color3.fromHex(dark and "FF998B" or "AD3020")}
		for node,paint in paints do paint() end
	end
	theme()
	local function paint(node,fn)
		paints[node]=fn
		node.Destroying:Connect(function() paints[node]=nil active[node]=nil end)
		fn()
	end
	local root = new("ScrollingFrame",dock,{Name="Panel",Size=UDim2.fromScale(1,1),
		BorderSizePixel=0,ScrollBarThickness=5,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,
		ScrollingDirection=Enum.ScrollingDirection.Y})
	paint(root,function() root.BackgroundColor3=palette.bg root.ScrollBarImageColor3=palette.muted end)
	local pad=UDim.new(0,12)
	new("UIPadding",root,{PaddingLeft=pad,PaddingRight=pad,PaddingTop=pad,PaddingBottom=pad})
	local function stack(parent,horizontal)
		new("UIListLayout",parent,{Padding=UDim.new(0,8),SortOrder=Enum.SortOrder.LayoutOrder,
			FillDirection=horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical})
	end
	stack(root,false)
	local function size(fraction,height)
		return UDim2.new(fraction,-8*(1-fraction),0,height)
	end
	local function element(kind,parent,width,height)
		order+=1
		return new(kind,parent or root,{Name=kind,BackgroundTransparency=1,BorderSizePixel=0,
			LayoutOrder=order,Size=size(width or 1,height or 32)})
	end
	function ui.row(parent,height)
		local row=element("Frame",parent,1,height)
		stack(row,true)
		return row
	end
	local tip=new("TextLabel",dock,{Name="FullText",Visible=false,TextWrapped=true,TextSize=14,
		Font=Enum.Font.BuilderSans,Size=UDim2.new(1,-24,0,48),Position=UDim2.fromOffset(12,8),ZIndex=20,
		TextTruncate=Enum.TextTruncate.AtEnd,BorderSizePixel=0})
	round(tip)
	paint(tip,function() tip.TextColor3=palette.bg tip.BackgroundColor3=palette.ink end)
	local hovered
	local function typography(node,value)
		node.Name=#value>0 and #value<=60 and value or node.ClassName
		if not node:IsA("TextBox") then
			node.MouseEnter:Connect(function()
				tip.Visible=false hovered=node
				task.delay(.45,function()
					if hovered==node and node.Parent and not node.TextFits then
						tip.Text=node.Text tip.Visible=true
						tip.Position=node.AbsolutePosition.Y<70 and UDim2.new(0,12,1,-56) or UDim2.fromOffset(12,8)
					end
				end)
			end)
			local function hide() if hovered==node then hovered=nil tip.Visible=false end end
			node.MouseLeave:Connect(hide) node.Destroying:Connect(hide)
		end
		node.Text=value
		node.Font=Enum.Font.BuilderSans
		node.TextSize=14
		node.TextTruncate=Enum.TextTruncate.AtEnd
		node.TextXAlignment=Enum.TextXAlignment.Left
	end
	function ui.label(parent,value,width,tone,height)
		local n=element("TextLabel",parent,width,height or 20)
		typography(n,value)
		paint(n,function() n.TextColor3=palette[n:GetAttribute("Tone") or tone or "ink"] end)
		return n
	end
	function ui.tone(n,tone) n:SetAttribute("Tone",tone) paints[n]() end
	function ui.input(parent,hint,value,width)
		local n=element("TextBox",parent,width)
		typography(n,value or "")
		n.Name=hint n.PlaceholderText=hint n.ClearTextOnFocus=false n.BackgroundTransparency=0
		new("UIPadding",n,{PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8)})
		round(n)
		local stroke=new("UIStroke",n,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
		local function refresh()
			n.BackgroundColor3=palette.field n.TextColor3=palette.ink n.PlaceholderColor3=palette.muted
			stroke.Color=n:IsFocused() and palette.link or palette.line
			stroke.Thickness=n:IsFocused() and 2 or 1
		end
		paint(n,refresh)
		n.Focused:Connect(refresh) n.FocusLost:Connect(refresh)
		return n
	end
	function ui.button(parent,value,fn,width,primary)
		local n=element("TextButton",parent,width)
		typography(n,value)
		n.TextXAlignment=Enum.TextXAlignment.Center n.AutoButtonColor=false n.BackgroundTransparency=0
		n.Font=Enum.Font.BuilderSansMedium
		round(n)
		local hover,down=false,false
		local function refresh(animate)
			local enabled=n.Interactable
			local chosen=enabled and (primary or n:GetAttribute("Chosen"))
			local flat=n:GetAttribute("Flat")
			local bg=chosen and palette.accent or flat and palette.bg or palette.field
			local fg=chosen and Color3.new(1,1,1) or palette[n:GetAttribute("Tone") or "ink"]
			if enabled then bg=bg:Lerp(fg,down and .22 or hover and .1 or 0)
			else fg=palette.muted bg=palette.bg end
			n.TextColor3=fg
			if active[n] then active[n]:Cancel() end
			if animate then
				active[n]=tween:Create(n,TweenInfo.new(.09),{BackgroundColor3=bg})
				active[n]:Play()
			else n.BackgroundColor3=bg end
		end
		paint(n,refresh)
		n.MouseEnter:Connect(function() hover=true refresh(true) end)
		n.MouseLeave:Connect(function() hover=false down=false refresh(true) end)
		n.MouseButton1Down:Connect(function() down=true refresh(true) end)
		n.MouseButton1Up:Connect(function() down=false refresh(true) end)
		n:GetPropertyChangedSignal("Interactable"):Connect(function() refresh() end)
		for _,key in {"Chosen","Tone","Flat"} do n:GetAttributeChangedSignal(key):Connect(function() refresh() end) end
		n.Activated:Connect(function()
			if not n.Interactable then return end
			if ui.editing and n.Text~="Cancel" then return end
			local ok,err=pcall(fn)
			if not ok then ui.close() ui.status(tostring(err),"bad") end
		end)
		return n
	end
	function ui.flat(b,tone,left)
		b:SetAttribute("Flat",true)
		b:SetAttribute("Tone",tone or "ink")
		if left then b.TextXAlignment=Enum.TextXAlignment.Left end
		paints[b]()
		return b
	end
	function ui.group(parent,text,fn)
		local b=ui.flat(ui.button(parent,text,fn),"link",true)
		b.Font=Enum.Font.BuilderSansBold b.TextSize=13
		b.Size=UDim2.new(1,0,0,26)
		return b
	end
	function ui.tabs(names,fn)
		local row,buttons=ui.row(),{}
		for i,name in names do
			buttons[i]=ui.button(row,name,function()
				for k,b in buttons do b:SetAttribute("Chosen",k==i) end
				fn(name)
			end,1/#names)
		end
		buttons[1]:SetAttribute("Chosen",true)
	end
	-- The dock already names the tool. Keep status in a slim footer.
	local banner=new("Frame",dock,{Name="Header",Size=UDim2.new(1,0,0,32),Position=UDim2.new(0,0,1,-32),BorderSizePixel=0})
	local rule=new("Frame",banner,{BorderSizePixel=0,Size=UDim2.new(1,0,0,1)})
	paint(banner,function() banner.BackgroundColor3=palette.bg rule.BackgroundColor3=palette.line end)
	local status=ui.label(banner,"Ready",1,"muted",32)
	status.Position=UDim2.fromOffset(12,0) status.TextSize=13
	local cancel=ui.flat(ui.button(banner,"Cancel",function() ui.cancel() end),"link")
	cancel.Visible=false cancel.Size=UDim2.fromOffset(68,28) cancel.Position=UDim2.new(1,-76,0,2)
	local function resizeHeader()
		local h=dock.AbsoluteSize.Y<145 and 26 or 32
		banner.Position=UDim2.new(0,0,1,-h) banner.Size=UDim2.new(1,0,0,h)
		status.Size=UDim2.new(1,cancel.Visible and -92 or -24,0,h)
		root.Size=UDim2.new(1,0,1,-h)
	end
	listen(dock:GetPropertyChangedSignal("AbsoluteSize"),resizeHeader)
	listen(cancel:GetPropertyChangedSignal("Visible"),resizeHeader)
	resizeHeader()
	function ui.status(message,tone)
		status.Text=message status:SetAttribute("Tone",tone or "muted") paints[status]()
	end
	function ui.cancel()
		serial+=1
		if cancel.Visible then ui.status("Cancelled • run again to refresh") end
		cancel.Visible=false
	end
	function ui.run(label,work,delay)
		ui.cancel()
		local token=serial
		cancel.Visible=true ui.status(label.."…")
		task.delay(delay or 0,function()
			if token~=serial then return end
			local last=os.clock()
			local function check(progress)
				if token~=serial then error("Cancelled",0) end
				if os.clock()-last>.005 then
					ui.status(label.." • "..tostring(progress))
					task.wait()
					if token~=serial then error("Cancelled",0) end
					last=os.clock()
				end
			end
			local ok,err=pcall(work,check)
			if token~=serial then return end
			cancel.Visible=false
			if not ok then ui.close() ui.status(tostring(err),"bad") end
		end)
	end
	function ui.change(label,fn)
		assert(not recording,"Edit already running")
		recording=assert(history:TryBeginRecording(id,label),"Studio is busy • retry")
		ui.editing=true
		local ok,err=pcall(fn)
		ui.editing=false
		if recording then
			history:FinishRecording(recording,ok and Enum.FinishRecordingOperation.Commit or Enum.FinishRecordingOperation.Cancel)
			recording=nil
		end
		if not ok then error(err,0) end
	end
	function ui.select(items)
		local function selectChecked(check)
			for i,obj in items do
				if check then check(i) end
				assert(obj:IsDescendantOf(game),"Object missing • refresh")
			end
			selection:Set(items)
			ui.status("Selected "..#items,"good")
		end
		if #items>512 then ui.run("Selecting",selectChecked) else selectChecked() end
	end
	-- Explicit stack keeps traversal incremental, including deep trees.
	function ui.walk(roots,visit,check)
		local pending=table.clone(roots)
		local count=0
		while #pending>0 do
			local obj=table.remove(pending)
			count+=1 check(count)
			if visit(obj,count)~=false then
				for _,child in obj:GetChildren() do
					table.insert(pending,child) check(count)
				end
			end
		end
		return count
	end
	-- One overlay for confirmation, menus, detail views and copyable text.
	local overlay=new("ScrollingFrame",dock,{Name="Details",Visible=false,Size=UDim2.fromScale(1,1),
		BorderSizePixel=0,ScrollBarThickness=5,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
	new("UIPadding",overlay,{PaddingLeft=pad,PaddingRight=pad,PaddingTop=pad,PaddingBottom=pad})
	stack(overlay,false)
	paint(overlay,function() overlay.BackgroundColor3=palette.bg end)
	function ui.close()
		overlay.Visible=false root.Visible=true banner.Visible=true
		for _,c in overlay:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
	end
	function ui.wrap(parent,s,tone)
		local n=ui.label(parent,s,1,tone or "muted",0)
		n.TextWrapped=true n.TextTruncate=Enum.TextTruncate.None n.AutomaticSize=Enum.AutomaticSize.Y
		return n
	end
	function ui.sheet(title)
		ui.close()
		root.Visible=false banner.Visible=false overlay.Visible=true overlay.CanvasPosition=Vector2.zero
		local h=ui.row(overlay)
		local t=ui.label(h,title,.72,"ink",32)
		t.Font=Enum.Font.BuilderSansBold t.TextSize=17
		ui.button(h,"Back",ui.close,.28)
		return overlay
	end
	function ui.confirm(label,detail,fn)
		if ui.editing then return end
		local box=ui.sheet("Review changes")
		ui.wrap(box,detail,"ink")
		ui.button(box,label,function()
			ui.close()
			fn()
		end,1,true)
		ui.button(box,"Cancel",ui.close)
	end
	function ui.copy(title,s)
		local box=ui.sheet(title)
		ui.wrap(box,"Press Ctrl+C or ⌘C to copy the selected text.")
		local field=ui.input(box,"Copy text",s)
		field.MultiLine=true field.TextTruncate=Enum.TextTruncate.None
		field.TextWrapped=true field.AutomaticSize=Enum.AutomaticSize.Y
		field.TextYAlignment=Enum.TextYAlignment.Top
		task.defer(function()
			if field.Parent then field:CaptureFocus() field.CursorPosition=#s+1 field.SelectionStart=1 end
		end)
	end
	function ui.section(title,bar,width)
		local panel
		local button=ui.group(bar,"›   "..title,function()
			panel.Visible=not panel.Visible
		end)
		if bar then
			button.Size=size(width or .29,32)
			button.TextXAlignment=Enum.TextXAlignment.Center
		end
		panel=element("Frame",nil,1,0)
		panel.AutomaticSize=Enum.AutomaticSize.Y panel.Visible=false stack(panel,false)
		panel:GetPropertyChangedSignal("Visible"):Connect(function()
			button.Text=(panel.Visible and "−   " or "›   ")..title
		end)
		return panel,button
	end
	function ui.cycle(parent,options,fn,width)
		local index,b=1,nil
		b=ui.button(parent,options[1].."  ›",function()
			local box=ui.sheet("Choose an option")
			for i,value in options do
				local choice=ui.button(box,value,function()
					ui.close() index=i b.Text=value.."  ›" fn(value)
				end)
				choice:SetAttribute("Chosen",i==index)
			end
		end,width)
		return b
	end
	function ui.search(hint,label)
		local row=ui.row()
		local query=ui.input(row,hint,"",.71)
		local panel=ui.section(label or "Options",row,.29)
		return query,panel
	end
	function ui.pref(key,default)
		local ok,v=pcall(plugin.GetSetting,plugin,id..key)
		if ok and typeof(v)==typeof(default) then return v end
		return default
	end
	function ui.save(key,v)
		plugin:SetSetting(id..key,v)
	end
	function ui.csv(value)
		local s=tostring(value)
		if s:match("^%s*[=+@%-]") then s="'"..s end
		return '"'..s:gsub('"','""')..'"'
	end
	function ui.export(rows,header,line)
		ui.run("Preparing CSV",function(check)
			assert(#rows>0,"No rows to export")
			local pages,out,bytes={},{header},#header
			for i,v in rows do
				check(i)
				local entry=line(v)
				if bytes+#entry>60000 and #out>1 then
					table.insert(pages,table.concat(out,"\n")) out={header} bytes=#header
				end
				table.insert(out,entry) bytes+=#entry+1
			end
			table.insert(pages,table.concat(out,"\n"))
			local function page(i)
				ui.copy("CSV  "..i.." / "..#pages,pages[i])
				if #pages>1 then
					local nav=ui.row(overlay) nav.LayoutOrder=-1
					ui.button(nav,"Previous",function() page(i-1) end,.5).Interactable=i>1
					ui.button(nav,"Next",function() page(i+1) end,.5).Interactable=i<#pages
				end
			end
			ui.status(#rows.." rows ready","good") page(1)
		end)
	end
	function ui.roots(scope,check)
		if scope=="Selection" then
			local items=selection:Get()
			local seen,roots={},{}
			for i,v in items do if check then check(i) end seen[v]=true end
			for i,v in items do
				if check then check(i) end
				local p=v.Parent
				while p and not seen[p] do p=p.Parent end
				if not p then table.insert(roots,v) end
			end
			assert(#roots>0,"Select objects first")
			return roots
		end
		if scope=="Workspace" then return {workspace} end
		local roots={}
		for _,name in {"Workspace","ReplicatedStorage","ReplicatedFirst","Lighting","SoundService","StarterGui",
			"StarterPack","StarterPlayer","ServerStorage","ServerScriptService","MaterialService","Teams",
			"TextChatService","Players","LocalizationService","TestService","StylingService","InsertService",
			"SocialService","AvatarEditorService","JointsService","GeometryService","Chat"} do
			local service=game:FindFirstChildOfClass(name)
			if service then table.insert(roots,service) end
		end
		return roots
	end
	-- Stable, cancellable bottom-up merge sort.
	function ui.sort(rows,before,check)
		local width,temp=1,table.create(#rows)
		while width<#rows do
			for start=1,#rows,width*2 do
				local mid=math.min(start+width,#rows+1)
				local stop=math.min(start+width*2,#rows+1)
				local a,b=start,mid
				for i=start,stop-1 do
					check(i)
					if b>=stop or (a<mid and not before(rows[b],rows[a])) then
						temp[i]=rows[a] a+=1
					else temp[i]=rows[b] b+=1 end
				end
			end
			rows,temp=temp,rows width*=2
		end
		return rows
	end
	function ui.bar(parent,amount)
		local track=element("Frame",parent,1,4)
		local fill=element("Frame",track,1,4)
		track.BackgroundTransparency=0 fill.BackgroundTransparency=0
		fill.Size=UDim2.fromScale(math.clamp(amount,0,1),1)
		round(track) round(fill)
		paint(track,function() track.BackgroundColor3=palette.field fill.BackgroundColor3=palette.link end)
		return fill
	end
	-- Reuse a bounded set of row containers. Renderers may return an update callback.
	function ui.list(render,empty)
		local nav=ui.row()
		local rows=element("Frame",nil,1,0)
		rows.AutomaticSize=Enum.AutomaticSize.Y stack(rows,false)
		local blank=ui.wrap(rows,empty)
		local slots,data,page={}, {},1
		local draw
		local prev=ui.button(nav,"‹",function() draw(page-1) end,.18)
		local info=ui.label(nav,"",.64,"muted",32)
		info.TextXAlignment=Enum.TextXAlignment.Center
		local nextButton=ui.button(nav,"›",function() draw(page+1) end,.18)
		local limit=20
		function draw(p)
			local pages=math.max(1,math.ceil(#data/limit))
			page=math.clamp(p,1,pages)
			nav.Visible=pages>1 blank.Visible=#data==0
			info.Text=string.format("%d rows   ·   %d / %d",#data,page,pages)
			prev.Interactable=page>1 nextButton.Interactable=page<pages
			for j=1,limit do
				local i=(page-1)*limit+j
				local slot=slots[j]
				if data[i] and not slot then
					local box=element("Frame",rows,1,0)
					box.AutomaticSize=Enum.AutomaticSize.Y stack(box,false)
					box.UIListLayout.Padding=UDim.new(0,2)
					slot={box=box} slots[j]=slot
				end
				if slot then
					slot.box.Visible=data[i]~=nil
					if slot.update and data[i] then slot.update(data[i],i)
					else
						for _,v in slot.box:GetChildren() do if v:IsA("GuiObject") then v:Destroy() end end
						if data[i] then slot.update=render(slot.box,data[i],i) end
					end
				end
			end
		end
		draw(1)
		return function(items,keep,message)
			data=items blank.Text=message or empty draw(keep and page or 1)
		end
	end
	listen(studio.ThemeChanged,theme)
	listen(toggle.Click,function() dock.Enabled=not dock.Enabled end)
	listen(dock:GetPropertyChangedSignal("Enabled"),function()
		toggle:SetActive(dock.Enabled)
		if not dock.Enabled then hovered=nil ui.close() tip.Visible=false ui.cancel() elseif ui.open then ui.open() end
	end)
	toggle:SetActive(dock.Enabled)
	listen(plugin.Unloading,function()
		ui.cancel()
		if recording then history:FinishRecording(recording,Enum.FinishRecordingOperation.Cancel) recording=nil end
		for _,c in connections do c:Disconnect() end
		tip:Destroy() overlay:Destroy() banner:Destroy()
		root:Destroy()
	end)
	return ui
end
