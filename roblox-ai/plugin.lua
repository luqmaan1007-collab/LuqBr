-- LuqBr AI Studio helper plugin.
-- Generate with the local browser UI at http://127.0.0.1:8765, then paste code or mesh JSON here.
local Selection = game:GetService("Selection")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local AssetService = game:GetService("AssetService")
local toolbar = plugin:CreateToolbar("LuqBr AI")
local button = toolbar:CreateButton("OpenLuqBrAI", "Open LuqBr AI Paste Helper", "rbxassetid://4458901886")
local widget = plugin:CreateDockWidgetPluginGui("LuqBrAIPasteHelper",
    DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, true, false, 470, 650, 340, 420))
widget.Title = "LuqBr AI — Paste Helper"

local root = Instance.new("Frame")
root.Size = UDim2.fromScale(1,1)
root.BackgroundColor3 = Color3.fromRGB(20,23,31)
root.Parent = widget
local pad = Instance.new("UIPadding")
pad.PaddingTop=UDim.new(0,12); pad.PaddingBottom=UDim.new(0,12)
pad.PaddingLeft=UDim.new(0,12); pad.PaddingRight=UDim.new(0,12); pad.Parent=root
local layout=Instance.new("UIListLayout")
layout.Padding=UDim.new(0,8); layout.SortOrder=Enum.SortOrder.LayoutOrder; layout.Parent=root

local function make(class,props)
    local obj=Instance.new(class)
    for k,v in pairs(props) do obj[k]=v end
    obj.Parent=root
    return obj
end
local title=make("TextLabel",{Size=UDim2.new(1,0,0,34),BackgroundTransparency=1,
    Text="LuqBr AI Studio Helper",TextColor3=Color3.fromRGB(240,245,255),
    Font=Enum.Font.GothamBold,TextSize=18,TextXAlignment=Enum.TextXAlignment.Left})
local info=make("TextLabel",{Size=UDim2.new(1,0,0,54),BackgroundTransparency=1,
    Text="1. Open http://127.0.0.1:8765 in your Mac browser. 2. Generate code. 3. Copy a script and paste it below.",
    TextColor3=Color3.fromRGB(175,190,213),TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,
    Font=Enum.Font.Gotham,TextSize=12})
local mode="Script"
local modeButton=make("TextButton",{Size=UDim2.new(1,0,0,34),BackgroundColor3=Color3.fromRGB(54,85,130),
    TextColor3=Color3.new(1,1,1),Text="Target: Script → ServerScriptService",
    Font=Enum.Font.GothamBold,TextSize=12})
local input=make("TextBox",{Size=UDim2.new(1,0,0,300),BackgroundColor3=Color3.fromRGB(10,14,22),
    TextColor3=Color3.fromRGB(230,237,248),PlaceholderText="Paste generated Luau code here…",
    Text="",ClearTextOnFocus=false,MultiLine=true,TextWrapped=false,
    TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,
    Font=Enum.Font.Code,TextSize=12})
local stage=make("TextButton",{Size=UDim2.new(1,0,0,38),BackgroundColor3=Color3.fromRGB(55,135,105),
    TextColor3=Color3.new(1,1,1),Text="STAGE SCRIPT (does not start Play)",
    Font=Enum.Font.GothamBold,TextSize=12})
local mesh=make("TextButton",{Size=UDim2.new(1,0,0,38),BackgroundColor3=Color3.fromRGB(63,100,170),
    TextColor3=Color3.new(1,1,1),Text="INSERT 3D MESH JSON",
    Font=Enum.Font.GothamBold,TextSize=12})
local status=make("TextLabel",{Size=UDim2.new(1,0,0,55),BackgroundTransparency=1,
    Text="No connection from this plugin is needed. The browser communicates with your Mac API.",
    TextColor3=Color3.fromRGB(175,190,213),TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,
    Font=Enum.Font.Gotham,TextSize=12})

local modes={
    {name="Script",target="ServerScriptService",class="Script"},
    {name="LocalScript",target="StarterPlayerScripts",class="LocalScript"},
    {name="ModuleScript",target="ReplicatedStorage",class="ModuleScript"},
}
local modeIndex=1
modeButton.MouseButton1Click:Connect(function()
    modeIndex=modeIndex%#modes+1
    local item=modes[modeIndex]
    mode=item.name
    modeButton.Text="Target: "..item.name.." → "..item.target
end)

stage.MouseButton1Click:Connect(function()
    local source=input.Text
    if source:gsub("%s","")=="" then status.Text="Paste generated Luau code first."; return end
    local item=modes[modeIndex]
    local parent
    if item.target=="StarterPlayerScripts" then
        parent=game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
    else
        parent=game:GetService(item.target)
    end
    local obj=Instance.new(item.class)
    obj.Name="LuqBrGenerated"
    local ok,err=pcall(function() obj.Source=source end)
    if not ok then obj:Destroy(); status.Text="Could not set script source: "..tostring(err); return end
    obj.Parent=parent
    Selection:Set({obj})
    ChangeHistoryService:SetWaypoint("LuqBr AI staged "..item.name)
    status.Text="Staged "..item.name.." in "..item.target..". Review it in Explorer and the Script Editor before pressing Play."
end)

mesh.MouseButton1Click:Connect(function()
    local ok,data=pcall(function() return game:GetService("HttpService"):JSONDecode(input.Text) end)
    if not ok or type(data)~="table" then status.Text="Invalid JSON. Paste the complete mesh JSON from the browser."; return end
    local vertices,triangles=data.vertices,data.triangles
    if type(vertices)~="table" or type(triangles)~="table" or #vertices<3 or #vertices>12000 or #triangles<1 or #triangles>20000 then
        status.Text="Mesh geometry is missing or exceeds supported limits."; return
    end
    local editable
    local success,result=pcall(function()
        editable=AssetService:CreateEditableMesh()
        assert(editable,"Roblox could not allocate an EditableMesh")
        local ids={}
        for i,v in ipairs(vertices) do
            assert(type(v)=="table" and #v==3,"Invalid vertex "..i)
            ids[i]=editable:AddVertex(Vector3.new(
                math.clamp(tonumber(v[1]) or 0,-100,100),
                math.clamp(tonumber(v[2]) or 0,-100,100),
                math.clamp(tonumber(v[3]) or 0,-100,100)))
        end
        for i,t in ipairs(triangles) do
            assert(type(t)=="table" and #t==3,"Invalid triangle "..i)
            local a,b,c=tonumber(t[1]),tonumber(t[2]),tonumber(t[3])
            assert(a and b and c and ids[a] and ids[b] and ids[c],"Triangle index out of range")
            editable:AddTriangle(ids[a],ids[b],ids[c])
        end
        local part=AssetService:CreateMeshPartAsync(Content.fromObject(editable),
            {CollisionFidelity=Enum.CollisionFidelity.Hull})
        assert(part,"Mesh conversion failed")
        part.Name=tostring(data.name or "LuqBrGeneratedMesh"):sub(1,60)
        part.Anchored=true
        part.Material=Enum.Material.SmoothPlastic
        pcall(function() part.BrickColor=BrickColor.new(tostring(data.color or "Medium stone grey")) end)
        part.CFrame=CFrame.new(0,5,0)
        local model=Instance.new("Model")
        model.Name=part.Name
        part.Parent=model
        model.Parent=workspace
        model:PivotTo(CFrame.new(0,5,0))
        Selection:Set({model})
        ChangeHistoryService:SetWaypoint("LuqBr AI inserted mesh")
        return model
    end)
    if editable then editable:Destroy() end
    if success then status.Text="Inserted "..tostring(result.Name).." into Workspace. Check the model before publishing."
    else status.Text="Mesh import failed: "..tostring(result) end
end)

button.Click:Connect(function() widget.Enabled=not widget.Enabled end)
