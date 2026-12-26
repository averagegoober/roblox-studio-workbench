local ui = require(script.Parent.Kit)(plugin,"Instance Counter")
local function textured(obj)
	if obj:IsA("Decal") or obj:IsA("SurfaceAppearance") then return true end
	if obj:IsA("MeshPart") or obj:IsA("SpecialMesh") then
		return obj.TextureContent.SourceType~=Enum.ContentSourceType.None
	end
	return false
end
local metrics={"parts","tex","meshes","scripts","total"}
local function record()
	return {parts=0,tex=0,meshes=0,scripts=0,total=0}
end
local function countModels(roots,check)
	local stack,models,summary={},{},record()
	for _,obj in roots do table.insert(stack,{obj=obj,parent=summary}) end
	local visited=0
	while #stack>0 do
		local entry=table.remove(stack)
		local obj,parent=entry.obj,entry.parent
		check(visited)
		if entry.exit then
			for _,k in metrics do parent[k]+=entry.exit[k] end
			continue
		end
		visited+=1 parent.total+=1
		if obj:IsA("BasePart") and not obj:IsA("Terrain") then parent.parts+=1 end
		if textured(obj) then parent.tex+=1 end
		if obj:IsA("MeshPart") or obj:IsA("SpecialMesh") then parent.meshes+=1 end
		if obj:IsA("LuaSourceContainer") then parent.scripts+=1 end
		if obj:IsA("Model") and not obj:IsA("Workspace") then
			local v=record()
			v.obj=obj v.ordinal=visited v.top=parent==summary
			v.name=obj.Name:lower() v.path=obj:GetFullName() v.query=v.path:lower()
			table.insert(models,v)
			table.insert(stack,{exit=v,parent=parent})
			parent=v
		end
		for _,child in obj:GetChildren() do
			check(visited)
			table.insert(stack,{obj=child,parent=parent})
		end
	end
	return models,summary
end
local scope,topOnly,key,desc="Place",false,"parts",true
local data,summary,baseline,visible=nil,nil,nil,{}
local scan,refresh
local dirty=false
local actions=ui.row()
ui.button(actions,"Scan models",function() scan() end,.61,true)
ui.cycle(actions,{"Place","Workspace","Selection"},function(v) scope=v end,.39)
local search,options=ui.search("Search model or path","View")
local compare=false
ui.cycle(options,{"All models","Top-level only"},function(v) topOnly=v~="All models" refresh() end)
ui.cycle(options,{"Current counts","Change since last scan"},function(v) compare=v~="Current counts" refresh() end)
ui.wrap(options,"Changes compare matching models in the same scope. Tex counts texture objects. Bars show size relative to the largest visible result.")
ui.button(options,"Copy CSV",function()
	ui.export(visible,"Model,Parts,Textures,Meshes,Scripts,Descendants,Change in descendants",function(v)
		return table.concat({ui.csv(v.path),v.parts,v.tex,v.meshes,v.scripts,v.total,v.previous and v.total-v.previous.total or ""},",")
	end)
end)
local header=ui.row()
local cols={"name","parts","tex","total"}
local widths={.35,.22,.19,.24}
local names={name="Model",parts="Parts",tex="Tex",meshes="Meshes",scripts="Scripts",total="Total"}
local buttons={}
local function mark()
	for i,k in cols do
		buttons[i].Text=names[k]..(key==k and (desc and " ↓" or " ↑") or "")
		ui.flat(buttons[i],k==key and "link" or "muted",i==1)
	end
end
for i,k in cols do
	buttons[i]=ui.button(header,names[k],function()
		local col=cols[i]
		if key==col then desc=not desc else key=col desc=key~="name" end
		mark() refresh()
	end,widths[i])
end
mark()
ui.cycle(options,{"Texture column","Meshes column","Scripts column"},function(v)
	cols[3]=v=="Texture column" and "tex" or v=="Meshes column" and "meshes" or "scripts"
	key=cols[3] desc=true mark() refresh()
end)
local max=1
local function display(v,k)
	if not compare then return tostring(v[k]) end
	if not v.previous then return "—" end
	return string.format("%+d",v[k]-v.previous[k])
end
local function details(v)
	local box=ui.sheet("Model counts")
	ui.wrap(box,v.path,"ink")
	for _,k in metrics do
		local r=ui.row(box,20)
		ui.label(r,k=="tex" and "Textures" or names[k],.52,"muted")
		ui.label(r,tostring(v[k])..(v.previous and string.format("  (%+d)",v[k]-v.previous[k]) or ""),.48)
	end
	ui.button(box,"Select model",function() ui.close() ui.select({v.obj}) end,1,true)
end
local show=ui.list(function(parent,first)
	local v=first
	local r=ui.row(parent)
	local pick=ui.flat(ui.button(r,"",function() ui.select({v.obj}) end,widths[1]),"ink",true)
	local cells={}
	for i=2,4 do
		cells[i]=ui.label(r,"",widths[i],"ink",32)
		cells[i].TextXAlignment=Enum.TextXAlignment.Center
	end
	local track=ui.bar(parent,0) track.Parent.Size=UDim2.new(1,0,0,2)
	local path=ui.button(parent,"",function() details(v) end)
	ui.flat(path,"muted",true) path.TextSize=13
	path.Size=UDim2.new(1,0,0,24)
	local function update(item)
		v=item pick.Text=v.obj.Name path.Text=v.path.."  ›"
		for i=2,4 do
			local k=cols[i]
			cells[i].Text=display(v,k)
			ui.tone(cells[i],key==k and "link" or "ink")
		end
		local k=key=="name" and "total" or key
		track.Size=UDim2.fromScale(math.clamp(v[k]/max,0,1),1)
	end
	update(first) return update
end,"Scan to rank models")
function refresh()
	if not data then return end
	ui.run("Ranking",function(check)
		local q=search.Text:lower()
		local matches,largest={},1
		local metric=key=="name" and "total" or key
		for i,v in data do
			check(i)
			if (not topOnly or v.top) and v.query:find(q,1,true) then
				table.insert(matches,v) largest=math.max(largest,v[metric])
			end
		end
		local function value(v)
			if compare and key~="name" then return v.previous and v[key]-v.previous[key] or 0 end
			return v[key]
		end
		visible=ui.sort(matches,function(a,b)
			local x,y=value(a),value(b)
			if x==y then
				if a.query==b.query then return a.ordinal<b.ordinal end
				return a.query<b.query
			end
			if desc then return x>y end
			return x<y
		end,check)
		max=largest show(visible,false,"No models match this view")
		ui.status(dirty and "Hierarchy changed • rescan for updated paths" or #visible.." models · "..summary.parts.." parts · "..summary.total.." scanned"..(compare and " · Δ (— no baseline)" or ""),"good")
	end,.12)
end
local function invalidate(obj)
	if data and (obj:IsA("Model") or obj:IsA("Folder")) and not dirty then
		dirty=true ui.status("Hierarchy changed • rescan for updated paths")
	end
end
function scan()
	data=nil visible={} show({})
	ui.run("Counting",function(check)
		local roots=ui.roots(scope,check)
		local models,stats=countModels(roots,check)
		local same=baseline and #roots==#baseline.roots
		for i,v in roots do if same and v~=baseline.roots[i] then same=false end end
		local byObj={}
		for i,v in models do
			check(i)
			if same then v.previous=baseline.byObj[v.obj] end
			local counts=record()
			for _,k in metrics do counts[k]=v[k] end
			byObj[v.obj]=counts
		end
		baseline={roots=roots,byObj=byObj}
		dirty=false data=models summary=stats refresh()
	end)
end
-- Bound path invalidation cost even on places with many models.
local cursor=1
local tickTime=0
ui.listen(game:GetService("RunService").Heartbeat,function(dt)
	if not ui.dock.Enabled or not data or #data==0 or dirty then return end
	tickTime+=dt
	if tickTime<.3 then return end
	tickTime=0
	for _=1,math.min(96,#data) do
		if cursor>#data then cursor=1 end
		local v=data[cursor] cursor+=1
		if v.path~=v.obj:GetFullName() then invalidate(v.obj) break end
	end
end)
ui.listen(game.DescendantAdded,invalidate)
ui.listen(game.DescendantRemoving,invalidate)
ui.listen(search:GetPropertyChangedSignal("Text"),function() refresh() end)
ui.status("Click a model path for details")
