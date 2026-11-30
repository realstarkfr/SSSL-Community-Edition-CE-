-- WORKSPACE offline tests: real temp-file persistence via a LÖVE-shaped IO shim,
-- injected failures, malformed records, and synthetic native host.
local S=dofile('src/sssl.lua');local C=dofile('src/workspace_codec.lua')
local Supervisor=dofile('src/supervisor.lua');local Store=dofile('src/love_workspace_store.lua');local Workspace=dofile('src/workspace.lua')
local checks=0
local function eq(a,b,why) checks=checks+1;assert(a==b,(why or 'workspace assertion')..': expected '..tostring(b)..', got '..tostring(a)) end
local function has(s,part) eq(type(s)=='string' and s:find(part,1,true)~=nil,true,part) end
local empty=C.empty();eq(C.encode(empty):sub(1,7),'SSSLW1\n');eq(C.decode(C.encode(empty)).revision,0)
local code='PROGRAM Test\r\nWHEN MANUAL\r\nPRINT "hello"\r\nEND\r\n'
local rec={schema=1,revision=17,entries={{id='alpha',label='Alpha',source=code},{id='Beta',label='Draft',source=''}}}
local bytes=assert(C.encode(rec));local out=assert(C.decode(bytes));eq(out.revision,17);eq(out.entries[1].source,code);eq(out.entries[2].source,'');eq(C.encode(out),bytes)
out.entries[1].source='new';eq(rec.entries[1].source,code)
for _,bad in ipairs({{}, {schema=2,revision=0,entries={}}, {schema=1,revision=-1,entries={}}, {schema=1,revision=0/0,entries={}}, {schema=1,revision=1e9+1,entries={}}, {schema=1,revision=0,entries={},grants={}}, {schema=1,revision=0,entries={[2]=rec.entries[1]}}, {schema=1,revision=0,entries={rec.entries[1],rec.entries[1]}}, {schema=1,revision=0,entries={{id='../bad',label='Bad',source=''}}}, {schema=1,revision=0,entries={{id='A',label='Bad\nlabel',source=''}}}, {schema=1,revision=0,entries={{id='A',label='Bad',source='\0'}}}, {schema=1,revision=0,entries={{id='A',label='Bad',source='',permissions={}}}}, setmetatable(C.empty(),{})}) do eq(C.encode(bad),nil) end
for i=0,#bytes-1 do eq(C.decode(bytes:sub(1,i)),nil,'truncation') end
for i=1,#bytes do local c=bytes:byte(i);local changed=bytes:sub(1,i-1)..string.char((c+1)%256)..bytes:sub(i+1);eq(C.decode(changed),nil,'single byte corruption') end
eq(C.decode(bytes..'x'),nil);eq(C.decode(string.rep('x',C.limits().record+1)),nil)
-- Even a valid checksum must not accept invalid framing, metadata or duplicates.
local function framed(body)
    local a,b=1,0;for i=1,#body do a=(a+body:byte(i))%65521;b=(b+a)%65521 end
    return 'SSSLW1\n'..string.format('%04x%04x',b,a)..'\n'..body
end
for _,body in ipairs({'01\n0\n','1\n33\n','1\n0\ntrailing','1\n1\n999999999999999\n','1\n1\n1\nA1\nX2\nx','1\n1\n1\nA1\nX1\n\0','1\n2\n1\nA1\nX0\n1\nA1\nY0\n','1\n1\n2\n../1\nX0\n'}) do eq(C.decode(framed(body)),nil) end
local big=C.empty();for i=1,16 do big.entries[i]={id='A'..i,label='A',source=string.rep('x',16384)} end;eq(type(C.encode(big)),'string');big.entries[17]={id='extra',label='X',source='x'};eq(C.encode(big),nil)
local many=C.empty();for i=1,32 do many.entries[i]={id='A'..i,label='A',source=''} end;eq(#assert(C.decode(assert(C.encode(many)))).entries,32);many.entries[33]={id='overflow',label='X',source=''};eq(C.encode(many),nil)
-- File-backed shim, no external runtime requirement for the shipped module.
local prefix=os.tmpname();os.remove(prefix)
local a='kingsofnine_sssl_workspace_a.dat';local b='kingsofnine_sssl_workspace_b.dat'
local function pathname(name) assert(name==a or name==b);return prefix..name end
local fs={}
function fs.getInfo(name) local f=io.open(pathname(name),'rb');if not f then return nil end;local n=f:seek('end');f:close();return {type='file',size=n} end
function fs.read(name) local f=assert(io.open(pathname(name),'rb'));local s=f:read('*a');f:close();return s,#s end
function fs.write(name,s) local f=assert(io.open(pathname(name),'wb'));assert(f:write(s));assert(f:close());return true end
local function remove() os.remove(pathname(a));os.remove(pathname(b)) end
local stock,moves=20,0
local host={read=function(p) if p=='STORAGE.JOKER' then return stock end;return 5 end,transfer=function(d,p) eq(d,'download');eq(p,'Joker');stock=stock-1;moves=moves+1;return 'ok' end}
local script='PROGRAM Restore\nWHEN MANUAL\nDOWNLOAD JOKER 1\nEND\nWHEN ROUND_START\nDOWNLOAD JOKER 1\nEND'
local function drain(w) for i=1,100 do local n=w.tick();if n==0 then return end end;error('workspace queue not drained') end
local ok,err=pcall(function()
    local st=Store(C,fs);eq(st.load().revision,0);local w=assert(Workspace(S,C,Supervisor,host,st));eq(w.status().count,0);eq(w.tick(),0)
    eq(w.create('draft','Incomplete','PROGRAM',0),true);eq(w.status().revision,1);eq(w.check('draft'),nil);eq(w.activate('draft',{},1),false)
    eq(w.create('stale','Stale','',0),false);eq(w.create('../bad','Bad','',1),false);eq(w.import_source('restore','Restore',script,1),true);eq(w.status().revision,2)
    eq(st.load().entries[2].source,script);eq(w.export_source('restore'),script);eq(w.import_source('restore','Duplicate',script,2),false)
    local desc,listing=w.check('restore');eq(desc.name,'RESTORE');eq(desc.permissions[1].partition,'Joker');eq(type(listing.handlers.MANUAL),'table');listing.handlers.MANUAL[1].op='EVIL'
    local got=w.get('restore');got.source='tampered';eq(w.get('restore').source,script);local list=w.list();list[1].id='bad';eq(w.list()[1].id,'draft')
    eq(w.dispatch('MANUAL',1,'restore'),nil);eq(w.activate('restore',nil,2),false);eq(w.activate('restore',{upload={Joker=true}},2),false);eq(w.activate('restore',{download={Joker=1}},2),false);eq(w.activate('restore',{},1),false)
    eq(w.activate('restore',{},2),true);eq(w.replace('restore','Edit',script,2),false);eq(w.delete('restore',2),false);eq(w.dispatch('ROUND_START',1,'restore'),nil);eq(w.dispatch('MANUAL',1),nil)
    eq(#w.dispatch('MANUAL',1,'restore'),1);drain(w);eq(moves,0);eq(w.status().runtime.programs[1].status.logs[1].level,'ERROR');eq(w.deactivate('restore'),true)
    local grants={download={Joker=true}};eq(w.activate('restore',grants,2),true);grants.download.Joker=false;eq(#w.dispatch('MANUAL',2,'restore'),1);drain(w);eq(moves,1)
    eq(#w.dispatch('MANUAL',3,'restore'),1);eq(w.close(),true);eq(w.tick(),0);eq(w.status().closed,true);eq(w.create('new','New','',2),false)
    local reopened=assert(Workspace(S,C,Supervisor,host,Store(C,fs)));eq(reopened.status().revision,2);eq(reopened.status().runtime.last_dispatch_id,0);eq(#reopened.status().runtime.programs,0);eq(reopened.tick(),0);eq(moves,1);eq(reopened.get('restore').active,false)
    eq(reopened.activate('restore',{},2),true);eq(#reopened.dispatch('MANUAL',1,'restore'),1);drain(reopened);eq(moves,1);eq(reopened.deactivate('restore'),true)
    eq(reopened.replace('draft','Fixed',code,2),true);eq(reopened.check('draft').name,'TEST');eq(reopened.delete('draft',3),true);eq(reopened.status().revision,4);eq(st.load().revision,4);eq(#st.load().entries,1)
    -- An existing second view cannot overwrite newer configuration; lock stops queued work.
    local second=assert(Workspace(S,C,Supervisor,host,Store(C,fs)));eq(second.activate('restore',{download={Joker=true}},4),true);eq(#second.dispatch('MANUAL',1,'restore'),1)
    eq(reopened.create('next','Next',code,4),true);eq(second.create('other','Other',code,4),false);eq(second.status().locked,true);eq(second.tick(),0);eq(moves,1);eq(second.status().runtime.programs[1].status.pending,0);eq(second.resume(),false);eq(st.load().revision,5)
    -- A corrupt slot or a missing predecessor is never silently treated as a fresh workspace.
    local backup=fs.read(b);eq(fs.write(b,'broken'),true);local d,e=st.load();eq(d,nil);has(e,'slot error');eq(Workspace(S,C,Supervisor,host,st),nil);eq(fs.write(b,backup),true);eq(st.load().revision,5)
    os.remove(pathname(b));eq(st.load(),nil);eq(fs.write(b,backup),true);eq(st.load().revision,5)
    -- Torn write: leave a damaged alternate slot, stop pending work and reject reload.
    local failfs={getInfo=fs.getInfo,read=fs.read,write=function(name,s) fs.write(name,s:sub(1,12));return false,'disk full' end}
    local torn=assert(Workspace(S,C,Supervisor,host,Store(C,failfs)));eq(torn.activate('restore',{download={Joker=true}},5),true);eq(#torn.dispatch('MANUAL',1,'restore'),1);eq(torn.create('bad','Bad',code,5),false);eq(torn.status().locked,true);eq(torn.tick(),0);eq(moves,1);eq(st.load(),nil)
    eq(fs.write(b,backup),true);eq(st.load().revision,5)
    local wrongfs={getInfo=fs.getInfo,read=fs.read,write=function()return true end};local liar=assert(Workspace(S,C,Supervisor,host,Store(C,wrongfs)));eq(liar.create('bad','Bad',code,5),false);eq(liar.status().locked,true);eq(st.load().revision,5)
end)
remove();assert(ok,err)
-- Session-level boundaries: stored library vs active registrations, safe blocked commit,
-- unexpected store exception, reentrant call, and native uncertainty.
local current=C.empty();local mem={load=function() return assert(C.copy(current)) end,commit=function(r,d) if r~=current.revision then return 'conflict' end;current=assert(C.copy(d));return 'ok' end}
local w=assert(Workspace(S,C,Supervisor,host,mem))
for i=1,32 do eq(w.create('P'..i,'P'..i,code,i-1),true) end
eq(w.create('P33','Too many',code,32),false);eq(w.status().count,32);eq(w.status().revision,32);eq(w.status().locked,false)
for i=1,8 do eq(w.activate('P'..i,{},32),true) end
eq(w.activate('P9',{},32),false);eq(w.deactivate('P1'),true);eq(w.activate('P9',{},32),true)
local block={load=mem.load,commit=function()return 'blocked','read only' end};local x=assert(Workspace(S,C,Supervisor,host,block));eq(x.delete('P1',32),false);eq(x.status().revision,32);eq(x.status().locked,false)
local badstore={load=mem.load,commit=function()error('unknown write state')end};x=assert(Workspace(S,C,Supervisor,host,badstore));eq(x.delete('P1',32),false);eq(x.status().locked,true);eq(x.status().revision,32)
local reentrant;local re={load=function()return C.empty()end,commit=function(r,d)eq(reentrant.create('evil','Evil','',r),false);eq(reentrant.tick(),0);eq(reentrant.close(),false);return 'ok' end};reentrant=assert(Workspace(S,C,Supervisor,host,re));eq(reentrant.create('P','P',code,0),true);eq(reentrant.status().count,1)
local memory=C.empty();local store={load=function()return memory end,commit=function(r,d)memory=assert(C.copy(d));return 'ok'end}
local calls=0;local native={read=host.read,transfer=function()calls=calls+1;return 'uncertain','native save rejected' end}
local u=assert(Workspace(S,C,Supervisor,native,store));eq(u.create('A','A',script,0),true);eq(u.create('B','B',script,1),true);eq(u.activate('A',{download={Joker=true}},2),true);eq(u.activate('B',{download={Joker=true}},2),true);eq(#u.dispatch('MANUAL',1,'A'),1);eq(#u.dispatch('MANUAL',2,'B'),1);u.tick();eq(u.status().locked,true);eq(u.status().runtime.locked,true);eq(u.tick(),0);eq(calls,1);eq(u.create('C','C','',2),false);eq(u.resume(),false);eq(u.status().runtime.programs[2].status.pending,0)
print('PASS WORKSPACE: '..checks..' assertions (codec, real temp-file shim, lifecycle, failures)')
return checks
