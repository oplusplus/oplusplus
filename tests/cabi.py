"""Uses out/libopp.so from Python with nothing but ctypes."""
import ctypes as C, pathlib, time
lib = C.CDLL(str(pathlib.Path(__file__).parent.parent / "out/libopp.so"))
U, I = C.c_uint64, C.c_int32
FN = C.CFUNCTYPE(I, U, U)
lib.opp_open.restype = U
for name, args in dict(opp_close=[U], opp_opp=[U], opp_top=[U], opp_eval=[U, C.c_char_p, C.c_size_t, C.c_char_p, C.c_size_t],
                       opp_push_function=[U, FN, U], opp_push_string=[U, C.c_char_p, C.c_size_t],
                       opp_set_global=[U, C.c_char_p, C.c_size_t]).items():
    getattr(lib, name).argtypes = args
lib.opp_to_string.argtypes, lib.opp_to_string.restype = [U, I, C.c_char_p, C.c_size_t], C.c_int64

def text(L, i):
    n = lib.opp_to_string(L, i, None, 0)
    buf = C.create_string_buffer(n)
    lib.opp_to_string(L, i, buf, n)
    return buf.raw[:n].decode()

def shout(L, _):
    s = (text(L, 1).upper() + "!").encode()
    lib.opp_push_string(L, s, len(s))
    return 1

cb = FN(shout)  # must outlive the state
L = lib.opp_open()
lib.opp_push_function(L, cb, 0)
lib.opp_set_global(L, b"shout", 5)
src = "return shout('héllo'), string.rep('a', 1000)".encode()
assert lib.opp_eval(L, src, len(src), b"=py", 3) == 2
assert text(L, 1) == "HéLLO!".upper() and text(L, 2) == "a" * 1000
assert lib.opp_close(L) == 0
L = lib.opp_open()
assert lib.opp_opp(L) == 0
src = b"local t = { n = 41 } t.n += 1 return t?.n ?? 0"
assert lib.opp_eval(L, src, len(src), b"=py", 3) == 1 and text(L, 1) == "42"
assert lib.opp_close(L) == 0
print("ok")
