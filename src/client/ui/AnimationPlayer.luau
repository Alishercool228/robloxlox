--!strict

local RunService = game:GetService("RunService")

export type Source<T> = (T?) -> T

export type TweenOptions = {
	duration: number?,
	easing: string?,
}

export type PulseOptions = TweenOptions & {
	from: number?,
	to: number?,
	settle: number?,
}

export type FlashOptions = TweenOptions & {
	from: Color3?,
	to: Color3?,
	hold: number?,
}

export type ShakeOptions = {
	amount: number?,
	duration: number?,
	steps: number?,
}

export type PopSwapOptions = {
	color: Color3?,
	down: number?,
	up: number?,
	durationIn: number?,
	durationOut: number?,
	durationSettle: number?,
}

export type Player = {
	cancel: () -> (),
	isCancelled: () -> boolean,
	wait: (duration: number) -> boolean,
	tween: <T>(sourceValue: Source<T>, from: T, to: T, options: TweenOptions?) -> boolean,
	to: <T>(sourceValue: Source<T>, to: T, options: TweenOptions?) -> boolean,
	set: <T>(sourceValue: Source<T>, value: T) -> boolean,
	sequence: (steps: { () -> () }) -> boolean,
	parallel: (steps: { () -> () }) -> boolean,
	count: (sourceValue: Source<number>, to: number, options: TweenOptions?) -> boolean,
	flash: (sourceValue: Source<Color3>, color: Color3, options: FlashOptions?) -> boolean,
	pulse: (scale: Source<number>, options: PulseOptions?) -> boolean,
	squash: (scale: Source<number>, options: PulseOptions?) -> boolean,
	wiggle: (rotation: Source<number>, options: ShakeOptions?) -> boolean,
	nudge: (position: Source<UDim2>, offset: UDim2, options: TweenOptions?) -> boolean,
	fade: (transparency: Source<number>, to: number, options: TweenOptions?) -> boolean,
	breathe: (scale: Source<number>, options: PulseOptions?) -> boolean,
	popSwap: (scale: Source<number>, onSwap: () -> (), tint: Source<Color3>?, options: PopSwapOptions?) -> boolean,
	attention: (scale: Source<number>, rotation: Source<number>?) -> boolean,
	feedback: (
		scale: Source<number>,
		rotation: Source<number>,
		textTint: Source<Color3>?,
		iconTint: Source<Color3>?,
		direction: number,
		color: Color3
	) -> boolean,
}

type Token = {
	cancelled: boolean,
}

local AnimationPlayer = {}

local EASINGS = {}
local DEFAULT_TOKEN: Token = {
	cancelled = false,
}

function EASINGS.linear(alpha: number): number
	return alpha
end

function EASINGS.inQuad(alpha: number): number
	return alpha * alpha
end

function EASINGS.outQuad(alpha: number): number
	return 1 - (1 - alpha) * (1 - alpha)
end

function EASINGS.inOutQuad(alpha: number): number
	return if alpha < 0.5 then 2 * alpha * alpha else 1 - ((-2 * alpha + 2) ^ 2) / 2
end

function EASINGS.outCubic(alpha: number): number
	return 1 - (1 - alpha) ^ 3
end

function EASINGS.backOut(alpha: number): number
	local c1 = 1.70158
	local c3 = c1 + 1

	return 1 + c3 * (alpha - 1) ^ 3 + c1 * (alpha - 1) ^ 2
end

function EASINGS.backIn(alpha: number): number
	local c1 = 1.70158
	local c3 = c1 + 1

	return c3 * alpha ^ 3 - c1 * alpha ^ 2
end

function EASINGS.softBounce(alpha: number): number
	if alpha < 0.55 then
		return EASINGS.outCubic(alpha / 0.55) * 1.08
	end

	return 1.08 - EASINGS.outQuad((alpha - 0.55) / 0.45) * 0.08
end

local function readSource<T>(sourceValue: Source<T>): T
	return sourceValue()
end

local function writeSource<T>(sourceValue: Source<T>, value: T)
	sourceValue(value)
end

local function resolveEasing(easing: string?): (number) -> number
	return EASINGS[easing or "outCubic"] or EASINGS.outCubic
end

local function resolveDuration(duration: number?, fallback: number): number
	return math.max(duration or fallback, 0.001)
end

local function lerpNumber(from: number, to: number, alpha: number): number
	return from + (to - from) * alpha
end

local function lerpUDim(from: UDim, to: UDim, alpha: number): UDim
	return UDim.new(lerpNumber(from.Scale, to.Scale, alpha), lerpNumber(from.Offset, to.Offset, alpha))
end

local function lerpUDim2(from: UDim2, to: UDim2, alpha: number): UDim2
	return UDim2.new(lerpUDim(from.X, to.X, alpha), lerpUDim(from.Y, to.Y, alpha))
end

local function lerpValue(from: any, to: any, alpha: number): any
	local valueType = typeof(from)

	if valueType == "number" then
		return lerpNumber(from, to, alpha)
	elseif valueType == "Color3" then
		return from:Lerp(to, alpha)
	elseif valueType == "UDim2" then
		return lerpUDim2(from, to, alpha)
	elseif valueType == "Vector2" then
		return from:Lerp(to, alpha)
	elseif valueType == "Vector3" then
		return from:Lerp(to, alpha)
	end

	return if alpha >= 1 then to else from
end

local function waitWithToken(token: Token, duration: number): boolean
	if token.cancelled then
		return false
	end

	local started = os.clock()
	local waitDuration = math.max(duration, 0)

	while os.clock() - started < waitDuration do
		if token.cancelled then
			return false
		end
		RunService.Heartbeat:Wait()
	end

	return not token.cancelled
end

local function tweenWithToken<T>(token: Token, sourceValue: Source<T>, from: T, to: T, options: TweenOptions?): boolean
	options = options or {}
	local duration = resolveDuration(options.duration, 0.2)
	local easing = resolveEasing(options.easing)
	local started = os.clock()

	while true do
		if token.cancelled then
			return false
		end

		local alpha = math.clamp((os.clock() - started) / duration, 0, 1)
		writeSource(sourceValue, lerpValue(from, to, easing(alpha)))

		if alpha >= 1 then
			break
		end

		RunService.Heartbeat:Wait()
	end

	return not token.cancelled
end

local function toWithToken<T>(token: Token, sourceValue: Source<T>, to: T, options: TweenOptions?): boolean
	return tweenWithToken(token, sourceValue, readSource(sourceValue), to, options)
end

local function setWithToken<T>(token: Token, sourceValue: Source<T>, value: T): boolean
	if token.cancelled then
		return false
	end

	writeSource(sourceValue, value)
	return true
end

local function sequenceWithToken(token: Token, steps: { () -> () }): boolean
	for _, step in steps do
		if token.cancelled then
			return false
		end

		step()
	end

	return not token.cancelled
end

local function parallelWithToken(token: Token, steps: { () -> () }): boolean
	local remaining = #steps
	local firstError: any = nil

	if remaining == 0 then
		return not token.cancelled
	end

	for _, step in steps do
		task.spawn(function()
			local ok, result = pcall(step)
			if not ok and firstError == nil then
				firstError = result
			end
			remaining -= 1
		end)
	end

	while remaining > 0 do
		if token.cancelled then
			return false
		end

		RunService.Heartbeat:Wait()
	end

	if firstError ~= nil then
		error(firstError, 2)
	end

	return not token.cancelled
end

local function countWithToken(token: Token, sourceValue: Source<number>, to: number, options: TweenOptions?): boolean
	return toWithToken(token, sourceValue, to, {
		duration = options and options.duration or 0.35,
		easing = options and options.easing or "outCubic",
	})
end

local function flashWithToken(token: Token, sourceValue: Source<Color3>, color: Color3, options: FlashOptions?): boolean
	options = options or {}
	local from = options.from or readSource(sourceValue)
	local to = options.to or from

	if not setWithToken(token, sourceValue, color) then
		return false
	end

	if options.hold and options.hold > 0 then
		if not waitWithToken(token, options.hold) then
			return false
		end
	end
	return tweenWithToken(token, sourceValue, color, to, {
		duration = options.duration or 0.18,
		easing = options.easing or "outCubic",
	})
end

local function pulseWithToken(token: Token, scale: Source<number>, options: PulseOptions?): boolean
	options = options or {}
	local from = options.from or 1
	local to = options.to or 1.12
	local settle = options.settle or 1

	if not setWithToken(token, scale, from) then
		return false
	end

	if
		not tweenWithToken(token, scale, from, to, {
			duration = options.duration or 0.12,
			easing = options.easing or "softBounce",
		})
	then
		return false
	end

	return tweenWithToken(token, scale, readSource(scale), settle, {
		duration = 0.14,
		easing = "outCubic",
	})
end

local function squashWithToken(token: Token, scale: Source<number>, options: PulseOptions?): boolean
	options = options or {}
	return pulseWithToken(token, scale, {
		from = options.from or 1,
		to = options.to or 0.84,
		settle = options.settle or 1,
		duration = options.duration or 0.12,
		easing = options.easing or "outCubic",
	})
end

local function wiggleWithToken(token: Token, rotation: Source<number>, options: ShakeOptions?): boolean
	options = options or {}
	local amount = options.amount or 8
	local steps = math.max(math.floor(options.steps or 4), 1)
	local duration = resolveDuration(options.duration, 0.28)
	local stepDuration = duration / steps

	for step = 1, steps do
		local sign = if step % 2 == 0 then -1 else 1
		local target = sign * amount * (1 - (step - 1) / steps)
		if not toWithToken(token, rotation, target, { duration = stepDuration, easing = "outQuad" }) then
			return false
		end
	end

	return toWithToken(token, rotation, 0, { duration = stepDuration, easing = "outCubic" })
end

local function nudgeWithToken(token: Token, position: Source<UDim2>, offset: UDim2, options: TweenOptions?): boolean
	options = options or {}
	local from = readSource(position)
	local to = from + offset

	if
		not toWithToken(token, position, to, {
			duration = options.duration or 0.1,
			easing = options.easing or "outQuad",
		})
	then
		return false
	end

	return toWithToken(token, position, from, {
		duration = options.duration or 0.14,
		easing = "outCubic",
	})
end

local function fadeWithToken(token: Token, transparency: Source<number>, to: number, options: TweenOptions?): boolean
	return toWithToken(token, transparency, to, {
		duration = options and options.duration or 0.18,
		easing = options and options.easing or "outCubic",
	})
end

local function breatheWithToken(token: Token, scale: Source<number>, options: PulseOptions?): boolean
	options = options or {}
	local from = options.from or 1
	local to = options.to or 1.04

	if
		not tweenWithToken(token, scale, from, to, {
			duration = options.duration or 0.7,
			easing = options.easing or "inOutQuad",
		})
	then
		return false
	end

	return tweenWithToken(token, scale, to, from, {
		duration = options.duration or 0.7,
		easing = options.easing or "inOutQuad",
	})
end

local function popSwapWithToken(
	token: Token,
	scale: Source<number>,
	onSwap: () -> (),
	tint: Source<Color3>?,
	options: PopSwapOptions?
)
	options = options or {}
	local color = options.color
	local down = options.down or 0.35
	local up = options.up or 1.22

	if not setWithToken(token, scale, 1) then
		return false
	end
	if tint and color then
		if not setWithToken(token, tint, color) then
			return false
		end
	end

	if not tweenWithToken(token, scale, 1, down, { duration = options.durationIn or 0.08, easing = "backIn" }) then
		return false
	end
	if token.cancelled then
		return false
	end

	onSwap()

	if not tweenWithToken(token, scale, down, up, { duration = options.durationOut or 0.12, easing = "backOut" }) then
		return false
	end
	if not tweenWithToken(token, scale, up, 1, { duration = options.durationSettle or 0.12, easing = "outCubic" }) then
		return false
	end

	if tint then
		return toWithToken(token, tint, Color3.fromRGB(255, 255, 255), {
			duration = 0.12,
			easing = "outCubic",
		})
	end

	return not token.cancelled
end

local function attentionWithToken(token: Token, scale: Source<number>, rotation: Source<number>?): boolean
	return parallelWithToken(token, {
		function()
			pulseWithToken(token, scale, { to = 1.12, duration = 0.12 })
		end,
		function()
			if rotation then
				wiggleWithToken(token, rotation, { amount = 5, duration = 0.24, steps = 3 })
			end
		end,
	})
end

local function feedbackWithToken(
	token: Token,
	scale: Source<number>,
	rotation: Source<number>,
	textTint: Source<Color3>?,
	iconTint: Source<Color3>?,
	direction: number,
	color: Color3
)
	local firstScale = if direction < 0 then 0.82 else 1.18

	if not setWithToken(token, scale, 1) then
		return false
	end
	if not setWithToken(token, rotation, 0) then
		return false
	end
	if textTint then
		if not setWithToken(token, textTint, color) then
			return false
		end
	end
	if iconTint then
		if not setWithToken(token, iconTint, color) then
			return false
		end
	end

	if
		not parallelWithToken(token, {
			function()
				tweenWithToken(token, scale, 1, firstScale, { duration = 0.1, easing = "outCubic" })
				tweenWithToken(token, scale, firstScale, 1.06, { duration = 0.12, easing = "backOut" })
				tweenWithToken(token, scale, 1.06, 1, { duration = 0.14, easing = "outCubic" })
			end,
			function()
				tweenWithToken(token, rotation, 0, direction * 7, { duration = 0.1, easing = "outQuad" })
				tweenWithToken(token, rotation, direction * 7, direction * -4, { duration = 0.12, easing = "outQuad" })
				tweenWithToken(token, rotation, direction * -4, 0, { duration = 0.14, easing = "outCubic" })
			end,
		})
	then
		return false
	end

	return parallelWithToken(token, {
		function()
			if textTint then
				toWithToken(token, textTint, Color3.fromRGB(255, 255, 255), { duration = 0.18 })
			end
		end,
		function()
			if iconTint then
				toWithToken(token, iconTint, Color3.fromRGB(255, 255, 255), { duration = 0.18 })
			end
		end,
	})
end

function AnimationPlayer.wait(duration: number): boolean
	return waitWithToken(DEFAULT_TOKEN, duration)
end

function AnimationPlayer.tween<T>(sourceValue: Source<T>, from: T, to: T, options: TweenOptions?): boolean
	return tweenWithToken(DEFAULT_TOKEN, sourceValue, from, to, options)
end

function AnimationPlayer.to<T>(sourceValue: Source<T>, to: T, options: TweenOptions?): boolean
	return toWithToken(DEFAULT_TOKEN, sourceValue, to, options)
end

function AnimationPlayer.set<T>(sourceValue: Source<T>, value: T): boolean
	return setWithToken(DEFAULT_TOKEN, sourceValue, value)
end

function AnimationPlayer.sequence(steps: { () -> () }): boolean
	return sequenceWithToken(DEFAULT_TOKEN, steps)
end

function AnimationPlayer.parallel(steps: { () -> () }): boolean
	return parallelWithToken(DEFAULT_TOKEN, steps)
end

function AnimationPlayer.count(sourceValue: Source<number>, to: number, options: TweenOptions?): boolean
	return countWithToken(DEFAULT_TOKEN, sourceValue, to, options)
end

function AnimationPlayer.flash(sourceValue: Source<Color3>, color: Color3, options: FlashOptions?): boolean
	return flashWithToken(DEFAULT_TOKEN, sourceValue, color, options)
end

function AnimationPlayer.pulse(scale: Source<number>, options: PulseOptions?): boolean
	return pulseWithToken(DEFAULT_TOKEN, scale, options)
end

function AnimationPlayer.squash(scale: Source<number>, options: PulseOptions?): boolean
	return squashWithToken(DEFAULT_TOKEN, scale, options)
end

function AnimationPlayer.wiggle(rotation: Source<number>, options: ShakeOptions?): boolean
	return wiggleWithToken(DEFAULT_TOKEN, rotation, options)
end

function AnimationPlayer.nudge(position: Source<UDim2>, offset: UDim2, options: TweenOptions?): boolean
	return nudgeWithToken(DEFAULT_TOKEN, position, offset, options)
end

function AnimationPlayer.fade(transparency: Source<number>, to: number, options: TweenOptions?): boolean
	return fadeWithToken(DEFAULT_TOKEN, transparency, to, options)
end

function AnimationPlayer.breathe(scale: Source<number>, options: PulseOptions?): boolean
	return breatheWithToken(DEFAULT_TOKEN, scale, options)
end

function AnimationPlayer.popSwap(
	scale: Source<number>,
	onSwap: () -> (),
	tint: Source<Color3>?,
	options: PopSwapOptions?
): boolean
	return popSwapWithToken(DEFAULT_TOKEN, scale, onSwap, tint, options)
end

function AnimationPlayer.attention(scale: Source<number>, rotation: Source<number>?): boolean
	return attentionWithToken(DEFAULT_TOKEN, scale, rotation)
end

function AnimationPlayer.feedback(
	scale: Source<number>,
	rotation: Source<number>,
	textTint: Source<Color3>?,
	iconTint: Source<Color3>?,
	direction: number,
	color: Color3
): boolean
	return feedbackWithToken(DEFAULT_TOKEN, scale, rotation, textTint, iconTint, direction, color)
end

function AnimationPlayer.create(): Player
	local token: Token = {
		cancelled = false,
	}
	local player = {} :: Player

	player.cancel = function()
		token.cancelled = true
	end
	player.isCancelled = function(): boolean
		return token.cancelled
	end
	player.wait = function(duration: number): boolean
		return waitWithToken(token, duration)
	end
	player.tween = function<T>(sourceValue: Source<T>, from: T, to: T, options: TweenOptions?): boolean
		return tweenWithToken(token, sourceValue, from, to, options)
	end
	player.to = function<T>(sourceValue: Source<T>, to: T, options: TweenOptions?): boolean
		return toWithToken(token, sourceValue, to, options)
	end
	player.set = function<T>(sourceValue: Source<T>, value: T): boolean
		return setWithToken(token, sourceValue, value)
	end
	player.sequence = function(steps: { () -> () }): boolean
		return sequenceWithToken(token, steps)
	end
	player.parallel = function(steps: { () -> () }): boolean
		return parallelWithToken(token, steps)
	end
	player.count = function(sourceValue: Source<number>, to: number, options: TweenOptions?): boolean
		return countWithToken(token, sourceValue, to, options)
	end
	player.flash = function(sourceValue: Source<Color3>, color: Color3, options: FlashOptions?): boolean
		return flashWithToken(token, sourceValue, color, options)
	end
	player.pulse = function(scale: Source<number>, options: PulseOptions?): boolean
		return pulseWithToken(token, scale, options)
	end
	player.squash = function(scale: Source<number>, options: PulseOptions?): boolean
		return squashWithToken(token, scale, options)
	end
	player.wiggle = function(rotation: Source<number>, options: ShakeOptions?): boolean
		return wiggleWithToken(token, rotation, options)
	end
	player.nudge = function(position: Source<UDim2>, offset: UDim2, options: TweenOptions?): boolean
		return nudgeWithToken(token, position, offset, options)
	end
	player.fade = function(transparency: Source<number>, to: number, options: TweenOptions?): boolean
		return fadeWithToken(token, transparency, to, options)
	end
	player.breathe = function(scale: Source<number>, options: PulseOptions?): boolean
		return breatheWithToken(token, scale, options)
	end
	player.popSwap = function(
		scale: Source<number>,
		onSwap: () -> (),
		tint: Source<Color3>?,
		options: PopSwapOptions?
	): boolean
		return popSwapWithToken(token, scale, onSwap, tint, options)
	end
	player.attention = function(scale: Source<number>, rotation: Source<number>?): boolean
		return attentionWithToken(token, scale, rotation)
	end
	player.feedback = function(
		scale: Source<number>,
		rotation: Source<number>,
		textTint: Source<Color3>?,
		iconTint: Source<Color3>?,
		direction: number,
		color: Color3
	): boolean
		return feedbackWithToken(token, scale, rotation, textTint, iconTint, direction, color)
	end

	return player
end

function AnimationPlayer.play(animation: (Player) -> ()): (() -> (), Player)
	local player = AnimationPlayer.create()

	task.spawn(function()
		if not player.isCancelled() then
			animation(player)
		end
	end)

	return function()
		player.cancel()
	end, player
end

AnimationPlayer.easings = EASINGS

return AnimationPlayer
