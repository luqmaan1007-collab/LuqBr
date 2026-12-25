local HttpService = game:GetService("HttpService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Selection = game:GetService("Selection")
local toolbar = plugin:CreateToolbar("LuqMind")
local openButton = toolbar:CreateButton("LuqMind Bridge", "Connect LuqMind AI to this Studio session", "rbxassetid://4458901886")
local widgetInfo = DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 360, 420, 300, 260)
local widget = plugin:CreateDockWidgetPluginGui("LuqMindStudioBridge", widgetInfo)
widget.Title = "LuqMind Studio Bridge"

local root = Instance.new("Frame")
root.Size = UDim2.fromScale(1, 1)
root.BackgroundColor3 = Color3.fromRGB(20, 20, 22)
root.Parent = widget

local function label(text, y, height)
    local item = Instance.new("TextLabel")
    item.Position = UDim2.fromOffset(12, y)
    item.Size = UDim2.new(1, -24, 0, height or 24)
    item.BackgroundTransparency = 1
    item.TextColor3 = Color3.fromRGB(240, 240, 240)
    item.TextXAlignment = Enum.TextXAlignment.Left
    item.TextWrapped = true
    item.Font = Enum.Font.Gotham
    item.TextSize = 13
    item.Text = text
    item.Parent = root
    return item
end

local function input(placeholder, y, default)
    local item = Instance.new("TextBox")
    item.Position = UDim2.fromOffset(12, y)
    item.Size = UDim2.new(1, -24, 0, 34)
    item.BackgroundColor3 = Color3.fromRGB(37, 37, 40)
    item.TextColor3 = Color3.fromRGB(245, 245, 245)
    item.PlaceholderColor3 = Color3.fromRGB(150, 150, 150)
    item.PlaceholderText = placeholder
    item.Text = default or ""
    item.ClearTextOnFocus = false
    item.Font = Enum.Font.Code
    item.TextSize = 12
    item.Parent = root
    return item
end

local function button(text, y)
    local item = Instance.new("TextButton")
    item.Position = UDim2.fromOffset(12, y)
    item.Size = UDim2.new(1, -24, 0, 34)
    item.BackgroundColor3 = Color3.fromRGB(235, 235, 235)
    item.TextColor3 = Color3.fromRGB(15, 15, 15)
    item.Font = Enum.Font.GothamBold
    item.TextSize = 13
    item.Text = text
    item.Parent = root
    return item
end

label("Connect to your LuqMind API. Enable Studio HTTP requests in Game Settings > Security.", 10, 48)
local endpoint = input("API base URL", 64, "http://127.0.0.1:8000")
local apiKey = input("LuqMind API key", 106, "")
local connect = button("Connect", 150)
local status = label("Disconnected", 192, 34)
local polling = false
local generatedFolder

local function request(path, method, body)
    local response = HttpService:RequestAsync({
        Url = endpoint.Text:gsub("/+$", "") .. path,
        Method = method,
        Headers = {["Content-Type"] = "application/json", ["Authorization"] = "Bearer " .. apiKey.Text},
        Body = body and HttpService:JSONEncode(body) or nil
    })
    if not response.Success then error("LuqMind API returned HTTP " .. tostring(response.StatusCode)) end
    return response.Body ~= "" and HttpService:JSONDecode(response.Body) or {}
end

local function applyJob(job)
    local command = job.command
    if command.type == "clear_generated" then
        if generatedFolder then generatedFolder:Destroy() generatedFolder = nil end
        return {ok = true, message = "Generated folder cleared"}
    end
    if command.type ~= "create_parts" then error("Unsupported command") end
    local folder = Instance.new("Folder")
    folder.Name = "LuqMindGenerated"
    local made = {}
    local shapes = {Block = Enum.PartType.Block, Ball = Enum.PartType.Ball, Cylinder = Enum.PartType.Cylinder, Wedge = Enum.PartType.Wedge}
    for _, spec in ipairs(command.parts) do
        local part = Instance.new("Part")
        part.Shape = shapes[spec.shape] or Enum.PartType.Block
        part.Name = tostring(spec.name or "LuqMindPart")
        part.Size = Vector3.new(spec.size[1], spec.size[2], spec.size[3])
        part.Position = Vector3.new(spec.position[1], spec.position[2], spec.position[3])
        part.Color = Color3.new(spec.color[1], spec.color[2], spec.color[3])
        part.Anchored = true
        local materialOk, material = pcall(function() return Enum.Material[spec.material] end)
        part.Material = materialOk and material or Enum.Material.SmoothPlastic
        part.Parent = folder
        table.insert(made, part)
    end
    ChangeHistoryService:SetWaypoint("Before LuqMind generation")
    if generatedFolder then generatedFolder:Destroy() end
    folder.Parent = workspace
    generatedFolder = folder
    Selection:Set(made)
    ChangeHistoryService:SetWaypoint("LuqMind generated objects")
    return {ok = true, message = "Inserted " .. tostring(#made) .. " objects into Workspace"}
end

local function startPolling()
    if polling then return end
    polling = true
    status.Text = "Connected. Waiting for AI commands..."
    task.spawn(function()
        while polling do
            local ok, response = pcall(request, "/v1/roblox/bridge/next", "GET")
            if ok and response.job then
                local job = response.job
                local applied, result = pcall(applyJob, job)
                pcall(request, "/v1/roblox/bridge/result", "POST", {job_id = job.id, result = applied and result or {ok = false, message = tostring(result)}})
                status.Text = applied and result.message or ("Command failed: " .. tostring(result))
            elseif not ok then
                status.Text = "Connection error: " .. tostring(response)
                task.wait(4)
            end
            task.wait(1.5)
        end
    end)
end

connect.MouseButton1Click:Connect(function()
    if polling then
        polling = false
        connect.Text = "Connect"
        status.Text = "Disconnected"
        return
    end
    local ok, result = pcall(request, "/v1/roblox/permissions", "GET")
    if not ok then status.Text = "Could not connect: " .. tostring(result) return end
    connect.Text = "Disconnect"
    startPolling()
end)

openButton.Click:Connect(function()
    widget.Enabled = not widget.Enabled
end)
