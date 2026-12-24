-- LuqBr AI Studio plugin. Install in the Roblox Studio Plugins folder.
local HttpService = game:GetService("HttpService")
local Selection = game:GetService("Selection")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ServerScriptService = game:GetService("ServerScriptService")
local toolbar = plugin:CreateToolbar("LuqBr AI")
local openButton = toolbar:CreateButton("OpenLuqBrAI", "Open LuqBr AI Studio", "rbxassetid://4458901886")
local widget = plugin:CreateDockWidgetPluginGui("LuqBrAIStudioWidget",
    DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, true, false, 430, 650, 340, 420))
widget.Title = "LuqBr AI Studio"
local apiUrl = plugin:GetSetting("LuqBrApiUrl") or "http://127.0.0.1:8787"
local apiToken = plugin:GetSetting("LuqBrApiToken") or ""
local modelId = plugin:GetSetting("LuqBrModel") or "@cf/qwen/qwen2.5-coder-32b-instruct"
local loraId = plugin:GetSetting("LuqBrLoRA") or ""
local permission = plugin:GetSetting("LuqBrLuauPermission") or "ask"
local history, busy = {}, false

local root = Instance.new("Frame")
root.Size = UDim2.fromScale(1,1); root.BackgroundColor3 = Color3.fromRGB(20,23,31); root.Parent = widget
local pad = Instance.new("UIPadding")
pad.PaddingTop=UDim.new(0,10); pad.PaddingBottom=UDim.new(0,10)
pad.PaddingLeft=UDim.new(0,10); pad.PaddingRight=UDim.new(0,10); pad.Parent=root
local list = Instance.new("UIListLayout")
list.Padding=UDim.new(0,7); list.SortOrder=Enum.SortOrder.LayoutOrder; list.Parent=root
local function make(class, props, parent)
    local x=Instance.new(class)
    for k,v in pairs(props) do x[k]=v end
    x.Parent=parent or root
    return x
end
local function label(txt,h)
    return make("TextLabel",{Size=UDim2.new(1,0,0,h or 28),BackgroundTransparency=1,
        Text=txt,TextColor3=Color3.fromRGB(235,239,248),TextXAlignment=Enum.TextXAlignment.Left,
        TextWrapped=true,Font=Enum.Font.Gotham,TextSize=13})
end
label("LuqBr AI  •  Roblox game builder",30).Font=Enum.Font.GothamBold
local urlBox=make("TextBox",{Size=UDim2.new(1,0,0,32),BackgroundColor3=Color3.fromRGB(35,40,52),
    TextColor3=Color3.new(1,1,1),PlaceholderText="API URL",Text=apiUrl,ClearTextOnFocus=false,
    Font=Enum.Font.Code,TextSize=12})
urlBox.FocusLost:Connect(function()
    apiUrl=urlBox.Text:gsub("/+$",""); plugin:SetSetting("LuqBrApiUrl",apiUrl)
end)
local tokenBox=make("TextBox",{Size=UDim2.new(1,0,0,30),BackgroundColor3=Color3.fromRGB(35,40,52),
    TextColor3=Color3.new(1,1,1),PlaceholderText="Optional API access token",
    Text=apiToken,ClearTextOnFocus=false,Font=Enum.Font.Code,TextSize=11})
tokenBox.FocusLost:Connect(function()
    apiToken=tokenBox.Text; plugin:SetSetting("LuqBrApiToken",apiToken)
end)
local modelBox=make("TextBox",{Size=UDim2.new(1,0,0,30),BackgroundColor3=Color3.fromRGB(35,40,52),
    TextColor3=Color3.new(1,1,1),PlaceholderText="Cloudflare model ID",
    Text=modelId,ClearTextOnFocus=false,Font=Enum.Font.Code,TextSize=11})
modelBox.FocusLost:Connect(function()
    modelId=modelBox.Text; plugin:SetSetting("LuqBrModel",modelId)
end)
local loraBox=make("TextBox",{Size=UDim2.new(1,0,0,28),BackgroundColor3=Color3.fromRGB(35,40,52),
    TextColor3=Color3.new(1,1,1),PlaceholderText="Optional Cloudflare LoRA adapter ID (Mistral LoRA base only)",
    Text=loraId,ClearTextOnFocus=false,Font=Enum.Font.Code,TextSize=10})
loraBox.FocusLost:Connect(function()
    loraId=loraBox.Text; plugin:SetSetting("LuqBrLoRA",loraId)
end)
local permissionButton=make("TextButton",{Size=UDim2.new(1,0,0,32),
    BackgroundColor3=Color3.fromRGB(61,75,110),TextColor3=Color3.new(1,1,1),
    Font=Enum.Font.GothamSemibold,TextSize=12})
local function refreshPermission()
    permissionButton.Text=permission=="always" and "Luau execution: ALWAYS ALLOW (click to reset)" or "Luau execution: ASK EVERY TIME"
end
refreshPermission()
permissionButton.MouseButton1Click:Connect(function()
    permission="ask"; plugin:SetSetting("LuqBrLuauPermission","ask"); refreshPermission()
end)
local output=make("TextBox",{Size=UDim2.new(1,0,0,220),BackgroundColor3=Color3.fromRGB(13,16,22),
    TextColor3=Color3.fromRGB(224,232,245),TextXAlignment=Enum.TextXAlignment.Left,
    TextYAlignment=Enum.TextYAlignment.Top,TextWrapped=true,ClearTextOnFocus=false,
    MultiLine=true,TextEditable=false,Font=Enum.Font.Code,TextSize=12,
    Text="Connect the API, then describe a Roblox game, feature, or 3D model."})
local promptBox=make("TextBox",{Size=UDim2.new(1,0,0,62),BackgroundColor3=Color3.fromRGB(35,40,52),
    TextColor3=Color3.new(1,1,1),PlaceholderText="Describe a game, script, or model...",
    Text="",ClearTextOnFocus=false,MultiLine=true,TextWrapped=true,Font=Enum.Font.Gotham,TextSize=13})
local actions=make("Frame",{Size=UDim2.new(1,0,0,34),BackgroundTransparency=1})
local horizontal=Instance.new("UIListLayout")
horizontal.FillDirection=Enum.FillDirection.Horizontal; horizontal.Padding=UDim.new(0,6); horizontal.Parent=actions
local function actionButton(txt)
    return make("TextButton",{Size=UDim2.new(0.2,-5,1,0),BackgroundColor3=Color3.fromRGB(54,105,174),
        TextColor3=Color3.new(1,1,1),Text=txt,Font=Enum.Font.GothamBold,TextSize=11},actions)
end
local chatButton=actionButton("CHAT")
local modelButton=actionButton("3D MODEL")
local gameButton=actionButton("BUILD GAME")
local runButton=actionButton("RUN SELECTED")
local connectButton=actionButton("CONNECT")
local function append(s) output.Text=output.Text..s end
local function modelPayload(payload) payload.model=modelId; payload.lora=loraId; return payload end
local function request(path,method,payload)
    local response=HttpService:RequestAsync({Url=apiUrl..path,Method=method or "GET",
        Headers={["Content-Type"]="application/json",["Authorization"]=apiToken~="" and ("Bearer "..apiToken) or nil},
        Body=payload and HttpService:JSONEncode(payload) or nil})
    if not response.Success then error("API HTTP "..tostring(response.StatusCode)..": "..response.Body) end
    return HttpService:JSONDecode(response.Body)
end

chatButton.MouseButton1Click:Connect(function()
    if busy then return end
    local prompt=promptBox.Text:gsub("^%s+",""):gsub("%s+$","")
    if prompt=="" then return end
    busy=true; chatButton.Text="..."
    append("\n\nYOU: "..prompt.."\nAI: ")
    local ok,err=pcall(function()
        local session=request("/v1/chat","POST",modelPayload({prompt=prompt,history=history}))
        local after,started,streamed=0,os.clock(),""
        while os.clock()-started<180 do
            local page=request("/v1/chat/"..session.sessionId.."/stream?after="..after)
            for _,chunk in ipairs(page.chunks or {}) do append(chunk); streamed=streamed..chunk; after=after+1 end
            if page.done then break end
            task.wait(0.35)
        end
        table.insert(history,{role="user",content=prompt})
        table.insert(history,{role="assistant",content=streamed})
        while #history>12 do table.remove(history,1) end
    end)
    if not ok then append("\n[Error] "..tostring(err)) end
    busy=false; chatButton.Text="CHAT"
end)

local palette={
 ["Bright blue"]="Bright blue",["Bright yellow"]="Bright yellow",["Really red"]="Really red",
 ["Earth green"]="Earth green",["Reddish brown"]="Reddish brown",["Medium stone grey"]="Medium stone grey",
 ["Dark stone grey"]="Dark stone grey",["Bright orange"]="Bright orange",
 ["Institutional white"]="Institutional white",["Gold"]="Gold"
}
local function insertBlueprint(b)
    local AssetService = game:GetService("AssetService")
    assert(type(b.vertices)=="table" and type(b.triangles)=="table","Mesh blueprint missing vertices or triangles")
    assert(#b.vertices>=3 and #b.vertices<=60000,"Vertex count outside safe limits")
    assert(#b.triangles>=1 and #b.triangles<=20000,"Triangle count outside safe limits")
    local editable=AssetService:CreateEditableMesh()
    assert(editable,"Roblox could not allocate an EditableMesh")
    local ids={}
    for i,v in ipairs(b.vertices) do
        assert(type(v)=="table" and #v==3,"Invalid vertex "..i)
        ids[i]=editable:AddVertex(Vector3.new(
            math.clamp(tonumber(v[1]) or 0,-500,500),
            math.clamp(tonumber(v[2]) or 0,-500,500),
            math.clamp(tonumber(v[3]) or 0,-500,500)))
    end
    for i,t in ipairs(b.triangles) do
        assert(type(t)=="table" and #t==3,"Invalid triangle "..i)
        local a1,a2,a3=tonumber(t[1]),tonumber(t[2]),tonumber(t[3])
        assert(a1 and a2 and a3 and ids[a1] and ids[a2] and ids[a3],"Triangle index out of range")
        editable:AddTriangle(ids[a1],ids[a2],ids[a3])
    end
    local ok,meshPart=pcall(function()
        return AssetService:CreateMeshPartAsync(Content.fromObject(editable),
            {CollisionFidelity=Enum.CollisionFidelity.Hull})
    end)
    if not ok or not meshPart then editable:Destroy(); error("Roblox mesh conversion failed: "..tostring(meshPart)) end
    meshPart.Name=b.name or "LuqBrGeneratedMesh"
    meshPart.Anchored=true
    -- Preserve the generated mesh dimensions; do not squash its bounds.
    if palette[b.color] then meshPart.BrickColor=BrickColor.new(palette[b.color]) end
    meshPart.Material=Enum.Material.SmoothPlastic
    meshPart.CFrame=CFrame.new(0,5,0)
    meshPart.Parent=workspace
    local model=Instance.new("Model")
    model.Name=b.name or "LuqBrGeneratedModel"
    meshPart.Parent=model
    model.Parent=workspace
    model:PivotTo(CFrame.new(0,5,0))
    Selection:Set({model})
    ChangeHistoryService:SetWaypoint("LuqBr AI generated polygon mesh")
    editable:Destroy()
end
modelButton.MouseButton1Click:Connect(function()
    if busy then return end
    local prompt=promptBox.Text
    if prompt=="" then return end
    busy=true; modelButton.Text="BUILDING"
    local ok,result=pcall(function() return request("/v1/model","POST",modelPayload({prompt=prompt})) end)
    if ok and result.mesh then
        local built,err=pcall(insertBlueprint,result.mesh)
        if built then append("\n[Inserted polygon mesh into Workspace: "..tostring(result.mesh.name).."]")
        else append("\n[Build error] "..tostring(err)) end
    else append("\n[Model error] "..tostring(result)) end
    busy=false; modelButton.Text="3D MODEL"
end)

local function selectedSource()
    for _,obj in ipairs(Selection:Get()) do
        if obj:IsA("Script") or obj:IsA("LocalScript") or obj:IsA("ModuleScript") then
            return obj.Source,obj.Name
        end
    end
end
local function askPermission(source)
    local shade=make("Frame",{Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.fromRGB(8,10,15),
        BackgroundTransparency=.08,ZIndex=20,Position=UDim2.new(0,0,0,0)},widget)
    local panel=make("Frame",{Size=UDim2.new(1,-24,0,250),Position=UDim2.new(0,12,.5,-125),
        BackgroundColor3=Color3.fromRGB(34,40,54),ZIndex=21},shade)
    make("TextLabel",{Size=UDim2.new(1,-20,0,48),Position=UDim2.new(0,10,0,8),
        BackgroundTransparency=1,Text="Allow generated Luau to be staged?",
        TextColor3=Color3.new(1,1,1),TextWrapped=true,Font=Enum.Font.GothamBold,TextSize=15,ZIndex=22},panel)
    make("TextLabel",{Size=UDim2.new(1,-20,0,90),Position=UDim2.new(0,10,0,58),
        BackgroundColor3=Color3.fromRGB(18,22,30),Text=source:sub(1,1800),
        TextColor3=Color3.fromRGB(220,230,245),TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,
        TextYAlignment=Enum.TextYAlignment.Top,Font=Enum.Font.Code,TextSize=10,ZIndex=22},panel)
    local answer=nil
    local function choice(txt,x,w,value)
        local b=make("TextButton",{Size=UDim2.new(w,0,0,36),Position=UDim2.new(x,0,1,-48),
            BackgroundColor3=Color3.fromRGB(55,105,170),Text=txt,TextColor3=Color3.new(1,1,1),
            Font=Enum.Font.GothamBold,TextSize=11,ZIndex=23},panel)
        b.MouseButton1Click:Connect(function() answer=value end)
    end
    choice("RUN ONCE",.04,.28,"once"); choice("ALWAYS ALLOW",.36,.34,"always"); choice("CANCEL",.74,.22,"cancel")
    while answer==nil and widget.Enabled do task.wait(.1) end
    shade:Destroy()
    return answer
end
runButton.MouseButton1Click:Connect(function()
    local source,name=selectedSource()
    if not source or source=="" then append("\nSelect a Script, LocalScript, or ModuleScript first."); return end
    local approval=permission=="always" and "always" or askPermission(source)
    if approval=="always" then permission="always"; plugin:SetSetting("LuqBrLuauPermission","always"); refreshPermission() end
    if approval~="always" and approval~="once" then return end
    local clone=Instance.new("Script"); clone.Name="LuqBrGenerated_"..tostring(name or "Script")
    clone.Source=source; clone.Parent=ServerScriptService
    ChangeHistoryService:SetWaypoint("LuqBr AI staged Luau")
    append("\n[Script copied to ServerScriptService. It runs when you start the Studio play test.]")
end)

gameButton.MouseButton1Click:Connect(function()
    if busy then return end
    local prompt=promptBox.Text
    if prompt=="" then append("\nDescribe the game you want to build first."); return end
    busy=true; gameButton.Text="GENERATING"
    local ok,result=pcall(function() return request("/v1/game","POST",modelPayload({prompt=prompt})) end)
    if not ok or not result.files then
        append("\n[Game generation error] "..tostring(ok and result.error or result))
        busy=false; gameButton.Text="BUILD GAME"; return
    end
    local preview={}
    for _,file in ipairs(result.files) do
        table.insert(preview,"-- "..tostring(file.container).."/"..tostring(file.name).."\\n"..tostring(file.source))
    end
    local approval=permission=="always" and "always" or askPermission(table.concat(preview,"\n\n"):sub(1,1800))
    if approval=="always" then permission="always"; plugin:SetSetting("LuqBrLuauPermission","always"); refreshPermission() end
    if approval=="always" or approval=="once" then
        local count=0
        for _,file in ipairs(result.files) do
            local parent
            if file.container=="StarterPlayerScripts" then parent=game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
            elseif file.container=="ReplicatedStorage" then parent=game:GetService("ReplicatedStorage")
            else parent=ServerScriptService end
            local class="Script"
            if file.kind=="module" then class="ModuleScript"
            elseif file.container=="StarterPlayerScripts" then class="LocalScript" end
            local obj=Instance.new(class)
            obj.Name=tostring(file.name or "LuqBrGenerated")
            obj.Source=tostring(file.source or "")
            obj.Parent=parent
            count=count+1
        end
        ChangeHistoryService:SetWaypoint("LuqBr AI generated game")
        append("\n[Created "..count.." game scripts. Press Play to test; inspect all generated code first.]")
    else
        append("\n[Game generation cancelled; no scripts inserted.]")
    end
    busy=false; gameButton.Text="BUILD GAME"
end)

connectButton.MouseButton1Click:Connect(function()
    if busy then return end
    busy=true; connectButton.Text="CHECKING"
    local ok,result=pcall(function() return request("/health","GET") end)
    if ok and result.ok then
        append("\n[Connected to "..tostring(result.provider or result.service).." | default model: "..tostring(result.defaultModel or modelId).."]")
        local modelsOk,models=pcall(function() return request("/v1/models","GET") end)
        if modelsOk and models.data then
            local names={}; for _,item in ipairs(models.data) do table.insert(names,item.id) end
            append("\nAvailable models: "..table.concat(names,", "))
        end
    else append("\n[Connection error] "..tostring(result)) end
    busy=false; connectButton.Text="CONNECT"
end)
openButton.Click:Connect(function() widget.Enabled=not widget.Enabled end)
