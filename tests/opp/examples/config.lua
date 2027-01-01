-- Settings from several places, with a default for each. `false` and 0 are values like any other.
local function get(t, ...)
  for i = 1, select("#", ...) do
    if t == nil then return nil end
    t = t[select(i, ...)]
  end
  return t
end
local function pick(a, b, c) if a ~= nil then return a end if b ~= nil then return b end return c end

local function settings(file, user)
  local r = {}
  r.port = pick(get(user, "server", "port"), get(file, "server", "port"), 8080)
  r.host = pick(get(user, "server", "host"), get(file, "server", "host"), "localhost")
  r.color = pick(get(user, "color"), get(file, "color"), true)
  r.retries = pick(get(user, "retries"), get(file, "retries"), 3)
  return r
end

local function connect(r, scheme, path)
  if scheme == nil then scheme = "http" end
  if path == nil then path = "/" end
  return scheme .. "://" .. r.host .. ":" .. r.port .. path
end

for _, c in ipairs { {}, { file = { server = { port = 80 }, color = false } }, { file = { server = {} }, user = { server = { host = "::1" }, retries = 0 } } } do
  local r = settings(c.file, c.user)
  print(connect(r), connect(r, "https", "/a"), r.color, r.retries)
end
