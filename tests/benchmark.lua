-- Development benchmark only; os.clock measures this process's CPU time, not FPS.
local S=dofile('src/sssl.lua');local Sup=dofile('src/supervisor.lua')
local src='PROGRAM Bench\nFUNCTION F(x)\nRETURN x * x + 1\nEND\nWHEN MANUAL\nLET sum = 0\nLET i = 0\nREPEAT 32\nSET i = i + 1\nSET sum = sum + F(i)\nEND\nASSERT sum == 11472\nPRINT sum\nEND'
local host={read=function()error('benchmark reads forbidden')end,transfer=function()error('benchmark transfers forbidden')end}
local function measure(label,count,fn)
 collectgarbage('collect');local before=collectgarbage('count');local start=os.clock();for i=1,count do fn(i)end;local elapsed=os.clock()-start;collectgarbage('collect');local after=collectgarbage('count');print(string.format('%s | %d repetitions | %.6f CPU s | %.3f us/repetition | retained Lua heap delta %.2f KiB',label,count,elapsed,elapsed*1e6/count,after-before))
end
print('GENESIS synthetic benchmark | '.._VERSION..' | no Balatro, no actual GPU or native card transfers')
measure('Compile function+loop program',1000,function()assert(S.compile(src))end)
local handle=assert(S.compile(src));local vm=assert(S.new(handle,host))
measure('Execute 32-iteration function+loop handler',1000,function(i)assert(vm.emit('MANUAL',i));local ticks=0;while vm.state().pending>0 do assert(vm.tick()>0);ticks=ticks+1;assert(ticks<100)end;local l=vm.status().logs;assert(l[#l].level=='DONE' and tonumber(l[#l-1].message)==11472)end)
local sup=Sup(S,host);for i=1,8 do assert(sup.register('P'..i,src,{}))end
measure('Idle eight-program supervisor tick',10000,function()assert(sup.tick()==0)end)
print('Measurement is machine-specific, uses synthetic pure-Lua workload, and does not establish Balatro frame time or memory use.')
