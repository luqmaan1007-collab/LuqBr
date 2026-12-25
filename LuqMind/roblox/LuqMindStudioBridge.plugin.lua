local HttpService = game:GetService("HttpService")
local Selection = game:GetService("Selection")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local toolbar = plugin:CreateToolbar("LuqMind")
local openButton = toolbar:CreateButton("LuqMindBridge", "Open the LuqMind Studio bridge", "")
local widgetInfo = DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 360, 460, 300, 300)
local widget = plugin:CreateDockWidgetPluginGui("LuqMindStudioBridge", widgetInfo)
widget.Title = "LuqMind Studio Bridge"

local root = Instance.new("Frame")
root.Size = UDim2.fromScale(1, 1)
root.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
root.Parent = widget
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 8)
layout.Parent = root
local function field(placeholder, value, height)
    local box = Instance.new("TextBox")
    box.Size = UDim2.new(1, -16, 0, height or 34)
    box.Position = UDim2.fromOffset(8, 0)
    box.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
    box.TextColor3 = Color3.new(1, 1, 1)
    box.PlaceholderText = placeholder
    box.Text = value or ""
    box.ClearTextOnFocus = false
    box.Parent = root
    return box
end
local endpoint = field("Gateway URL, e.g. http://127.0.0.1:8765", plugin:GetSetting("gateway") or "")
local apiKey = field("LuqMind API key", "")
local prompt = field("Describe a scene for Roblox Studio", "", 90)
local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -16, 0, 54)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.fromRGB(210, 210, 210)
status.TextWrapped = true
status.Text = "Connect to your LuqMind gateway. Enable HTTP requests in Studio settings."
status.Parent = root

local function button(label, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -16, 0, 36)
    b.BackgroundColor3 = Color3.fromRGB(55, 55, 55)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Text = label
    b.Parent = root
    b.Activated:Connect(callback)
end

local function makePart(spec)
    local part = Instance.new("Part")
    part.Name = tostring(spec.name or "LuqMindPart")
    part.Anchored = spec.anchored ~= false
    local size = spec.size or {spec.sx or 4, spec.sy or 2, spec.sz or 4}
    local position = spec.position or {spec.x or 0, spec.y or 4, spec.z or 0}
    part.Size = Vector3.new(math.clamp(tonumber(size[1]) or 4, 0.2, 512), math.clamp(tonumber(size[2]) or 2, 0.2, 512), math.clamp(tonumber(size[3]) or 4, 0.2, 512))
    part.Position = Vector3.new(tonumber(position[1]) or 0, tonumber(position[2]) or 4, tonumber(position[3]) or 0)
    local rotation = spec.rotation or {0, 0, 0}
    part.Orientation = Vector3.new(tonumber(rotation[1]) or 0, tonumber(rotation[2]) or 0, tonumber(rotation[3]) or 0)
    local shapes = {Block = Enum.PartType.Block, Ball = Enum.PartType.Ball, Cylinder = Enum.PartType.Cylinder, Wedge = Enum.PartType.Wedge}
    part.Shape = shapes[spec.shape or "Block"] or Enum.PartType.Block
    local color = spec.color or {0.5, 0.5, 0.5}
    part.Color = Color3.new(math.clamp(tonumber(color[1]) or 0.5, 0, 1), math.clamp(tonumber(color[2]) or 0.5, 0, 1), math.clamp(tonumber(color[3]) or 0.5, 0, 1))
    local material = Enum.Material:FindFirstChild(tostring(spec.material or "SmoothPlastic"))
    part.Material = material or Enum.Material.SmoothPlastic
    part.Parent = workspace
    return part
end

button("Create scene from prompt", function()
    local base = endpoint.Text:gsub("/+$", "")
    if base == "" or apiKey.Text == "" or prompt.Text == "" then
        status.Text = "Enter gateway URL, API key and a scene prompt."
        return
    end
    plugin:SetSetting("gateway", base)
    local ok, response = pcall(function()
        return HttpService:RequestAsync({
            Url = base .. "/v1/roblox/scene",
            Method = "POST",
            Headers = {["Content-Type"] = "application/json", ["Authorization"] = "Bearer " .. apiKey.Text},
            Body = HttpService:JSONEncode({prompt = prompt.Text})
        })
    end)
    if not ok or not response.Success then
        status.Text = "Gateway request failed. Check URL, API key, network access and server CORS/HTTP settings."
        return
    end
    local payload = HttpService:JSONDecode(response.Body)
    local scene = payload.scene or payload
    local items = scene.parts or scene.instances or {}
    if #items == 0 then
        status.Text = "No parts were returned. Use the LuqMind web app to create a scene package, then import its scene JSON."
        return
    end
    local created = {}
    local waypoint = ChangeHistoryService:TryBeginRecording("LuqMind Scene Import")
    for _, spec in ipairs(items) do
        if typeof(spec) == "table" then
            table.insert(created, makePart(spec))
        end
    end
    if waypoint then
        ChangeHistoryService:FinishRecording(waypoint, Enum.FinishRecordingOperation.Commit)
    end
    Selection:Set(created)
    status.Text = "Inserted " .. tostring(#created) .. " parts. Undo is available in Studio."
end)

button("Import scene JSON", function()
    local raw = prompt.Text
    local ok, scene = pcall(function() return HttpService:JSONDecode(raw) end)
    if not ok then
        status.Text = "Paste a valid scene JSON object into the prompt field."
        return
    end
    local items = scene.parts or scene.instances or {}
    local created = {}
    local waypoint = ChangeHistoryService:TryBeginRecording("LuqMind JSON Import")
    for _, spec in ipairs(items) do
        if typeof(spec) == "table" then table.insert(created, makePart(spec)) end
    end
    if waypoint then ChangeHistoryService:FinishRecording(waypoint, Enum.FinishRecordingOperation.Commit) end
    Selection:Set(created)
    status.Text = "Imported " .. tostring(#created) .. " parts."
end)

openButton.Click:Connect(function()
    widget.Enabled = not widget.Enabled
end)
