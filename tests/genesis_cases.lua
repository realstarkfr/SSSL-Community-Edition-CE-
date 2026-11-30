local S=dofile('src/sssl.lua');local C=dofile('src/workspace_codec.lua');local Sup=dofile('src/supervisor.lua');local W=dofile('src/workspace.lua');local P=dofile('src/package_manager.lua')(S,C);local Driver=dofile('src/frame_driver.lua')
local n=0;local function eq(a,b) n=n+1;assert(a==b,'GENESIS assertion '..n..': expected '..tostring(b)..' got '..tostring(a)) end
local function ok(x)eq(x,true)end
local src='PROGRAM Test\nWHEN MANUAL\nDOWNLOAD JOKER 2\nEND'
for i=0,31 do if i~=9 and i~=10 and i~=13 then eq(S.compile('PROGRAM T\nWHEN MANUAL\nPRINT "'..string.char(i)..'"\nEND'),nil)end end
eq(S.compile('PROGRAM T\nWHEN MANUAL\nPRINT "'..string.char(127)..'"\nEND'),nil)
for _,body in ipairs({'PRINT OS.EXECUTE("x")','PRINT LOAD("x")','PRINT IO.OPEN("x")','PRINT DEBUG.GETINFO(1)','PRINT MATH.POW(10, 1000)'})do
 local h=S.compile('PROGRAM Evil\nWHEN MANUAL\n'..body..'\nEND');if h then local vm=assert(S.new(h,{read=function()error('unexpected read')end,transfer=function()error('unexpected transfer')end}));ok(vm.emit('MANUAL',1));for j=1,20 do if vm.state().pending==0 then break end;vm.tick()end;eq(vm.status().logs[1].level,'ERROR')else eq(h,nil)end
end
-- Deterministic malformed source / package smoke: no exceptions escape public parsers.
local seed=17;local function rand(m)seed=(seed*48271)%2147483647;return seed%m end
for i=1,500 do local b={};for j=1,rand(128)do b[j]=string.char(rand(128))end;local s=table.concat(b);local success,h,e=pcall(S.compile,s);ok(success);if not h then eq(type(e),'string')end;ok(pcall(P.inspect,s))end
local g={};local current=g;local ctx={GAME=g,CONTROLLER={locked=false}};local ready=false;local data=C.empty();local moves=0
local w=assert(W(S,C,Sup,{read=function()return 0 end,transfer=function()moves=moves+1;return 'ok'end},{load=function()return C.copy(data)end,commit=function(r,d)if r~=data.revision then return 'conflict'end;data=assert(C.copy(d));return 'ok'end},P))
ok((w.create('A','A',src,0)));ok((w.activate('A',{download={Joker=true}},1)));eq(#w.dispatch('MANUAL',1,'A'),1)
local d;local gate_calls=0;d=Driver(w,function()return current end,function()return ctx end,function()gate_calls=gate_calls+1;eq(d.frame(999),0);return ready end)
eq(d.frame(1),0);eq(moves,0);ready=true;eq(d.frame(1),0);eq(gate_calls,1);ctx.OVERLAY_MENU=true;eq(d.frame(2),0);eq(gate_calls,1);ctx.OVERLAY_MENU=nil;ctx.CONTROLLER.locked=true;eq(d.frame(3),0);ctx.CONTROLLER.locked=false
ok(w.pause());ok(d.request_step('A'));eq(d.request_step('A'),false);eq(d.frame(4),1);eq(d.status().pending_step,nil);eq(d.frame(4),0);eq(moves,0);ok(d.request_step('A'));ok(d.clear_step());eq(d.frame(5),0);ok(w.resume());for frame=6,20 do local old=moves;d.frame(frame);ok(moves-old<=1);eq(d.frame(frame),0)end;eq(moves,2)
eq(#w.dispatch('MANUAL',2,'A'),1);ok(d.request_step('A'));current={};eq(d.frame(21),0);ok(d.status().closed);eq(d.status().pending_step,nil);ok(w.status().closed);eq(moves,2);eq(d.frame(22),0)
local closed=0;local fake={tick=function()error('unexpected tick')end,debug_step=function()error('unexpected step')end,close=function()closed=closed+1;return true end};current=g
local fail=Driver(fake,function()return current end,function()return ctx end,function()error('host failure')end);eq(fail.frame(1),0);ok(fail.status().closed);eq(closed,1);eq(fail.frame(2),0);eq(closed,1)
print('PASS GENESIS: '..n..' additional assertions (frame gate, control bytes, malformed source and packages)');return n
