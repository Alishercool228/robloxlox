--!strict
--[[
	Shared Vide UI helpers used by Figma → Roblox generated screens.

	The Figma → Roblox plugin (Vide target) used to inline these helpers into the
	top of EVERY generated screen, so the same functions were copy-pasted across
	all UI files. They now live here once; generated screens pull them in with:

		local VideUtil = require("@shared/utils/VideUtil")
		local attachAutoScale = VideUtil.attachAutoScale
		local attachPixelAutoScale = VideUtil.attachPixelAutoScale

	The call sites stay identical (`attachAutoScale(...)`), only the definition is
	shared. These are plain functions / Vide actions — call the action-returning
	ones inside a `create` props table like any other Vide action.
]]

local Vide = require("@pkg/Vide")

local action = Vide.action
local cleanup = Vide.cleanup

local VideUtil = {}

-- Subscribes to a GuiObject's AbsoluteSize and emits the uniform scale needed
-- to fit the design (width × height) into it.
function VideUtil.attachAutoScale(designWidth: number, designHeight: number, scale: (number) -> ())
	return action(function(instance: Instance)
		if not instance:IsA("GuiObject") then
			return
		end
		local function update()
			local size = instance.AbsoluteSize
			if size.X <= 0 or size.Y <= 0 then
				return
			end
			scale(math.min(size.X / designWidth, size.Y / designHeight))
		end
		update()
		local conn = instance:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
		cleanup(function()
			conn:Disconnect()
		end)
	end)
end

-- Walks the root's descendants on mount, remembers each UIStroke and UICorner's
-- design pixel value, and rescales them whenever the root's AbsoluteSize changes.
-- Children added later via DescendantAdded are picked up automatically. Uses
-- target.AbsoluteSize so it works both under a ScreenGui (size ≈ viewport) and
-- inside a storybook preview pane (size = preview frame).
function VideUtil.attachPixelAutoScale(designWidth: number)
	return action(function(target: Instance)
		if not target:IsA("GuiObject") then
			return
		end

		local strokes: { [UIStroke]: number } = {} -- UIStroke -> original Thickness
		local corners: { [UICorner]: UDim } = {} -- UICorner -> original CornerRadius (UDim)
		local function register(child: Instance)
			if child:IsA("UIStroke") and not strokes[child] then
				strokes[child] = child.Thickness
			elseif child:IsA("UICorner") and not corners[child] then
				corners[child] = child.CornerRadius
			end
		end
		local function applyScale()
			local size = target.AbsoluteSize
			if size.X <= 0 then
				return
			end
			local factor = size.X / designWidth
			for stroke, original in pairs(strokes) do
				if stroke.Parent then
					stroke.Thickness = original * factor
				else
					strokes[stroke] = nil
				end
			end
			for corner, original in pairs(corners) do
				if corner.Parent then
					-- Preserve any Scale component, scale the Offset.
					corner.CornerRadius = UDim.new(original.Scale, original.Offset * factor)
				else
					corners[corner] = nil
				end
			end
		end

		for _, descendant in pairs(target:GetDescendants()) do
			register(descendant)
		end
		local addedConn = target.DescendantAdded:Connect(function(d)
			register(d)
			applyScale()
		end)
		local sizeConn = target:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyScale)
		applyScale()

		cleanup(function()
			addedConn:Disconnect()
			sizeConn:Disconnect()
		end)
	end)
end

-- Connects a callback to a GuiButton's Activated event, cleaned up with the scope.
function VideUtil.onActivated(callback: (...any) -> ())
	return action(function(instance: Instance)
		if not instance:IsA("GuiButton") then
			return
		end

		local connection = instance.Activated:Connect(callback)
		cleanup(function()
			connection:Disconnect()
		end)
	end)
end

-- Drives a custom scrollbar track/thumb from a sibling ScrollingFrame's canvas
-- metrics. `thumbName` empty → the track itself is the thumb.
function VideUtil.customScrollbar(scrollerName: string, trackName: string, thumbName: string, axis: string)
	return action(function(wrapper: Instance)
		local connections: { RBXScriptConnection } = {}

		cleanup(function()
			for _, connection in ipairs(connections) do
				connection:Disconnect()
			end
		end)

		task.defer(function()
			local scrollerInstance = wrapper:FindFirstChild(scrollerName, true)
			local trackInstance = wrapper:FindFirstChild(trackName, true)
			if
				not scrollerInstance
				or not trackInstance
				or not scrollerInstance:IsA("ScrollingFrame")
				or not trackInstance:IsA("GuiObject")
			then
				return
			end

			local scroller = scrollerInstance :: ScrollingFrame
			local track = trackInstance :: GuiObject
			local thumb: GuiObject = track
			if thumbName ~= "" then
				local foundThumb = track:FindFirstChild(thumbName, true)
				if foundThumb and foundThumb:IsA("GuiObject") then
					thumb = foundThumb
				end
			end

			local function update()
				local window = scroller.AbsoluteWindowSize
				local canvas = scroller.AbsoluteCanvasSize
				local position = scroller.CanvasPosition

				if axis == "x" then
					local viewport = math.max(window.X, 1)
					local total = math.max(canvas.X, viewport)
					local trackLength = math.max(track.AbsoluteSize.X, 1)
					local ratio = math.clamp(viewport / total, 0, 1)
					local thumbLength = math.max(8, trackLength * ratio)
					local maxCanvas = math.max(total - viewport, 1)
					local progress = math.clamp(position.X / maxCanvas, 0, 1)
					local maxTravel = math.max(trackLength - thumbLength, 0)
					thumb.Size = UDim2.new(0, thumbLength, thumb.Size.Y.Scale, thumb.Size.Y.Offset)
					thumb.Position = UDim2.new(0, maxTravel * progress, thumb.Position.Y.Scale, thumb.Position.Y.Offset)
					track.Visible = total > viewport + 1
				else
					local viewport = math.max(window.Y, 1)
					local total = math.max(canvas.Y, viewport)
					local trackLength = math.max(track.AbsoluteSize.Y, 1)
					local ratio = math.clamp(viewport / total, 0, 1)
					local thumbLength = math.max(8, trackLength * ratio)
					local maxCanvas = math.max(total - viewport, 1)
					local progress = math.clamp(position.Y / maxCanvas, 0, 1)
					local maxTravel = math.max(trackLength - thumbLength, 0)
					thumb.Size = UDim2.new(thumb.Size.X.Scale, thumb.Size.X.Offset, 0, thumbLength)
					thumb.Position = UDim2.new(thumb.Position.X.Scale, thumb.Position.X.Offset, 0, maxTravel * progress)
					track.Visible = total > viewport + 1
				end
			end

			table.insert(connections, scroller:GetPropertyChangedSignal("CanvasPosition"):Connect(update))
			table.insert(connections, scroller:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(update))
			table.insert(connections, scroller:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(update))
			table.insert(connections, track:GetPropertyChangedSignal("AbsoluteSize"):Connect(update))
			update()
		end)
	end)
end

-- Lerps a base transparency toward fully opaque as `progress` goes 0 → 1.
function VideUtil.fadeTransparency(baseTransparency: number, progress: number): number
	return 1 - ((1 - baseTransparency) * progress)
end

-- Signed t: positive = lighten toward white, negative = darken toward black.
function VideUtil.tintColor(base: Color3, t: number): Color3
	if t > 0 then
		return base:Lerp(Color3.fromRGB(255, 255, 255), math.min(1, t))
	elseif t < 0 then
		return base:Lerp(Color3.fromRGB(0, 0, 0), math.min(1, -t))
	end
	return base
end

-- Returns a function that defers a spring's goal change out of the current frame.
function VideUtil.startAnimation(goal: number)
	return function(spring: any)
		task.defer(function()
			spring:setGoal(goal)
		end)
	end
end

return VideUtil
