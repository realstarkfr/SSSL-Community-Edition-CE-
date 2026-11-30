local S=dofile('src/sssl.lua');local C=dofile('src/workspace_codec.lua');local P=dofile('src/package_manager.lua')(S,C)
local W=dofile('src/workspace.lua');local Sup=dofile('src/supervisor.lua');local Store=dofile('src/love_workspace_store.lua');local E=dofile('src/editor.lua');local Studio=dofile('src/studio.lua')
local checks=0
local function eq(a,b,why)checks=checks+1;assert(a==b,tostring(why or 'package assertion')..': expected '..tostring(b)..', got '..tostring(a))end
local function yes(v,why)eq(v,true,why)end
local src='PROGRAM QA\nWHEN MANUAL\nPRINT 42\nEND\n'
local transfer='PROGRAM Vault\nWHEN MANUAL\nDOWNLOAD JOKER 1\nEND'
local function pack(id,v,deps,source)return assert(P.pack(id,v,deps or {},source or src))end
local a=pack('base','1.0.0');local a2=pack('base','1.1.0');local b=pack('child','1.0.0',{'base@1.0.0'},transfer)
local meta=assert(P.inspect(b));eq(meta.id,'child');eq(meta.key,'__pkg_child');eq(meta.version,'1.0.0');eq(meta.source,transfer);eq(meta.dependencies[1].id,'base');eq(meta.dependencies[1].version,'1.0.0');eq(meta.permissions[1].direction,'download');eq(meta.permissions[1].partition,'Joker');eq(meta.events[1],'MANUAL');eq(P.inspect(a).name,'QA');eq(P.inspect((a:gsub('\n','\r\n'))).bundle,a);eq(P.pack('base','1.0.0',{},(src:gsub('\n','\r\n'))),a);eq(P.pack('base','1.0.0',{},src..'\r'),nil);eq(P.compare('1.10.0','1.2.9'),1);eq(P.compare('0.9.9','1.0.0'),-1);eq(P.compare('1.0.0','1.0.0'),0);eq(P.compare('01.0.0','1.0.0'),nil)
for _,v in ipairs({'1','1.2','1.2.3.4','01.0.0','-1.0.0','1.0.0-rc1','1.0.100000','1.0.0\n'})do eq(P.pack('test',v,{},src),nil)end
for _,id in ipairs({'','../path','UPPER','x.y','x-y','1foo',string.rep('a',33),'__pkg_x'})do eq(P.pack(id,'1.0.0',{},src),nil)end
for _,deps in ipairs({{'base@01.0.0'},{'base@1.0.0','base@2.0.0'},{'test@1.0.0'},{'../../a@1.0.0'},{[2]='base@1.0.0'},{'a@1.0.0',enabled=true},{1},{'a@1.0.0','b@1.0.0','c@1.0.0','d@1.0.0','e@1.0.0','f@1.0.0','g@1.0.0','h@1.0.0','i@1.0.0'},setmetatable({}, {})})do eq(P.pack('test','1.0.0',deps,src),nil)end
eq(P.pack('test','1.0.0',{},'PROGRAM'),nil);eq(P.pack('test','1.0.0',{},string.rep('x',16384)),nil);eq(P.pack('test','1.0.0',{},'\0'),nil)
eq(pack('sort','1.0.0',{'b@1.0.0','a@1.0.0'}),pack('sort','1.0.0',{'a@1.0.0','b@1.0.0'}))
-- All single-byte alterations and truncations of a known bundle are rejected.
for i=0,#b-1 do eq(P.inspect(b:sub(1,i)),nil,'truncation')end
for i=1,#b do eq(P.inspect(b:sub(1,i-1)..string.char((b:byte(i)+1)%256)..b:sub(i+1)),nil,'altered bundle')end
eq(P.inspect(b..'x'),nil);eq(P.inspect(b:gsub('1.0.0','2.0.0',1)),nil)
local function entry(raw)local p=assert(P.inspect(raw));return {id=p.key,label=p.id..'@'..p.version,source=raw}end
local cyc={entry(pack('x','1.0.0',{'y@1.0.0'})),entry(pack('y','1.0.0',{'x@1.0.0'}))};eq(P.catalog(cyc),nil);eq(P.catalog({entry(b)}),nil);eq(P.catalog({entry(a),entry(a)}),nil)
local wrong=entry(a);wrong.label='wrong';eq(P.catalog({wrong}),nil)
local files,failwrite,writes={},false,0;local fs={getInfo=function(k)if files[k]then return {type='file',size=#files[k]}end end,read=function(k)return files[k]end,write=function(k,v)writes=writes+1;if failwrite then files[k]=v:sub(1,20);return false end;files[k]=v;return true end}
local moves=0;local host={read=function()return 20 end,transfer=function()moves=moves+1;return 'ok'end}
local function open()return assert(W(S,C,Sup,host,Store(C,fs),P))end
local w=open();eq(w.package_plan(b),nil);eq(w.package_install(b,0),false);eq(writes,0);eq(w.status().revision,0)
eq(w.create('__pkg_fake','Fake',src,0),false);eq(w.create('__PKG_fake','Fake',src,0),false)
local plan=assert(w.package_plan(a));eq(plan.revision,0);eq(plan.source,src);eq(writes,0);yes(w.package_install((a:gsub('\n','\r\n')),0));eq(writes,1);eq(w.package_install(a,1),false);eq(w.package_install(a2,0),false);eq(w.get('__pkg_base').active,false);eq(w.get('__pkg_base').managed,true);eq(w.replace('__pkg_base','Tamper',src,1),false);eq(w.delete('__pkg_base',1),false);eq(w.package_export('base'),a)
yes(w.package_install(b,1));eq(writes,2);eq(w.package_list()[2].id,'child');eq(w.package_plan(a2),nil);eq(w.package_remove('base',2),false);eq(w.status().revision,2);eq(w.dispatch('MANUAL',1,'__pkg_child'),nil);eq(w.tick(),0);eq(moves,0)
local st=Studio(w,E,C);yes(st.open('__pkg_child'));eq(st.snapshot().managed,true);eq(st.insert('x'),false);yes(st.compile());yes(st.activate({}));yes(st.run());for i=1,10 do w.tick()end;eq(moves,0);yes(st.deactivate());yes(w.activate('__pkg_child',{download={Joker=true}},2));eq(w.package_remove('child',2),false);eq(w.package_plan(pack('child','2.0.0',{'base@1.0.0'},transfer)),nil);eq(#w.dispatch('MANUAL',2,'__pkg_child'),1);yes(w.close());eq(moves,0)
w=open();eq(w.status().revision,2);eq(#w.status().runtime.programs,0);eq(w.tick(),0);eq(moves,0);eq(w.package_list()[2].active,false);eq(w.package_export('child'),b)
eq(W(S,C,Sup,host,Store(C,fs)),nil,'older host cannot activate managed packages without module');yes(w.package_remove('child',2));eq(w.package_remove('base',2),false);plan=assert(w.package_plan(a2));eq(plan.previous,'1.0.0');yes(w.package_install(a2,3));eq(w.package_export('base'),a2);eq(w.package_install(a,4),false);eq(w.package_install(b,4),false)
local b2=pack('child','2.0.0',{'base@1.1.0'},transfer);yes(w.package_install(b2,4));eq(w.status().revision,5);yes(w.activate('__pkg_child',{download={Joker=true}},5));eq(#w.dispatch('MANUAL',1,'__pkg_child'),1);for i=1,10 do w.tick()end;eq(moves,1)
-- Failed commit stops queued work and must not expose candidate as installed.
eq(#w.dispatch('MANUAL',2,'__pkg_child'),1);failwrite=true;eq(w.package_install(pack('extra','1.0.0'),5),false);eq(w.status().locked,true);eq(w.get('__pkg_extra'),nil);eq(w.tick(),0);eq(moves,1);eq(Store(C,fs).load(),nil)
-- Package capacity obeys original workspace limit (no hidden database).
local d=C.empty();for i=1,32 do d.entries[i]={id='P'..i,label='P',source=''}end
local full=assert(W(S,C,Sup,host,{load=function()return d end,commit=function()error('must not write')end},P));eq(full.package_plan(a),nil);eq(full.package_install(a,0),false)
-- Native UI preview: actual clipboard review, confirmation, read-only source, export, removal.
local g,drawn,clip,mem={},{},(a:gsub('\n','\r\n')),{}
for _,k in ipairs({'setColor','rectangle','circle','setScissor','setFont','clear','push','pop','scale'})do g[k]=function()end end
g.newFont=function()return {getWidth=function(_,s)return #s*8 end}end;g.getDimensions=function()return 1280,800 end;g.print=function(s)drawn[#drawn+1]=s end
love={graphics=g,keyboard={setKeyRepeat=function()end,isDown=function()return false end},filesystem={getInfo=function(k)if mem[k]then return {type='file',size=#mem[k]}end end,read=function(k)return mem[k]end,write=function(k,v)mem[k]=v;return true end},system={getClipboardText=function()return clip end,setClipboardText=function(s)clip=s end},mouse={getPosition=function()return 300,200 end}}
dofile('main.lua');love.load()
local function draw()drawn={};love.draw()end
local function includes(str)for _,v in ipairs(drawn)do if v:find(str,1,true)then return true end end;return false end
local function click(x,y)draw();love.mousepressed(x,y,1)end
click(1120,98);draw();yes(includes('PACKAGE MANAGER'));yes(includes('0 installed'));click(520,205);draw();yes(includes('IMPORT REVIEW: base @ 1.0.0'));yes(includes('Permissions are NOT granted'));yes(includes('0 installed'));clip='changed after review';click(700,205);draw();yes(includes('1 installed'));yes(includes('Installed base @ 1.0.0 (inactive)'));click(835,205);eq(clip,a);click(970,205);draw();yes(includes('__pkg_base'));love.textinput('BROKEN');click(600,60);draw();yes(includes('Compiled: QA'));click(1120,98);click(1100,205);draw();yes(includes('Confirm removal'));yes(includes('1 installed'));click(1100,205);draw();yes(includes('0 installed'));love.quit();love=nil
print('PASS PACKAGE MANAGER: '..checks..' assertions (codec, version graph, atomic persistence, permissions, preview callbacks)')
return checks
