-- Labels for the rows that are turned on. Counts how often somebody's name is asked for.
local asked = 0
local people = setmetatable({}, { __index = function(_, k) asked = asked + 1 return k == "a" and { name = "  Ann " } or nil end })

local function labels(rows, fallback)
  if fallback == nil then fallback = "unknown" end
  local result, count = {}, 0
  for _, row in ipairs(rows) do
    if row.on then
      count = count + 1
      local owner = row.owner
      if owner ~= nil then owner = people[owner] end
      local name
      if owner ~= nil then name = owner.name end
      if name == nil then name = fallback end
      result[count] = name
    end
  end
  for i = 1, count do result[i] = result[i]:match("^%s*(.-)%s*$") end
  return result
end

local rows = { { on = true, owner = "a" }, { owner = "a" }, { on = true }, { on = true, owner = "b" } }
print(table.concat(labels(rows), ", "), table.concat(labels(rows, "-"), ", "), asked)
print((pcall(labels, { { on = true } }, false)))
