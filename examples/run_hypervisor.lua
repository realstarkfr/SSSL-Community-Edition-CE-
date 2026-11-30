-- Trusted offline example. Run from package root with Lua.
local S=dofile('src/sssl.lua');local Sup=dofile('src/supervisor.lua')
local sup=Sup(S,{read=function()return nil,'no game attached'end,transfer=function()return 'blocked','no game attached'end})
assert(sup.configure_hardware('micro'))
local src='PROGRAM Work\nWHEN MANUAL\nREPEAT 16\nPRINT 42\nEND\nEND'
for _,id in ipairs({'foreground','background'})do assert(sup.register(id,src));assert(sup.set_slice(id,4))end
assert(sup.set_priority('foreground','critical'));assert(sup.set_priority('background','background'))
assert(sup.dispatch('MANUAL',1));assert(sup.suspend_process('background'))
for i=1,3 do assert(sup.tick()>0)end
assert(sup.resume_process('background'))
for i=1,100 do if sup.tick()==0 then break end end
local status=sup.status();print('Virtual RAM credits:',status.hardware.reserved,'/',status.hardware.memory)
for _,p in ipairs(status.programs)do assert(p.status.pending==0);print(p.id,p.resources.priority,p.resources.stats.operations,p.resources.stats.slices)end
