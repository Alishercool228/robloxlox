--!strict
--[[
	Global, genre-agnostic game configuration.

	Per-feature tuning lives in sibling files (e.g. a ShopConfig next to this one).
	Prefer adding a config entry over hardcoding
	values. Keep everything JSON-safe if it might ever be persisted.
]]

local GameConfig = {
	-- Display name; also stamped by scripts/init_game.luau.
	GameName = "Template",
}

return GameConfig
