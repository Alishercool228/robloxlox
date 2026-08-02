--!strict
--[[
	Mounts the Vide UI under PlayerGui. Each screen gets its OWN ScreenGui, so
	per-screen settings — topbar inset, draw order — are fully independent.

	Screens are auto-discovered: every ModuleScript under `ui/screens/` is mounted —
	drop a file there and it appears with no edits here. A screen returns EITHER:

		-- 1. just a component  (defaults: ignoreGuiInset = true → full screen)
		return function()
			return create("Frame")({ ... })
		end

		-- 2. a component + per-screen options
		return {
			render = function()
				return create("Frame")({ ... })
			end,
			ignoreGuiInset = false, -- sit BELOW the Roblox topbar (no overlap)
			displayOrder = 10,      -- optional: higher = drawn above other screens
			mobileOnly = true,      -- optional: only mount on touch-only devices
		}

	`ignoreGuiInset = true` lets the screen draw under the Roblox topbar (overlap);
	`false` pushes its (0,0) below the topbar. Default is `true`. `mobileOnly = true`
	keeps the screen off non-touch devices entirely. Components read state from Charm
	atoms via the local `useAtom` hook. Returns a cleanup function.
]]

local Players = game:GetService("Players")

local Vide = require("@pkg/Vide")

local Logger = require("@shared/utils/Logger")
local Atom = require("@shared/state/Atom")

local log = Logger.new("App")

type ScreenComponent = () -> Instance

-- A screen module returns a component, or a table describing it + per-screen options.
export type Screen = ScreenComponent | {
	render: ScreenComponent,
	ignoreGuiInset: boolean?,
	displayOrder: number?,
	mobileOnly: boolean?,
}

type NormalizedScreen = {
	name: string,
	render: ScreenComponent,
	ignoreGuiInset: boolean,
	displayOrder: number?,
	mobileOnly: boolean,
}

-- Screens overlap the topbar unless they opt out with `ignoreGuiInset = false`.
local DEFAULT_IGNORE_INSET = true

local function collectScreens(): { NormalizedScreen }
	local screens: { NormalizedScreen } = {}
	local folder = script.Parent:FindFirstChild("screens")
	if not folder then
		return screens
	end

	for _, child in folder:GetChildren() do
		if not child:IsA("ModuleScript") then
			continue
		end

		local ok, result = pcall(require, child)
		if not ok then
			log:warn(`Screen [{child.Name}] failed to load: {tostring(result)}`)
			continue
		end

		if type(result) == "function" then
			table.insert(screens, {
				name = child.Name,
				render = result :: ScreenComponent,
				ignoreGuiInset = DEFAULT_IGNORE_INSET,
				mobileOnly = false,
			})
		elseif type(result) == "table" and type(result.render) == "function" then
			table.insert(screens, {
				name = child.Name,
				render = result.render :: ScreenComponent,
				ignoreGuiInset = if result.ignoreGuiInset == nil then DEFAULT_IGNORE_INSET else result.ignoreGuiInset,
				displayOrder = result.displayOrder,
				mobileOnly = result.mobileOnly == true,
			})
		else
			log:warn(`Screen [{child.Name}] must return a component function, or a table with a 'render' function`)
		end
	end

	return screens
end

local function mountApp(): () -> ()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local unmounts: { () -> () } = {}
	for _, screen in collectScreens() do
		-- Mobile-only screens never mount on non-touch devices.
		if screen.mobileOnly and not Atom.isMobile() then
			continue
		end

		-- Own ScreenGui per screen → independent inset / draw order.
		local screenGui = Instance.new("ScreenGui")
		screenGui.Name = screen.name
		screenGui.ResetOnSpawn = false
		screenGui.IgnoreGuiInset = screen.ignoreGuiInset
		screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		if screen.displayOrder ~= nil then
			screenGui.DisplayOrder = screen.displayOrder
		end
		screenGui.Parent = playerGui

		-- One Vide root per screen: its atom subscriptions (and any Vide.cleanup)
		-- tear down with the screen.
		local unmount = Vide.mount(screen.render, screenGui)
		table.insert(unmounts, function()
			unmount()
			screenGui:Destroy()
		end)
	end

	log:info(`UI mounted ({#unmounts} screen(s))`)

	return function()
		for _, cleanup in unmounts do
			cleanup()
		end
	end
end

return mountApp
