-- Where a target of an assignment that is none begins. Beside it is what Luau 0.751 prints for this.
for _, s in {"a, f(\n1,\n2) = 1", "f(\n1,\n2) = 1", "a,\nb,\nf(\n1) = 1", "a, f(\n1).\nx() = 1", "a, f(\n1).\nx = 1", "f(\n1).\nx() += 1", "a, (b\n) = 1", "a, f(\n1), b, g(\n2) = 1","a, f(\n1)", "a, f(\n1), b = = 1"} do print(select(2, loadstring(s, "=s"))) end
