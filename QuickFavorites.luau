local ui = require(script.Parent.Kit)(plugin,"Quick Favorites")
local storage=game:GetService("ServerStorage")
local owner=game:GetService("StudioService"):GetUserId()
local key="WorkbenchFavorites_"..owner
local marker="WorkbenchFavoriteSchema"
local function registry(parent,check)
	local found
	for i,child in parent:GetChildren() do
		check(i)
		if child:GetAttribute(marker)==key then
			assert(not found and child:IsA("Folder"),"Ambiguous bookmark folders in ServerStorage")
			found=child
		end
	end
	return found
end
local function read(folder,check)
	local result,dirty={},false
	if not folder then return result,false end
	local indices={}
	for i,link in folder:GetChildren() do
		check(i)
		if link:IsA("ObjectValue") and link:GetAttribute(marker)==key then
			indices[link]=i table.insert(result,link)
		end
	end
	local function order(link)
		local x=link:GetAttribute("Order")
		return typeof(x)=="number" and x>0 and x%1==0 and x or math.huge
	end
	result=ui.sort(result,function(a,b)
		local x,y=order(a),order(b)
		if x==y then return indices[a]<indices[b] end
		return x<y
	end,check)
	for i,link in result do check(i) if order(link)~=i then dirty=true end end
	return result,dirty
end
local function target(link)
	local obj=link.Value
	if obj and obj:IsDescendantOf(game) then return obj end
end
local function valid(obj,folder,root)
	if not obj or obj==root or not obj:IsDescendantOf(root) then return false end
	if folder and (obj==folder or obj:IsDescendantOf(folder)) then return false end
	local current=obj
	while current and current.Parent~=root do
		if not current.Archivable then return false end
		current=current.Parent
	end
	return current and table.find({"Workspace","ServerStorage","ServerScriptService","ReplicatedStorage",
		"ReplicatedFirst","StarterGui","StarterPlayer","StarterPack","Teams","Lighting","SoundService",
		"MaterialService","TextChatService","LocalizationService","TestService"},current.ClassName)~=nil
end
local function linkObject(folder,obj,index)
	local link=Instance.new("ObjectValue")
	link.Name=obj.Name
	link:SetAttribute(marker,key)
	link:SetAttribute("Order",index)
	link.Value=obj
	link.Parent=folder
	return link
end
local refresh,show,render,menu
local folder,entries,dirty=nil,{},false
local recent,collapsed,rows={},{},{}
local neighbors={}
local function group(link)
	local groupName=link:GetAttribute("FavoriteGroup")
	return type(groupName)=="string" and groupName~="" and groupName or "Favorites"
end
local function title(link)
	local alias=link:GetAttribute("FavoriteAlias")
	return type(alias)=="string" and alias~="" and alias or (target(link) or link).Name
end
local function current(link)
	return folder and folder.Parent==storage and folder:GetAttribute(marker)==key and link.Parent==folder and link:GetAttribute(marker)==key
end
local function mutate(label,message,operation,repair)
	ui.confirm(label,message,function()
		ui.run(label,function(check)
			local f=registry(storage,check)
			local list,broken=read(f,check)
			assert(f==folder and #list==#entries,"Bookmarks changed • refresh")
			for i,v in list do check(i) assert(v==entries[i],"Order changed • refresh") end
			assert(not broken or repair,"Repair bookmark order first")
			ui.change(label,function() operation(f,list,check) end)
			refresh(label.." ✓")
		end)
	end)
end
local function add()
	local items=ui.selection:Get()
	assert(#items>0,"Select one or more objects first")
	mutate("Add bookmarks","Save links for "..#items.." selected object(s) in ServerStorage. Existing links are skipped.",function(f,list,check)
		local seen={}
		for i,link in list do check(i) if link.Value then seen[link.Value]=true end end
		for i,obj in items do
			check(i)
			assert(valid(obj,f,game),"Unsupported object • "..obj.Name)
			if seen[obj] then continue end
			if not f then
				f=Instance.new("Folder") f.Name=key f:SetAttribute(marker,key) f.Parent=storage
			end
			table.insert(list,linkObject(f,obj,#list+1)) seen[obj]=true
		end
	end)
end
local function reindex(list,check)
	for i,link in list do
		check(i)
		if link:GetAttribute("Order")~=i then link:SetAttribute("Order",i) end
	end
end
local function move(link,other)
	if not other or other==link then return end
	mutate("Move bookmark","Move "..title(link).." to the position of "..title(other).." in "..group(other).."?",function(f,list,check)
		local a,b=assert(table.find(list,link)),assert(table.find(list,other))
		local dest=group(other)
		table.remove(list,a) table.insert(list,b,link)
		link:SetAttribute("FavoriteGroup",dest)
		reindex(list,check)
	end)
end
function menu(link)
	assert(current(link),"Bookmark changed • refresh")
	local box=ui.sheet("Bookmark options")
	local obj=target(link)
	ui.wrap(box,obj and obj:GetFullName() or "Missing • "..link.Name,"ink")
	local alias=ui.input(box,"Display name only",link:GetAttribute("FavoriteAlias") or "")
	local category=ui.input(box,"Group name",group(link))
	ui.button(box,"Save alias & group",function()
		local a,g=alias.Text,category.Text
		assert(#a<=80 and #g<=48,"Use a shorter alias or group")
		mutate("Save bookmark","Update the display name and group of "..title(link)..". The target keeps its name.",function()
			link:SetAttribute("FavoriteAlias",a)
			link:SetAttribute("FavoriteGroup",g)
		end)
	end,1,true)
	local line=ui.row(box)
	for _,step in {-1,1} do
		local other=neighbors[link] and neighbors[link][step]
		ui.button(line,step<0 and "Move up" or "Move down",function() move(link,other) end,.5).Interactable=other~=nil
	end
	if not obj then
		ui.button(box,"Relink to selection",function()
			local selected=ui.selection:Get()
			assert(#selected==1 and valid(selected[1],folder,game),"Select one saved object first")
			local replacement=selected[1]
			mutate("Relink bookmark",link.Name.." → "..replacement:GetFullName(),function(f,list,check)
				assert(not target(link) and valid(replacement,f,game),"Selection or target changed")
				for i,v in list do check(i) assert(v.Value~=replacement,"Already bookmarked") end
				link.Value=replacement link.Name=replacement.Name
			end)
		end)
	end
	ui.button(box,"Remove bookmark",function()
		mutate("Remove bookmark","Remove the link to "..title(link).."? The target stays in the place.",function(f,list,check)
			table.remove(list,assert(table.find(list,link)))
			link.Parent=nil reindex(list,check)
		end)
	end)
end
local top=ui.row()
ui.button(top,"+ Bookmark selection",add,.68,true)
ui.button(top,"Refresh",function() refresh() end,.32)
local search,opts=ui.search("Search bookmarks","Options")
local track=ui.pref("Recent",false)
local recentButton
local function recentText() return track and "Recent selections  ·  On" or "Recent selections  ·  Off" end
recentButton=ui.button(opts,recentText(),function()
	track=not track recentButton.Text=recentText()
	ui.save("Recent",track) recent={} render()
end)
ui.wrap(opts,"Links are saved in ServerStorage with the place. Drag the grip to reorder or use the options menu.")
local repair=ui.button(opts,"Repair order",function()
	mutate("Repair order","Renumber the displayed bookmark links in ServerStorage without changing their targets.",function(_,list,check) reindex(list,check) end,true)
end)
repair.Visible=false
local dragging=nil
local function drop(other)
	local from=dragging dragging=nil
	if from then
		ui.status("Ready")
		if other and current(from) and current(other) then move(from,other) end
	end
end
show=ui.list(function(parent,v)
	if v.header then
		ui.group(parent,(collapsed[v.header] and "+  " or "−  ")..v.header.."  ·  "..#v.links,function()
			collapsed[v.header]=not collapsed[v.header] render(true)
		end)
		return
	elseif v.recent then
		ui.button(parent,v.recent:GetFullName(),function() ui.select({v.recent}) end)
		return
	end
	local link=v.link
	local obj=target(link)
	local line=ui.row(parent)
	local grip=ui.button(line,"≡",function() end,.15)
	local pick=ui.button(line,title(link),function()
		assert(current(link) and obj and target(link)==obj,"Bookmark changed • refresh")
		ui.select({obj})
	end,.68)
	local options=ui.button(line,"•••",function() menu(link) end,.17)
	ui.flat(grip,"muted") ui.flat(pick,"ink",true) ui.flat(options,"link")
	local path=ui.label(parent,"",1,"muted",18)
	path.TextSize=13
	local function update()
		if not line.Parent then return end
		local alive=obj~=nil and target(link)==obj and current(link)
		pick.Interactable=alive
		pick.Text=alive and title(link) or "Missing · "..link.Name
		path.Text=alive and obj:GetFullName() or "Unavailable • open options to relink"
		ui.tone(path,alive and "muted" or "bad")
	end
	update()
	local connections={}
	for _,b in {grip,pick,options} do
		b.MouseButton1Up:Connect(function() if dragging then drop(link) end end)
	end
	grip.MouseButton1Down:Connect(function()
		dragging=link ui.status("Release over another bookmark to move")
	end)
	rows[line]=link
	if obj then
		table.insert(connections,obj.AncestryChanged:Connect(update))
		table.insert(connections,obj:GetPropertyChangedSignal("Name"):Connect(update))
	end
	table.insert(connections,link.Changed:Connect(update))
	line.Destroying:Connect(function()
		rows[line]=nil
		for _,c in connections do c:Disconnect() end
	end)
end,"Select objects, then bookmark them")
ui.listen(ui.dock.Panel.InputEnded,function(input)
	if not dragging or input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
	local p=ui.dock:GetRelativeMousePosition()
	for r,link in rows do
		local a,b=r.AbsolutePosition,r.AbsoluteSize
		if p.X>=a.X and p.X<=a.X+b.X and p.Y>=a.Y and p.Y<=a.Y+b.Y then drop(link) return end
	end
	drop(nil)
end)
function render(keep,message)
	if not ui.dock.Enabled then return end
	ui.run("Filtering",function(check)
		local groups,byName,out={},{},{}
		local q=search.Text:lower()
		local missing=0
		for i,link in entries do
			check(i)
			local obj=target(link)
			if not obj then missing+=1 end
			local k=group(link)
			local text=title(link).." "..k.." "..(obj and obj.ClassName.." "..obj:GetFullName() or link.Name)
			if not text:lower():find(q,1,true) then continue end
			if not byName[k] then byName[k]={header=k,links={}} table.insert(groups,byName[k]) end
			table.insert(byName[k].links,link)
		end
		for i,g in groups do
			check(i) table.insert(out,g)
			if not collapsed[g.header] then for j,link in g.links do check(j) table.insert(out,{link=link}) end end
		end
		if track and #recent>0 and q=="" then
			table.insert(out,{header="Recently selected",links=recent})
			if not collapsed["Recently selected"] then
				for _,obj in recent do if obj:IsDescendantOf(game) then table.insert(out,{recent=obj}) end end
			end
		end
		dragging=nil show(out,keep,#entries==0 and "Bookmark your first selection" or "No matching bookmarks")
		repair.Visible=dirty
		ui.status(dirty and "Repair order in Options" or message or #entries..(#entries==1 and " bookmark · " or " bookmarks · ")..missing.." missing",dirty and "bad" or "good")
	end,.1)
end
function refresh(message)
	if not ui.dock.Enabled then return end
	ui.run("Loading bookmarks",function(check)
		local f=registry(storage,check)
		local list,broken=read(f,check)
		local previous,adjacent={},{}
		for i,link in list do
			check(i)
			local name=group(link)
			local last=previous[name]
			adjacent[link]={[-1]=last}
			if last then adjacent[last][1]=link end
			previous[name]=link
		end
		neighbors=adjacent folder=f entries=list dirty=broken render(true,message)
	end)
end
ui.listen(search:GetPropertyChangedSignal("Text"),function() render() end)
ui.listen(ui.selection.SelectionChanged,function()
	if not track or ui.editing or not ui.dock.Enabled then return end
	local items=ui.selection:Get()
	for i=math.min(8,#items),1,-1 do
		local obj=items[i]
		local at=table.find(recent,obj)
		if at then table.remove(recent,at) end
		table.insert(recent,1,obj)
		if #recent>8 then table.remove(recent) end
	end
	if not ui.dock.Details.Visible then render(true) end
end)
local history=game:GetService("ChangeHistoryService")
ui.listen(history.OnUndo,function() refresh() end)
ui.listen(history.OnRedo,function() refresh() end)
ui.open=refresh
refresh()
