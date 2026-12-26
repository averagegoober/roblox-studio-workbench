local ui = require(script.Parent.Kit)(plugin,"Asset Tracker")
local reflection=game:GetService("ReflectionService")
local editor=game:GetService("ScriptEditorService")
local kinds={"Image","Mesh","Animation","Audio","Unknown"}
local cache={}
local function properties(obj)
	local class=obj.ClassName
	if cache[class] then return cache[class] end
	local result={}
	for _,p in reflection:GetPropertiesOfClass(class) do
		if p.Serialized and (p.Type.EngineType=="Content" or p.Type.EngineType=="ContentId") then
			local kind=p.ContentType and p.ContentType.Name
			if kind~="Video" then result[p.Name]=table.find(kinds,kind) and kind or "Unknown" end
		elseif class=="HumanoidDescription" and p.Name:match("Animation$") and p.Type.EngineType=="int64" then
			result[p.Name]="Animation"
		end
	end
	if class=="MaterialVariant" or class=="TerrainDetail" then
		for _,map in {"Color","Normal","Metalness","Roughness"} do result[map.."MapContent"]="Image" end
	end
	cache[class]=result
	return result
end
local market=game:GetService("MarketplaceService")
local function parse(s)
	s=s:lower()
	if s:find("rbxthumb://",1,true) then
		if not s:match("type=asset[&%s]") and not s:match("type=asset$") then return end
	end
	return s:match("^%s*(%d+)%s*$") or s:match("rbxassetid://(%d+)") or s:match("[?&]id=(%d+)")
		or s:match("/library/(%d+)") or s:match("/asset/(%d+)") or s:match("/store/asset/(%d+)")
end
local function infer(key)
	key=key:lower()
	if key:find("mesh") then return "Mesh" end
	if key:find("sound") or key:find("audio") or key:find("music") or key:find("song") or key:find("bgm") then return "Audio" end
	if key:find("anim") then return "Animation" end
	if key:find("texture") or key:find("image") or key:find("skybox") or key:match("map$") or key:find("decal") then return "Image" end
	return "Unknown"
end
-- Parse complete URL literals first, then standalone numeric assignments.
local function literals(source,emit,check,isScript)
	local block=false
	local lineNumber=0
	for line in (source.."\n"):gmatch("([^\n]*)\n") do
		lineNumber+=1 check("line "..lineNumber)
		local s=line:lower()
		if isScript then
			if block then
				local pos=s:find("]]",1,true)
				if not pos then continue end
				s=s:sub(pos+2) block=false
			end
			s=s:gsub("%-%-%[%[.-%]%]"," ")
			local start=s:find("--[[",1,true)
			if start then block=true s=s:sub(1,start-1) end
			s=s:gsub("%-%-.*$","")
		end
		local location=isScript and "Line "..lineNumber or "Value"
		for pos,url in s:gmatch("()([%a]+://[^%s'\"%]%[%,%)%;%}]+)") do
			check(lineNumber)
			local key=s:sub(math.max(1,pos-80),pos-1):match("([%w_]+)%s*[:=]%s*['\"]?%s*$") or ""
			local id=parse(url)
			if id then emit(infer(key),id,location) end
		end
		if isScript then
			local plain=s:gsub("[%a]+://[^%s'\"%]%[%,%)%;%}]+"," ")
			for key,id in plain:gmatch("([%w_]+)%s*[:=]%s*['\"]?(%d%d%d%d%d+)") do
				check(lineNumber)
				local kind=infer(key)
				if kind~="Unknown" or key:match("assetid$") then emit(kind,id,location) end
			end
		end
	end
end
local function collect(roots,check)
	local byId,denied,skipped={},0,0
	local total=ui.walk(roots,function(obj)
		local function emit(kind,id,where,strong)
			if not id then return end
			id=id:gsub("^0+","")
			if id=="" or #id>16 then return end
			local v=byId[id]
			if not v then
				v={id=id,kind="Unknown",score=0,count=0,objects={},seen={},refs={}}
				byId[id]=v
			end
			local score=kind=="Unknown" and 0 or strong and 2 or 1
			if score>v.score or (score==v.score and kind<v.kind) then v.kind=kind v.score=score end
			v.count+=1
			if not v.seen[obj] then v.seen[obj]=true table.insert(v.objects,obj) end
			table.insert(v.refs,{obj=obj,where=where})
		end
		local ok,fields=pcall(properties,obj)
		if ok then
			for k,kind in fields do
				local good,value=pcall(function() return obj[k] end)
				if not good then skipped+=1 continue end
				local uri=typeof(value)=="Content" and value.Uri or tostring(value)
				emit(kind,parse(uri or ""),k,true)
			end
		else skipped+=1 end
		local function stored(key,value)
			if typeof(value)=="string" and value:find("://",1,true) then
				literals(value,function(_,id) emit(infer(key),id,key) end,check,false)
			elseif (typeof(value)=="string" or typeof(value)=="number") and infer(key)~="Unknown" then
				emit(infer(key),parse(tostring(value)),key)
			end
		end
		if obj:IsA("StringValue") or obj:IsA("IntValue") or obj:IsA("NumberValue") then stored(obj.Name,obj.Value) end
		for k,value in obj:GetAttributes() do stored(k,value) end
		if obj:IsA("LuaSourceContainer") then
			local read,src=pcall(editor.GetEditorSource,editor,obj)
			if not read or type(src)~="string" then read,src=pcall(function() return obj.Source end) end
			if read and type(src)=="string" then literals(src,emit,check,true) else denied+=1 end
		end
	end,check)
	local data={}
	for _,v in byId do check(total) v.seen=nil table.insert(data,v) end
	return data,string.format("%d assets  ·  %d scanned",#data,total)..((denied+skipped)>0 and ("  ·  "..denied.." scripts, "..skipped.." fields skipped") or "")
end
local meta,queue,pending,callbacks={},{},{},{}
local running,generation,closed=0,0,false
local function nameOf(v)
	local entry=meta[v.id]
	return entry and entry.name or v.id
end
local function resetQueue()
	generation+=1 queue={} pending={} callbacks={}
end
ui.listen(plugin.Unloading,function() closed=true resetQueue() end)
ui.listen(ui.dock:GetPropertyChangedSignal("Enabled"),function() if not ui.dock.Enabled then resetQueue() end end)
local function request(v,update)
	local id=v.id
	if update then callbacks[id]=update end
	if (meta[id] and meta[id].untilTime>os.clock()) or pending[id] then return end
	pending[id]=true table.insert(queue,{id=id,gen=generation})
	if running>=3 then return end
	running+=1
	task.defer(function()
		while #queue>0 and not closed and ui.dock.Enabled do
			local job=table.remove(queue)
			local ok,info=pcall(function() return market:GetProductInfoAsync(tonumber(job.id),Enum.InfoType.Asset) end)
			if closed then break end
			local name=ok and type(info)=="table" and info.Name or nil
			meta[job.id]={name=name,untilTime=name and math.huge or os.clock()+90}
			if job.gen==generation then
				pending[job.id]=nil
				local fn=callbacks[job.id]
				if fn then fn(name or job.id) end
			end
			task.wait(.35)
		end
		running-=1
	end)
end
local data,summary,visible=nil,"",{}
local scope,sortKey,filter="Place","Uses","All"
local collapsed={}
local refresh,scan
local top=ui.row()
ui.button(top,"Scan assets",function() scan() end,.6,true)
ui.cycle(top,{"Place","Selection","Workspace"},function(k) scope=k end,.4)
local search,options=ui.search("Search name, ID or object","Filters")
local line=ui.row(options)
ui.cycle(line,{"All","Image","Mesh","Animation","Audio","Unknown"},function(k) filter=k refresh() end,.5)
ui.cycle(line,{"Uses","Name","ID"},function(k) sortKey=k refresh() end,.5)
ui.button(options,"Load all names for search",function()
	assert(data,"Scan first")
	ui.run("Loading names",function(check)
		for i,v in data do
			check(i)
			request(v)
			while #queue>=6 do task.wait(.1) check(i.." / "..#data) end
		end
		while running>0 do task.wait(.1) check("finishing") end
		refresh()
	end)
end)
ui.button(options,"Copy CSV",function()
	ui.export(visible,"ID,Name,Type,References,Objects",function(v)
		return table.concat({v.id,ui.csv(nameOf(v)),v.kind,v.count,#v.objects},",")
	end)
end)
local function details(v,page)
	local box=ui.sheet("References")
	ui.wrap(box,nameOf(v).."  ·  "..v.count.." uses in "..#v.objects.." objects","ink")
	ui.button(box,"Select all objects",function() ui.close() ui.select(v.objects) end,1,true)
	local r=ui.row(box)
	ui.button(r,"Previous",function() details(v,page-1) end,.5).Interactable=page>1
	ui.button(r,"Next",function() details(v,page+1) end,.5).Interactable=page*12<#v.refs
	for i=(page-1)*12+1,math.min(page*12,#v.refs) do
		local ref=v.refs[i]
		ui.button(box,ref.obj:GetFullName(),function() ui.close() ui.select({ref.obj}) end)
		ui.label(box,ref.where,1,"muted")
	end
end
local show=ui.list(function(parent,v)
	if v.header then
		ui.group(parent,(collapsed[v.header] and "+  " or "−  ")..v.header.."   ·   "..v.count,function()
			collapsed[v.header]=not collapsed[v.header] refresh(true)
		end)
		return
	end
	local row=ui.row(parent,44)
	local icon=Instance.new("ImageLabel")
	icon.BackgroundTransparency=1 icon.Size=UDim2.fromOffset(40,40)
	icon.Image="rbxthumb://type=Asset&id="..v.id.."&w=150&h=150"
	icon.Parent=row
	local radius=Instance.new("UICorner",icon) radius.CornerRadius=UDim.new(0,6)
	local column=Instance.new("Frame")
	column.BackgroundTransparency=1 column.LayoutOrder=1
	column.Size=UDim2.new(1,-130,0,44) column.Parent=row
	local pick=ui.flat(ui.button(column,nameOf(v),function() ui.select(v.objects) end),"ink",true)
	pick.Size=UDim2.new(1,0,0,22)
	local copy=ui.flat(ui.button(column,v.id.."   ·   Copy",function() ui.copy("Asset ID",v.id) end),"muted",true)
	copy.TextSize=13 copy.Size=UDim2.new(1,0,0,22) copy.Position=UDim2.fromOffset(0,22)
	request(v,function(s) if pick.Parent then pick.Text=s end end)
	local refs=ui.flat(ui.button(row,v.count..(v.count==1 and " use" or " uses").."  ›",function() details(v,1) end),"link")
	refs.Size=UDim2.fromOffset(74,40)
end,"Scan to list assets")
function refresh(keep)
	if not data then return end
	ui.run("Filtering",function(check)
		local groups,rows,matches={},{},{}
		local sortNames={}
		for _,k in kinds do groups[k]={} end
		local query=search.Text:lower()
		for i,v in data do
			check(i)
			if filter~="All" and filter~=v.kind then continue end
			local match=v.id:find(query,1,true) or nameOf(v):lower():find(query,1,true)
			if not match then
				for _,obj in v.objects do check(i) if obj.Name:lower():find(query,1,true) then match=true break end end
			end
			if match then sortNames[v]=nameOf(v):lower() table.insert(groups[v.kind],v) end
		end
		for _,k in kinds do
			local list=groups[k]
			if #list==0 then continue end
			list=ui.sort(list,function(a,b)
				if sortKey=="Uses" and a.count~=b.count then return a.count>b.count end
				if sortKey=="Name" then
					local x,y=sortNames[a],sortNames[b]
					if x~=y then return x<y end
				end
				if #a.id~=#b.id then return #a.id<#b.id end
				return a.id<b.id
			end,check)
			table.insert(rows,{header=k,count=#list})
			for i,v in list do
				check(i) table.insert(matches,v)
				if not collapsed[k] then table.insert(rows,v) end
			end
		end
		visible=matches show(rows,keep,"No matching assets")
		ui.status(summary,"good")
	end,.15)
end
function scan()
	resetQueue() data=nil visible={} show({},false,"Scan to list assets")
	ui.run("Scanning",function(check)
		data,summary=collect(ui.roots(scope,check),check)
		refresh()
	end)
end
ui.listen(search:GetPropertyChangedSignal("Text"),function() refresh() end)
ui.open=function() if data then refresh(true) end end
ui.status("Names load on demand")
