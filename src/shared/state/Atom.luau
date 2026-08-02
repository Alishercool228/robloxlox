--!strict
--[[
	Central client-side reactive store, built on Charm atoms.

	Read in Vide UI via the local `useAtom` hook (src/client/ui/useAtom). The server
	owns authoritative state and replicates it (through DataService and/or Zap);
	controllers wire those updates into the setters, and the UI re-renders
	automatically.

		Atom.isMobile()        -- read
		Atom.isMobile(true)    -- set
]]

local Charm = require("@pkg/Charm")

local Atom = {
	-- True on touch-only devices; drives responsive UI.
	isMobile = Charm.atom(false),
}

return Atom
