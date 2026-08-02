--!strict
--[[
	Vide ↔ Charm bridge: subscribe to a Charm atom (or selector) and get back a
	Vide *source* that tracks it.

		local coins = useAtom(Atom.coins)  -- coins() reads the current value
		create("TextLabel")({ Text = function() return tostring(coins()) end })

	Why a local hook instead of `vide-charm`? `vide-charm` pins `Vide ^0.3`, but this
	template (and `vide-ripple`) use `Vide 0.4`. Wally then installs TWO copies of
	Vide, and vide-charm registers its cleanup against the 0.3 copy while our reactive
	scope lives in the 0.4 copy — hence the runtime error "cannot cleanup outside a
	stable or reactive scope". Going through the template's single Vide (`@pkg/Vide`)
	keeps `source` and `cleanup` in the same scope.

	Call this only from within a Vide reactive scope (i.e. inside a component mounted
	via `Vide.mount` / `Vide.root`), so the subscription is torn down with the scope.
]]

local Vide = require("@pkg/Vide")
local Charm = require("@pkg/Charm")

local function useAtom<State>(atomOrSelector: () -> State): () -> State
	local state = Vide.source(atomOrSelector())

	local unsubscribe = Charm.subscribe(atomOrSelector, function(value)
		-- Defer the source update out of Charm's notification (matches vide-charm).
		task.spawn(state :: (State) -> State, value)
	end)

	Vide.cleanup(unsubscribe)

	return state
end

return useAtom
