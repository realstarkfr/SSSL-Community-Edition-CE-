"""Execute the mock Lua smoke test via an installed Lua 5.4 shared library."""
from pathlib import Path
import ctypes as C, ctypes.util, os
root=Path(__file__).resolve().parents[1]; os.chdir(root)
libname=ctypes.util.find_library('lua5.4') or ctypes.util.find_library('lua-5.4')
if not libname: raise SystemExit('Lua 5.4 shared library not available; use lua tests/smoke.lua from the mod root.')
lua=C.CDLL(libname)
lua.luaL_newstate.restype=C.c_void_p
lua.luaL_openlibs.argtypes=[C.c_void_p]; lua.luaL_loadfilex.argtypes=[C.c_void_p,C.c_char_p,C.c_char_p]; lua.luaL_loadfilex.restype=C.c_int
lua.lua_pcallk.argtypes=[C.c_void_p,C.c_int,C.c_int,C.c_int,C.c_longlong,C.c_void_p]; lua.lua_pcallk.restype=C.c_int
lua.lua_tolstring.argtypes=[C.c_void_p,C.c_int,C.c_void_p]; lua.lua_tolstring.restype=C.c_char_p
lua.lua_close.argtypes=[C.c_void_p]
L=lua.luaL_newstate(); lua.luaL_openlibs(L)
try:
    for p in sorted(root.rglob('*.lua')):
        # compile in a separate state so syntax checking doesn't leave stack values
        T=lua.luaL_newstate()
        try:
            if lua.luaL_loadfilex(T,str(p).encode(),None): raise RuntimeError(lua.lua_tolstring(T,-1,None).decode())
        finally: lua.lua_close(T)
    print('PASS: Lua syntax compilation')
    if lua.luaL_loadfilex(L,b'tests/smoke.lua',None) or lua.lua_pcallk(L,0,0,0,0,None): raise RuntimeError(lua.lua_tolstring(L,-1,None).decode())
finally: lua.lua_close(L)
