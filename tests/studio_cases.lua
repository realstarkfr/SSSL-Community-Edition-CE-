-- Developer Studio tests: source model, debug scheduling, trusted controller, UI event wiring.
local S=dofile('src/sssl.lua');local C=dofile('src/workspace_codec.lua');local E=dofile('src/editor.lua');local W=dofile('src/workspace.lua');local Sup=dofile('src/supervisor.lua');local Studio=dofile('src/studio.lua')
local count=0
local function eq(a,b,why)count=count+1;assert(a==b,tostring(why or 'studio')..': expected '..tostring(b)..', got '..tostring(a))end
local function yes(a,b)eq(a,true,b)end
local e=E.new(C,'abc\ndef')
eq(e.state().source,'abc\ndef');eq(e.state().caret,0);yes(e.select(1,3));yes(e.insert('Z'));eq(e.state().source,'aZ\ndef');eq(e.state().caret,2)
yes(e.undo());eq(e.state().source,'abc\ndef');eq(e.state().anchor,1);eq(e.state().caret,3);yes(e.redo());eq(e.state().source,'aZ\ndef')
yes(e.undo());yes(e.insert('Q'));eq(e.redo(),false);eq(e.state().source,'aQ\ndef');yes(e.select(2,2));yes(e.backspace());eq(e.state().source,'a\ndef');yes(e.delete());eq(e.state().source,'adef')
yes(e.select(0,0));yes(e.backspace());eq(e.state().source,'adef');yes(e.select(4,4));yes(e.delete());eq(e.state().source,'adef');eq(e.select(-1,1),false);eq(e.replace(2,1,'x'),false);eq(e.insert('\0'),false)
local utf=E.new(C,'a'..string.char(195,169)..'b');eq(utf.select(2,2),false);yes(utf.select(3,3));yes(utf.move('left'));eq(utf.state().caret,1);yes(utf.move('right',true));eq(utf.state().caret,3);yes(utf.backspace());eq(utf.state().source,'ab');yes(utf.undo());eq(utf.state().source,'a'..string.char(195,169)..'b')
local cr=E.new(C,'A\r\nB\n');eq(#cr.lines(),3);eq(cr.lines()[2].offset,3);yes(cr.select(3,3));local line,col=cr.position();eq(line,2);eq(col,0)
local large=E.new(C,string.rep('x',16384));eq(large.insert('x'),false);eq(large.state().can_undo,false)
local hist=E.new(C,'');for i=1,40 do yes(hist.insert('a'))end;for i=1,32 do yes(hist.undo())end;eq(hist.undo(),false);eq(#hist.state().source,8);for i=1,32 do yes(hist.redo())end;eq(hist.redo(),false)
local s='  IF STORAGE.PLANET >= 5 # hello';local tokens=E.highlight(s);local out={};for _,v in ipairs(tokens)do out[#out+1]=v.text;eq(s:sub(v.first,v.last),v.text)end;eq(table.concat(out),s);eq(tokens[2].kind,'keyword');eq(tokens[#tokens].kind,'comment');eq(E.highlight('PRINT "a#b"')[3].kind,'string');eq(E.highlight('"bad')[1].kind,'error');eq(E.highlight('!=')[1].kind,'operator');eq(E.highlight('a @')[3].kind,'error')
local source='PROGRAM Test\nFUNCTION Add(n)\nRETURN n + 1\nEND\nWHEN MANUAL\nLET x = Add(1)\nREPEAT 2\nSET x = x + 1\nEND\nPRINT x\nEND'
local moves,reads=0,0
local host={read=function()reads=reads+1;return 5 end,transfer=function()moves=moves+1;return 'ok' end}
local sup=Sup(S,host);yes(sup.register('A',source,{}));yes(sup.register('B','PROGRAM B\nWHEN MANUAL\nPRINT 100\nEND',{}))
eq(sup.set_breakpoints('A',{1}),false);eq(sup.set_breakpoints('A',{3,3}),false);eq(sup.set_breakpoints('A',{[2]=3}),false);eq(sup.set_breakpoints('A',{3.5}),false);eq(sup.set_breakpoints('A',setmetatable({},{})),false);yes(sup.set_breakpoints('A',{3,8}));eq(#sup.dispatch('MANUAL',1),2)
local n,id,why=sup.tick();eq(id,'A');eq(why,'breakpoint');yes(sup.state().paused);eq(sup.state().breakpoint,'A');eq(sup.debug_snapshot('A').queue[1].variables.N,1);eq(sup.debug_snapshot('A').breakpoint.line,3);eq(sup.tick(),0);eq(#sup.status().programs[2].status.logs,0);eq(sup.debug_step('B'),0)
local steps=sup.debug_step('A');eq(steps,1);yes(sup.state().paused);eq(sup.debug_snapshot('A').queue[1].stack_size,1);yes(sup.resume());eq(sup.state().breakpoint,nil)
local hits=0;for i=1,20 do local k,_,r=sup.tick();if r=='breakpoint' then hits=hits+1;eq(sup.debug_snapshot('A').breakpoint.line,8);yes(sup.resume())elseif k==0 then break end end;eq(hits,2);eq(tonumber(sup.status().programs[1].status.logs[1].message),4);eq(sup.status().programs[2].status.logs[1].message,'100');eq(moves,0)
-- Breakpoint before transfer expression; step may prepare transfer but not mutate until its next step.
local t=Sup(S,host);yes(t.register('T','PROGRAM T\nWHEN MANUAL\nDOWNLOAD PLANET 2\nEND',{download={Planet=true}}));yes(t.set_breakpoints('T',{3}));eq(#t.dispatch('MANUAL',1),1);n,id,why=t.tick();eq(n,0);eq(why,'breakpoint');eq(moves,0);eq(t.debug_step('T'),1);eq(moves,0);eq(t.debug_step('T'),1);eq(t.debug_snapshot('T').queue[1].transfer.remaining,2);eq(moves,0);eq(t.debug_step('T'),1);eq(moves,1);eq(t.debug_snapshot('T').queue[1].transfer.remaining,1);eq(t.tick(),0);yes(t.cancel('T'));eq(moves,1);eq(t.debug_step('T'),0)
local snapshot=C.empty();local store={load=function()return C.copy(snapshot)end,commit=function(r,v)if snapshot.revision~=r then return 'conflict' end;snapshot=assert(C.copy(v));return 'ok'end}
local w=assert(W(S,C,Sup,host,store));local st=Studio(w,E,C);yes(st.create('Main','Main',source));eq(st.snapshot().revision,1);eq(st.activate({}),false);yes(st.compile());yes(st.activate({}));yes(st.breakpoints({3,8}));eq(st.insert('x'),false);yes(st.create('Other','Other','PROGRAM Other\nWHEN MANUAL\nPRINT 1\nEND'));yes(st.open('Main'));eq(st.snapshot().breakpoints[1],3);yes(st.run());n,id,why=st.tick();eq(why,'breakpoint');eq(st.step(),1);yes(st.stop());yes(st.deactivate());yes(st.resume());eq(st.snapshot().active,false);eq(st.snapshot().breakpoints[1],nil)
yes(st.select(0,#source));yes(st.insert('PROGRAM'));eq(st.snapshot().dirty,true);eq(st.open('Other'),false);local ok,diag=st.compile();eq(ok,false);eq(diag.line,1);eq(st.activate({}),false);yes(st.save());eq(st.snapshot().dirty,false);eq(w.get('Main').source,'PROGRAM');yes(st.undo());eq(st.snapshot().dirty,true);yes(st.save());yes(st.compile());yes(st.activate({}));yes(st.deactivate())
-- No stale approval after an external revision changes, even if source text is unchanged.
yes(st.compile());yes(w.create('External','External','',w.status().revision));eq(st.activate({}),false);yes(st.discard());yes(st.compile());yes(st.activate({}));yes(st.deactivate());yes(w.close())
print('PASS STUDIO CORE: '..count..' assertions (editing, highlighting, breakpoints, stepping, source approvals)')
-- Real preview callback code exercised against a LÖVE-shaped shim, no graphics driver.
local start=count;local files,drawn,clip={}, {},'';local keys={}
local g={};for _,k in ipairs({'setColor','rectangle','circle','setScissor','setFont','clear','push','pop','scale'})do g[k]=function()end end
g.newFont=function()return {getWidth=function(_,s)return #s*8 end}end;g.getDimensions=function()return 1280,800 end;g.print=function(s)drawn[#drawn+1]=s end
love={graphics=g,keyboard={setKeyRepeat=function()end,isDown=function(...)for _,k in ipairs({...})do if keys[k]then return true end end;return false end},filesystem={getInfo=function(k)if files[k]then return {type='file',size=#files[k]}end end,read=function(k)return files[k]end,write=function(k,v)files[k]=v;return true end},system={getClipboardText=function()return clip end,setClipboardText=function(s)clip=s end},mouse={getPosition=function()return 300,200 end}}
dofile('main.lua');love.load()
local function draw()drawn={};love.draw()end
local function includes(str)for _,s in ipairs(drawn)do if s:find(str,1,true)then return true end end;return false end
local function click(x,y)draw();love.mousepressed(x,y,1)end
local function ctrl(k)keys.lctrl=true;love.keypressed(k);keys.lctrl=nil end
draw();yes(includes('Program1'));click(600,60);draw();yes(includes('Compiled: PROGRAM1'));click(700,60);draw();yes(includes('ACTIVE'));click(250,114+33+2*21+5);draw();yes(includes('Breakpoints: 1'));click(770,60);love.update();draw();yes(includes('Breakpoint reached: Program1'));yes(includes('PAUSED'));click(900,60);love.update();draw();yes(includes('Executed one VM operation'));click(970,60);for i=1,5 do love.update()end;draw();yes(includes('[INFO] L3 42'));yes(includes('[DONE]'));click(1120,60)
ctrl('a');love.textinput('PROGRAM');click(600,60);draw();yes(includes('Compile error'));yes(includes('line 1:'));ctrl('z');click(600,60);draw();yes(includes('Compiled: PROGRAM1'));click(230,60);yes(clip:find('PRINT 42',1,true)~=nil)
clip='PROGRAM Imported\nWHEN MANUAL\nPRINT 99\nEND';click(120,60);draw();yes(includes('Program2'));click(600,60);draw();yes(includes('Compiled: IMPORTED'));click(700,60);click(770,60);for i=1,4 do love.update()end;draw();yes(includes('[INFO] L3 99'))
-- Resource Manager controls are connected to the real supervisor, not demo state.
local preview_before=count
click(1222,60);draw();yes(includes('HYPERVISOR / RESOURCE MANAGER'));yes(includes('vRAM 6 / 512 credits'));yes(includes('SESSION PROFILER'))
click(75,178);draw();yes(includes('Hardware: micro'));yes(includes('vRAM 6 / 64 credits'));yes(includes('VM slots 1 / 2 | 8 ops per tick'))
click(480,300);draw();yes(includes('HIGH'));yes(includes('Priority updated: Program2'))
click(630,300);draw();yes(includes('8 / 8'));yes(includes('Slice updated: Program2'))
click(1040,300);draw();yes(includes('SUSPENDED'));yes(includes('Process suspended: Program2'))
click(1222,60);click(770,60);draw();yes(includes('process suspended'))
click(1222,60);click(1040,300);draw();yes(includes('Process awake: Program2'));love.keypressed('escape');click(770,60)
for i=1,4 do love.update()end;click(1222,60);draw();yes(includes('SESSION PROFILER'));yes(includes('0 / 0'))
print('PASS RESOURCE MANAGER PREVIEW: '..(count-preview_before)..' assertions (LÖVE callbacks mocked)')
love.quit();love=nil
print('PASS STUDIO PREVIEW: '..(count-start)..' assertions (LÖVE callbacks mocked, no rendering verification)')
return count
