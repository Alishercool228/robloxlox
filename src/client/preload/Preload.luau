--!strict
--[[
	Optional asset preloading. Call `Preload.preload({ ... })` from a controller to
	warm up decals/sounds/meshes before they're first shown, avoiding in-game
	hitches. Kept tiny on purpose — extend with your game's asset lists.
]]

local ContentProvider = game:GetService("ContentProvider")

local Preload = {}

export type PreloadAsset = Instance | string

function Preload.preload(assets: { PreloadAsset })
	if #assets == 0 then
		return
	end

	ContentProvider:PreloadAsync(assets)
end

return Preload
