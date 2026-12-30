-- Luau is the Lua of Roblox. O++ reads its types and goes on without checking them.
type Player = { name: string, score: number, at: vector }

local function player(name: string, x: number): Player
  return { name = name, score = 0, at = vector.create(x, 0, 0) }
end

local players = { player("Ada", 0), player("Bob", 3), player("Cleo", 9) }

-- Loops need no pairs, `continue` goes on with the next round, and += adds.
for i, p in players do
  if p.name == "Bob" then continue end
  p.score += i * 10
  p.at += vector.create(0, 1, 0)
end

-- A string between ` can have values in it, and `if` can be one.
for _, p in players do
  local state = if p.score > 0 then `{p.score} points` else "nothing yet"
  print(`{p.name}: {state}, at {p.at}`)
end

print(vector.magnitude(players[1].at - players[3].at))
print(table.concat(string.split("a,b,c", ","), " "), math.round(2.5), bit32.bxor(5, 3))
