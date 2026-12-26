local ui=require(script.Parent.Kit)(plugin,"Map Doctor")
local function isolated(p)
	return not p.Anchored and not p.Locked and #p:GetJoints()==0 and #p:GetConnectedParts(false)==0
end
local function component(first,seen,check)
	local parts,anchored,moving={first},false,false
	seen[first]=true
	local index=1
	while index<=#parts do
		check("checking assemblies")
		local p=parts[index] index+=1
		local root=p.AssemblyRootPart
		if p.Anchored or (root and root.Anchored) then anchored=true end
		for _,joint in p:GetJoints() do
			if joint:IsA("Constraint") and not joint:IsA("RigidConstraint") and joint.Enabled then moving=true end
		end
		for _,q in p:GetConnectedParts(false) do
			check("checking connections")
			if not seen[q] then seen[q]=true table.insert(parts,q) end
		end
	end
	return parts,anchored,moving
end
local function sameShape(p,q)
	if p:IsA("Part") and p.Shape~=q.Shape then return false end
	if p:IsA("MeshPart") and p.MeshContent~=q.MeshContent then return false end
	if p:IsA("PartOperation") or p:FindFirstChildWhichIsA("DataModelMesh") or q:FindFirstChildWhichIsA("DataModelMesh") then return false end
	return p.CFrame.LookVector:Dot(q.CFrame.LookVector)>.99999 and p.CFrame.UpVector:Dot(q.CFrame.UpVector)>.99999
end
local function inspect(roots,t,check)
	local data,grid,seen={},{},{}
	local function add(kind,why,items,review,fix)
		local issue={kind=kind,why=why,items=items,level=review and "Review" or "Warning",fix=fix}
		table.insert(data,issue)
		return issue
	end
	local function duplicate(p)
		local pos=p.Position/t
		local x,y,z=math.floor(pos.X),math.floor(pos.Y),math.floor(pos.Z)
		local size=math.floor(p.Size.Magnitude/t)
		local function key(i,j,k) return p.ClassName..":"..i..":"..j..":"..k end
		local nearby
		for dx=-1,1 do for dy=-1,1 do for dz=-1,1 do
			local cell=grid[key(x+dx,y+dy,z+dz)]
			if not cell then continue end
			for h=size-1,size+1 do
				local bucket=cell[h]
				if not bucket then continue end
				for _,rep in bucket do
					check("checking overlaps")
					local q=rep.p
					if (p.Position-q.Position).Magnitude<=t and (p.Size-q.Size).Magnitude<=t then
						if sameShape(p,q) then
							rep.issue=rep.issue or add("Likely duplicates","Matching class, geometry hints, rotation and bounds. Inspect children before editing.",{q})
							table.insert(rep.issue.items,p)
							return
						end
						nearby=rep
					end
				end
			end
		end end end
		if nearby then
			nearby.overlap=nearby.overlap or add("Overlapping bounds","Similar bounds but shape or rotation may differ.",{nearby.p},true)
			table.insert(nearby.overlap.items,p)
		end
		local k=key(x,y,z)
		grid[k]=grid[k] or {}
		local cell=grid[k]
		cell[size]=cell[size] or {}
		table.insert(cell[size],{p=p})
	end
	local count=ui.walk(roots,function(p)
		if p:IsA("BasePart") and not p:IsA("Terrain") then
			duplicate(p)
			if not p.Anchored and not seen[p] then
				local parts,supported,moving=component(p,seen,check)
				if not supported then
					add(moving and "Movable assembly" or "Unanchored",moving and "A non-rigid constraint may allow intended motion." or "No anchored rigid connection. Check intended motion.",
						parts,moving,#parts==1 and not moving and isolated(p))
				end
			end
			if p.Transparency==1 and p.CanCollide then
				add("Invisible collider","Invisible but collidable. Check intended barriers.",{p},true)
			elseif not p.CanCollide and not p.CanTouch and not p.CanQuery and p.Transparency==1 then
				add("Inactive part","Invisible, non-colliding and excluded from touch and queries. May be a marker.",{p},true)
			end
			if p:IsA("MeshPart") and p.MeshContent.SourceType==Enum.ContentSourceType.None then
				add("Missing content","MeshPart has no mesh content.",{p},true)
			end
		elseif p:IsA("WeldConstraint") and p.Enabled and (not p.Part0 or not p.Part1 or p.Part0==p.Part1) then
			add("Broken joint","Weld needs two different parts.",{p})
		elseif p:IsA("Constraint") and p.Enabled and (p:IsA("RigidConstraint") or p:IsA("HingeConstraint") or p:IsA("RopeConstraint") or p:IsA("BallSocketConstraint") or p:IsA("SpringConstraint")) then
			if not p.Attachment0 or not p.Attachment1 or p.Attachment0==p.Attachment1 then
				add("Broken joint","Constraint needs two distinct attachments.",{p})
			end
		elseif p:IsA("Model") and not p:FindFirstChildWhichIsA("Instance") then
			add("Empty model","No children. Check for missing content.",{p},true)
		elseif (p:IsA("Sound") and p.AudioContent.SourceType==Enum.ContentSourceType.None)
			or (p:IsA("Animation") and p.AnimationContent.SourceType==Enum.ContentSourceType.None)
			or (p:IsA("Decal") and p.TextureContent.SourceType==Enum.ContentSourceType.None) then
			add("Missing content","No asset assigned. May be set by a script.",{p},true)
		end
	end,check)
	return data,count
end
local scan,refresh,review
local data,count,scope,filter=nil,0,"Workspace","All"
local ignored,muted,folded={},{},{}
local eligible,baseline,resolved={},nil,0
local top=ui.row()
ui.button(top,"Scan map",function() scan() end,.56,true)
ui.cycle(top,{"Workspace","Selection"},function(k) scope=k baseline=nil end,.44)
local tools=ui.row(nil,32)
ui.cycle(tools,{"All","Warning","Review"},function(v) filter=v refresh() end,.48)
local settingsPanel=ui.section("Options",tools,.52)
local line=ui.row(settingsPanel)
ui.label(line,"Tolerance (studs)",.6,"muted",32)
local tolerance=ui.input(line,"Studs","0.01",.4)
local batch=ui.button(settingsPanel,"Review anchors",function() review(eligible) end)
batch.Interactable=false
ui.button(settingsPanel,"Restore ignored findings",function() ignored={} muted={} refresh() end)
local function details(v)
	local p=v.items[1]
	local box=ui.sheet(v.kind)
	ui.wrap(box,p:GetFullName(),"ink") ui.wrap(box,v.why)
	ui.button(box,"Select "..#v.items.." object(s)",function() ui.close() ui.select(v.items) end,1,true)
	if v.fix then ui.button(box,"Fix · Anchor",function() review({v}) end) end
	ui.button(box,"Ignore this finding",function()
		ignored[p]=ignored[p] or {} ignored[p][v.kind]=true ui.close() refresh()
	end)
	ui.button(box,"Hide category",function() muted[v.kind]=true ui.close() refresh() end)
end
local show=ui.list(function(parent,v)
	if v.header then
		local groupButton=ui.group(parent,(folded[v.header] and "+  " or "−  ")..v.header.."   ·   "..v.n,function()
			folded[v.header]=not folded[v.header] refresh(true)
		end)
		groupButton.Text=groupButton.Text.."   ·   "..v.level
		ui.flat(groupButton,v.level=="Warning" and "warn" or "link",true)
		return
	end
	local row=ui.row(parent)
	local p=v.items[1]
	ui.flat(ui.button(row,p.Name..(#v.items>1 and "  × "..#v.items or "").."   ›",function() details(v) end,.7),"ink",true)
	ui.flat(ui.button(row,"Select",function() ui.select(v.items) end,.3),"link")
	local label=p:GetFullName()
	if p:IsA("BasePart") then label..=string.format("   ·   %.1f, %.1f, %.1f",p.Position.X,p.Position.Y,p.Position.Z) end
	local hint=ui.label(parent,label,1,"muted",18)
	hint.TextSize=13
end,"Scan to check your build")
function refresh(keep)
	if not data then return end
	ui.run("Grouping",function(check)
		local groups,rows,fixes={},{},{}
		local n=0
		for i,v in data do
			check(i)
			local p=v.items[1]
			if v.fixed or muted[v.kind] or (ignored[p] and ignored[p][v.kind]) or (filter~="All" and filter~=v.level) then continue end
			n+=1 groups[v.kind]=groups[v.kind] or {} table.insert(groups[v.kind],v)
			if v.fix then table.insert(fixes,v) end
		end
		for _,kind in {"Likely duplicates","Unanchored","Broken joint","Movable assembly","Overlapping bounds","Invisible collider","Inactive part","Empty model","Missing content"} do
			local list=groups[kind]
			if list then
				table.insert(rows,{header=kind,n=#list,level=list[1].level})
				if not folded[kind] then for i,v in list do check(i) table.insert(rows,v) end end
			end
		end
		eligible=fixes batch.Interactable=#fixes>0 batch.Text="Review anchors ("..#fixes..")"
		show(rows,keep,"No findings in this view")
		ui.status(count.." checked · "..n.." shown · "..resolved.." cleared","good")
	end)
end
function review(list)
	if #list==0 then return end
	local function page(index)
		local box=ui.sheet("Anchor "..#list.." parts?")
		ui.wrap(box,"This stops movement. All changes share one undo step.")
		ui.button(box,"Confirm anchor ("..#list..")",function()
			ui.close()
			ui.run("Anchoring",function(check)
				ui.change("Anchor isolated parts",function()
					for i,v in list do
						check(i)
						local p=v.items[1]
						assert(p:IsDescendantOf(workspace) and isolated(p),"Part changed • rescan")
						p.Anchored=true
					end
				end)
				for _,v in list do v.fixed=true end
				resolved+=#list refresh()
			end)
		end,1,true)
		local r=ui.row(box)
		ui.button(r,"Previous",function() page(index-1) end,.5).Interactable=index>1
		ui.button(r,"Next",function() page(index+1) end,.5).Interactable=index*20<#list
		for i=(index-1)*20+1,math.min(index*20,#list) do ui.wrap(box,list[i].items[1]:GetFullName()) end
	end
	page(1)
end
function scan()
	local t=tonumber(tolerance.Text)
	assert(t and t>=.0001 and t<=10,"Tolerance must be 0.0001–10 studs")
	local chosen=scope
	data=nil batch.Interactable=false show({})
	ui.run("Checking map",function(check)
		local roots=ui.roots(chosen,check)
		for i,obj in roots do check(i) assert(obj==workspace or obj:IsDescendantOf(workspace),"Select Workspace objects") end
		local results,total=inspect(roots,t,check)
		local nextSet={}
		for i,v in results do
			check(i)
			local p=v.items[1]
			nextSet[p]=nextSet[p] or {} nextSet[p][v.kind]=true
		end
		local gone=0
		if baseline and baseline.t==t and baseline.scope==chosen and #roots==#baseline.roots then
			local same=true
			for i,v in roots do if baseline.roots[i]~=v then same=false break end end
			if same then
				for p,set in baseline.set do
					check("comparing")
					for k in set do if not nextSet[p] or not nextSet[p][k] then gone+=1 end end
				end
			end
		end
		baseline={t=t,roots=roots,set=nextSet,scope=chosen}
		data=results count=total resolved=gone refresh()
	end)
end
ui.status("Select a finding to review it")
