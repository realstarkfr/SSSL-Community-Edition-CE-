-- Run from package root: lua examples/run_computation.lua
-- This is a trusted CLI harness, not an SSSL capability.
local S=dofile('src/sssl.lua')
local f=assert(io.open('examples/computation.sssl','r'))
local program=assert(S.compile(f:read('*a')));f:close()
local host={read=function()return nil,'no game host in computation demo' end,transfer=function()return 'blocked','no game host in computation demo' end}
local vm=assert(S.new(program,host));assert(vm.emit('MANUAL',1))
while vm.status().pending>0 do vm.tick() end
for _,v in ipairs(vm.status().logs) do print(v.level..' '..v.message) end
