--!strict
--[[
	Runs in ReplicatedFirst, before the main client. Replaces the default Roblox
	loading screen with a minimal one and clears it once the client finishes
	loading.
	Keep this lightweight — it loads before almost everything else.
]]

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")

local CLIENT_LOAD_TIMEOUT_SECONDS = 60

-- The project maps this folder both to ReplicatedFirst and (as a child of the
-- main client) into PlayerScripts. Only the ReplicatedFirst copy should run.
if script.Parent ~= ReplicatedFirst then
	return
end

ReplicatedFirst:RemoveDefaultLoadingScreen()

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screen = Instance.new("ScreenGui")
screen.Name = "LoadingScreen"
screen.IgnoreGuiInset = true
screen.DisplayOrder = 1000
screen.ResetOnSpawn = false

local background = Instance.new("Frame")
background.Size = UDim2.fromScale(1, 1)
background.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
background.BorderSizePixel = 0
background.Parent = screen

local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(1, 1)
label.BackgroundTransparency = 1
label.Text = "Loading..."
label.TextColor3 = Color3.fromRGB(235, 235, 235)
label.TextSize = 28
label.FontFace = Font.fromEnum(Enum.Font.GothamMedium)
label.Parent = background

screen.Parent = playerGui

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local clientLoadComplete = ReplicatedFirst:GetAttribute("ClientLoadComplete") == true
local clientLoadConnection: RBXScriptConnection? = nil

if not clientLoadComplete then
	clientLoadConnection = ReplicatedFirst:GetAttributeChangedSignal("ClientLoadComplete"):Connect(function()
		clientLoadComplete = ReplicatedFirst:GetAttribute("ClientLoadComplete") == true
	end)

	local startTime = os.clock()
	while not clientLoadComplete and os.clock() - startTime < CLIENT_LOAD_TIMEOUT_SECONDS do
		task.wait(0.1)
	end
end

if clientLoadConnection then
	clientLoadConnection:Disconnect()
end

task.wait(0.25)
screen:Destroy()
