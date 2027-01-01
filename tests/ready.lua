-- Compiles the library code of the mode it runs in, for lua/ready.blood. See tests/ready.sh.
local function put(before, name, label, after, file)
  local text = io.open(file or "lua/mode.blood"):read("*a")
  local source = text:match("const " .. name .. ': str = r#"(.-)"#')
  local code = string.dump(assert(load(source, label)))
  -- A constant, as Blood makes instructions that write the bytes one after the other of a text in a call, twice as large.
  io.write("priv const ", name, '_CODE: [u8; ', #code, '] = b"', (code:gsub(".", function(c)
    local b = c:byte()
    if b < 32 or b > 126 or c == '"' or c == "\\" or c == "$" then return ("\\x%02x"):format(b) end
  end)), '"\n', before, name, "_CODE[..], ", name, after, "\n")
end
local opp = _VERSION == "Lua 5.5"
local prefix, label = opp and "OPP_" or jit and "JIT_" or "", opp and "=[opp]" or jit and "=[luajit]" or "=[lua51]"
put("fn Vm.run_" .. prefix:lower() .. "prelude(mut vm: Vm) needs { Sys } fails { Throw } { vm.run_ready(", prefix .. "PRELUDE", label, ', "' .. label .. '")? }')
if not opp then put("fn Vm." .. prefix:lower() .. "rare(mut vm: Vm) -> Value { vm.ready_str(", prefix .. "RARE", label, ") }") end
if jit then put("fn Vm.load_ffi(mut vm: Vm) -> Value needs { Sys } fails { Throw } { vm.load_ready(", "FFI_LUA", "=[ffi]", ', "=[ffi]")? }', "lua/ffi_lua.blood") end
