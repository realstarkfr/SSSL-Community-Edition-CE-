-- Trusted offline demonstration. Run from package root with Lua.
local S=dofile('src/sssl.lua')
local make=dofile('src/supervisor.lua')
local host={read=function() return nil,'no game attached' end,transfer=function() return 'blocked','no game attached' end}
local sup=make(S,host)
for _,name in ipairs({'functions','computation'}) do
    local f=assert(io.open('examples/'..name..'.sssl','r'));local source=f:read('*a');f:close()
    assert(sup.register(name,source))
end
assert(sup.dispatch('MANUAL',1))
for i=1,200 do if sup.tick()==0 then break end end
for _,p in ipairs(sup.status().programs) do
    assert(p.status.pending==0,'demo did not complete')
    for _,entry in ipairs(p.status.logs) do print(p.id..': '..entry.level..' '..entry.message) end
end
