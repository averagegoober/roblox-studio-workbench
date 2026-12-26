local ui=require(script.Parent.Kit)(plugin,"Smart Renamer")
local preview,show,apply,snapshot
local fields={}
local function field(parent,hint,value,width)
	local f=ui.input(parent,hint,value,width)
	table.insert(fields,f)
	return f
end
local action=ui.row()
local textOptions=ui.section("Find, replace, prefix & suffix")
local row=ui.row(textOptions)
local find=field(row,"Find","",.5)
local replace=field(row,"Replace with","",.5)
row=ui.row(textOptions)
local prefix=field(row,"Prefix","",.5)
local suffix=field(row,"Suffix","",.5)
local naming=ui.row()
naming.LayoutOrder=-1
local pattern=field(naming,"Pattern","{name}",.68)
local advanced=ui.section("Numbering & formatting")
local order,style="Selection","Original"
local function choice(label,items,callback)
	local pick
	pick=ui.button(advanced,label.."  ·  "..items[1],function()
		local sheet=ui.sheet(label)
		for _,v in items do
			ui.button(sheet,v,function() ui.close() callback(v) pick.Text=label.."  ·  "..v preview() end)
		end
	end)
	return pick
end
local orders={"Selection","Name","X","Y","Z"}
local styles={"Original","UPPERCASE","lowercase","PascalCase","camelCase","snake_case"}
local orderButton=choice("Order",orders,function(v) order=v end)
local styleButton=choice("Case",styles,function(v) style=v end)
local labels=ui.row(advanced,20)
row=ui.row(advanced)
local numbers={}
for i,key in {"Start","Step","Padding"} do
	ui.label(labels,key,1/3,"muted")
	numbers[i]=field(row,key,i==3 and "2" or "1",1/3)
end
ui.wrap(advanced,"Insert {n} to number names. Position order uses part or model pivots. Other objects follow.")
ui.button(naming,"+ Token",function()
	local box=ui.sheet("Append to pattern")
	for _,k in {"name","n","original","class","parent"} do
		ui.button(box,"{"..k.."}",function() pattern.Text=pattern.Text.."{"..k.."}" ui.close() end)
	end
end,.32)
local defaults={"","","","","{name}","1","1","2","Selection","Original"}
local function loadValues(t)
	for i,f in fields do f.Text=t[i] or defaults[i] end
	order=t[9] or "Selection" style=t[10] or "Original"
	orderButton.Text="Order  ·  "..order styleButton.Text="Case  ·  "..style
	preview()
end
local presets=ui.pref("Presets",{})
ui.button(action,"Presets",function()
	local box=ui.sheet("Naming presets")
	local name=ui.input(box,"New preset name")
	ui.button(box,"Save current settings",function()
		assert(name.Text:match("%S") and #name.Text<=48,"Use a short preset name")
		local t={}
		for i,f in fields do t[i]=f.Text end
		t[9]=order t[10]=style t[11]=name.Text
		for _,old in presets do assert(old[11]~=t[11],"That preset exists") end
		table.insert(presets,t) ui.save("Presets",presets) ui.close() ui.status("Preset saved","good")
	end,1,true)
	for i,t in presets do
		local r=ui.row(box)
		ui.button(r,t[11],function() ui.close() loadValues(t) end,.72)
		ui.button(r,"Remove",function()
			ui.confirm("Remove preset",t[11],function() table.remove(presets,i) ui.save("Presets",presets) end)
		end,.28)
	end
end,.29)
local function transform(s,mode)
	if mode=="Original" then return s end
	if mode=="UPPERCASE" then return s:upper() end
	if mode=="lowercase" then return s:lower() end
	local words={}
	for w in s:gsub("(%l)(%u)","%1 %2"):gmatch("[%w\128-\255]+") do
		w=w:lower()
		if mode=="PascalCase" or (mode=="camelCase" and #words>0) then w=w:gsub("^%l",string.upper) end
		table.insert(words,w)
	end
	return table.concat(words,mode=="snake_case" and "_" or "")
end
local function build(items,check)
	local vals={}
	for i,f in numbers do
		local v=tonumber(f.Text)
		assert(v and v%1==0 and math.abs(v)<=1e9,"Enter whole numbers up to 1 billion")
		vals[i]=v
	end
	assert(vals[3]>=0 and vals[3]<=20,"Padding must be 0–20")
	local literal=find.Text:gsub("(%W)","%%%1")
	local template=prefix.Text..pattern.Text..suffix.Text
	local data,selected,parents={},{},{}
	for i,obj in items do
		check(i)
		local parent=assert(obj.Parent,"Object removed • refresh")
		local key=i
		if order=="Name" then key=obj.Name:lower()
		elseif order~="Selection" then
			key=obj:IsA("PVInstance") and obj:GetPivot().Position[order] or math.huge
		end
		data[i]={obj=obj,before=obj.Name,index=i,key=key,parent=parent,parentName=parent.Name}
		selected[obj]=true parents[parent]=parents[parent] or {}
	end
	if order~="Selection" then
		data=ui.sort(data,function(a,b) if a.key==b.key then return a.index<b.index end return a.key<b.key end,check)
	end
	for parent,names in parents do
		for _,obj in parent:GetChildren() do
			check("checking siblings")
			if not selected[obj] then names[obj.Name]=1 end
		end
	end
	local changes,invalid,conflicts=0,0,0
	for i,v in data do
		check(i)
		local n=vals[1]+(i-1)*vals[2]
		local digits=string.format("%.0f",math.abs(n))
		local num=(n<0 and "-" or "")..string.rep("0",math.max(0,vals[3]-#digits))..digits
		local name=v.before
		if literal~="" then name=name:gsub(literal,function() return replace.Text end) end
		local tokens={original=v.before,name=name,n=num,parent=v.parentName,class=v.obj.ClassName}
		local unknown=false
		v.after=transform(template:gsub("{(%a+)}",function(k) if not tokens[k] then unknown=true end return tokens[k] end),style)
		if unknown or not v.after:match("%S") or #v.after>100 or v.after:find("%z") then
			v.error=unknown and "Unknown token" or "Use 1–100 bytes"
			invalid+=1
		elseif v.after~=v.before then changes+=1 end
		local names=parents[v.parent]
		names[v.after]=(names[v.after] or 0)+1
	end
	for i,v in data do
		check(i)
		if v.before~=v.after and parents[v.parent][v.after]>1 then v.conflict=true conflicts+=1 end
	end
	return {rows=data,changes=changes,invalid=invalid,conflicts=conflicts}
end
local function commit(plan)
	assert(plan==snapshot,"Preview changed • review again")
	snapshot=nil apply.Interactable=false
	ui.run("Validating",function(check)
		local fresh=build(ui.selection:Get(),check)
		assert(#fresh.rows==#plan.rows,"Selection changed • refresh")
		for i,v in fresh.rows do
			check(i)
			local old=plan.rows[i]
			assert(old.obj==v.obj and old.parent==v.parent and old.before==v.before and old.after==v.after
				and old.conflict==v.conflict,"Preview changed • refresh")
		end
		ui.change("Rename selection",function()
			for i,v in plan.rows do
				check(i)
				assert(v.obj.Parent==v.parent and v.obj.Name==v.before,"Object changed • refresh")
				if v.before~=v.after then v.obj.Name=v.after assert(v.obj.Name==v.after,"Name rejected") end
			end
		end)
		preview("Renamed "..plan.changes.." objects")
	end)
end
ui.button(advanced,"Reset all fields",function() loadValues(defaults) end)
ui.button(action,"Refresh",function() preview() end,.28)
apply=ui.button(action,"Apply",function()
	local p=snapshot
	if p then ui.confirm("Rename "..p.changes,p.changes.." names will change. "..p.conflicts.." new names overlap siblings. One undo step.",function() commit(p) end) end
end,.43,true)
action.LayoutOrder=advanced.LayoutOrder+1
local head=ui.row(nil,20)
ui.label(head,"Before",.5,"muted") ui.label(head,"After",.5,"link")
show=ui.list(function(parent,first)
	local line=ui.row(parent,24)
	local a=ui.label(line,"",.5,"ink",24)
	local b=ui.label(line,"",.5,"link",24)
	local function update(v)
		a.Text=v.before b.Text=v.error or (v.conflict and "⚠ " or "")..v.after
		ui.tone(b,(v.error or v.conflict) and "bad" or v.before==v.after and "muted" or "link")
	end
	update(first) return update
end,"Select objects to preview")
function preview(message)
	snapshot=nil apply.Interactable=false apply.Text="Apply"
	if not ui.dock.Enabled then return end
	ui.run("Preview",function(check)
		local p=build(ui.selection:Get(),check)
		snapshot=p show(p.rows)
		apply.Text=p.changes>0 and "Apply "..p.changes or "Apply" apply.Interactable=p.changes>0 and p.invalid==0
		ui.status(message or (#p.rows==0 and "Ready") or string.format("%d changes  ·  %d conflicts  ·  %d invalid",p.changes,p.conflicts,p.invalid),
			(p.invalid+p.conflicts)>0 and "bad" or message and "good" or "muted")
	end,.15)
end
for _,f in fields do ui.listen(f:GetPropertyChangedSignal("Text"),function() preview() end) end
ui.listen(ui.selection.SelectionChanged,function() preview() end)
for _,signal in {game:GetService("ChangeHistoryService").OnUndo,game:GetService("ChangeHistoryService").OnRedo} do
	ui.listen(signal,function() preview() end)
end
-- Monitor a bounded slice of the selection at a time. Commit checks every entry again.
local elapsed,cursor=0,1
ui.listen(game:GetService("RunService").Heartbeat,function(dt)
	if not ui.dock.Enabled or not snapshot or ui.editing then return end
	elapsed+=dt
	if elapsed<.25 then return end
	elapsed=0
	local rows=snapshot.rows
	for _=1,math.min(96,#rows) do
		if cursor>#rows then cursor=1 end
		local v=rows[cursor] cursor+=1
		if v.obj.Name~=v.before or v.obj.Parent~=v.parent or v.parent.Name~=v.parentName then
			preview() break
		end
	end
end)
ui.open=preview
preview()
