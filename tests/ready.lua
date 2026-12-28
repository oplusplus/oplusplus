-- Compiles the library code of the mode it runs in, for lua/ready.blood. See tests/ready.sh.
local function put(before, name, label, after, file)
  local text = io.open(file or "lua/mode.blood"):read("*a")
  local source = text:match("const " .. name .. ': str = r#"(.-)"#')
  local code = string.dump(assert(loadstring(source, label)))
  io.write(before, 'b"', (code:gsub(".", function(c)
    local b = c:byte()
    if b < 32 or b > 126 or c == '"' or c == "\\" or c == "$" then return ("\\x%02x"):format(b) end
  end)), '", ', name, after, "\n")
end
local prefix, label = jit and "JIT_" or "", jit and "=[luajit]" or "=[lua51]"
put("fn Vm.run_" .. prefix:lower() .. "prelude(mut vm: Vm) needs { Sys } fails { Throw } { vm.run_ready(", prefix .. "PRELUDE", label, ', "' .. label .. '")? }')
put("fn Vm." .. prefix:lower() .. "rare(mut vm: Vm) -> Value { vm.ready_str(", prefix .. "RARE", label, ") }")
if jit then put("fn Vm.load_ffi(mut vm: Vm) -> Value needs { Sys } fails { Throw } { vm.load_ready(", "FFI_LUA", "=[ffi]", ', "=[ffi]")? }', "lua/ffi_lua.blood") end
