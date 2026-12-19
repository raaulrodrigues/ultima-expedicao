--!strict
-- Limitador por "balde de fichas": cada chave pode gastar até `perSecond`
-- fichas por segundo, com rajada máxima igual a `burst`.

export type RateLimiter = {
	Allow: (self: RateLimiter, key: any) -> boolean,
	Forget: (self: RateLimiter, key: any) -> (),
}

type Bucket = { tokens: number, last: number }

local RateLimiter = {}
RateLimiter.__index = RateLimiter

function RateLimiter.new(perSecond: number, burst: number?): RateLimiter
	local self = setmetatable({
		_rate = perSecond,
		_burst = burst or perSecond,
		_buckets = {} :: { [any]: Bucket },
	}, RateLimiter)
	return (self :: any) :: RateLimiter
end

function RateLimiter:Allow(key)
	local rate: number = self._rate
	local burst: number = self._burst
	local now = os.clock()
	local bucket = self._buckets[key]
	if not bucket then
		bucket = { tokens = burst, last = now }
		self._buckets[key] = bucket
	end
	bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.last) * rate)
	bucket.last = now
	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

function RateLimiter:Forget(key)
	self._buckets[key] = nil
end

return RateLimiter
