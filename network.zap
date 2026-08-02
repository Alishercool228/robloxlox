opt server_output = "src/server/Network.luau"
opt client_output = "src/client/Network.luau"

-- Networking schema for Zap (https://zap.redblox.dev).
-- Edit this file, then run `zap network.zap` (the dev/build pipeline does this for
-- you) to regenerate the typed Network modules. Both generated files are committed.

-- Base primitive: a transient server -> client message for toasts / feedback.
-- Add your own events below; the schema must stay non-empty so codegen runs.
event Notify = {
	from: Server,
	type: Reliable,
	call: SingleSync,
	data: string.utf8,
}
