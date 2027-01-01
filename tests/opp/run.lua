-- For the .opp files here: prints what each text gives, and looks whether it gives the same from bytecode.
local function show(...)
  local t = table.pack(...)
  for i = 1, t.n do t[i] = tostring(t[i]) end
  return table.concat(t, " ")
end
return function(...)
  for _, s in ipairs { ... } do
    local f, e = load(s, "=t")
    if f then
      local got = show(pcall(f))
      print(s, "=>", got)
      local again = show(pcall(assert(load(string.dump(f), "=t", "b"))))
      if again ~= got then print("FROM BYTECODE", again) end
    else print(s, "=> refused", e) end
  end
end
