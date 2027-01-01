test("before", print) test("never ends", function() while true do pcall(function() while true do end end) end end) test("after", print)
