local S=dofile('src/sssl.lua');local Sup=dofile('src/supervisor.lua');local C=dofile('src/workspace_codec.lua');local W=dofile('src/workspace.lua')
local count=0
local function eq(a,b,why)count=count+1;assert(a==b,tostring(why or '')..' expected '..tostring(b)..', got '..tostring(a))end
local function yes(a,b)eq(a,true,b)end
local function script(body)return 'PROGRAM QA\nWHEN MANUAL\n'..body..'\nEND' end
local reads,moves=0,0
local host={read=function()reads=reads+1;return 5 end,transfer=function()moves=moves+1;return 'ok'end}
local s=Sup(S,host);local h=s.hardware();eq(h.profile,'datacenter');eq(h.slots,8);eq(h.memory,512);eq(h.instructions,64);eq(h.reserved,0);eq(#h.profiles,4)
h.profiles[1].slots=999;h.memory=0;eq(s.hardware().profiles[1].slots,2);eq(s.hardware().memory,512)
for _,x in ipairs({'bad',false,1,{}})do eq(s.configure_hardware(x),false)end
local simple=script('PRINT 1');local meta=S.describe(assert(S.compile(simple)));eq(meta.source_bytes,#simple);eq(meta.instructions,3)
yes(s.configure_hardware('micro'));eq(s.hardware().instructions,8);yes(s.register('A',simple));yes(s.register('B',simple));eq(s.hardware().reserved,12);eq(s.hardware().free,52);eq(s.register('C',simple),false)
yes(s.configure_hardware('edge'));yes(s.register('C',simple));eq(s.configure_hardware('micro'),false);eq(s.hardware().profile,'edge');eq(s.hardware().reserved,18);yes(s.remove('C'));yes(s.configure_hardware('micro'))
eq(s.register('Bad','PROGRAM'),false);eq(s.hardware().reserved,12);yes(s.remove('A'));yes(s.remove('B'));eq(s.hardware().reserved,0)
-- Large valid source must be rejected at memory admission without evicting anything.
local parts={'PROGRAM Large','WHEN MANUAL'};local expr='PRINT '..string.rep('1 + ',39)..'1'
for i=1,44 do parts[#parts+1]=expr end;parts[#parts+1]='END';parts[#parts+1]='#'..string.rep('x',7500)
local large=table.concat(parts,'\n');local mh,err=S.compile(large);assert(mh,err);local m=S.describe(mh);yes(m.instructions>3400);yes(m.source_bytes>12000);yes(s.register('BigA',large));yes(s.hardware().reserved>32);local before=s.hardware().reserved;local accepted,reason=s.register('BigB',large);eq(accepted,false);eq(reason,'virtual RAM reservation limit');eq(s.hardware().reserved,before);eq(s.state().registered,1);yes(s.configure_hardware('edge'));yes(s.register('BigB',large));eq(s.configure_hardware('micro'),false);yes(s.remove('BigA'));yes(s.remove('BigB'))
-- Weighted fair scheduler: continuously runnable programs with 1-op slices.
local q=Sup(S,host);local long=script('REPEAT 32\nREPEAT 32\nLET n = 1 + 2\nEND\nEND');local weights={'background','normal','high','critical'};local counts={}
for i,priority in ipairs(weights)do local id='P'..i;yes(q.register(id,long));yes(q.set_priority(id,priority));yes(q.set_slice(id,1));counts[id]=0 end
for _,n in ipairs({0,65,1.5,math.huge,0/0,'64'})do eq(q.set_slice('P1',n),false)end
eq(q.set_priority('P1','ultra'),false);eq(q.set_priority('UNKNOWN','normal'),false);eq(#q.dispatch('MANUAL',1),4)
for i=1,100 do local n,id=q.tick();eq(n,1);counts[id]=counts[id]+1 end
for i=1,4 do eq(counts['P'..i],10*i);local p=q.status().programs[i].resources;eq(p.stats.operations,10*i);eq(p.stats.wait_ticks,100-10*i);eq(p.weight,i)end
eq(q.status().profile.operations,100);eq(q.status().scheduler_ticks,100);eq(q.status().profile.slices,100);eq(q.status().idle_ticks,0)
-- Reconfiguration and slices must never expand global hard ceilings.
local b=Sup(S,host);yes(b.register('R',long));eq(#b.dispatch('MANUAL',1),1)
for _,profile in ipairs({'micro','edge','core','datacenter'})do yes(b.configure_hardware(profile));eq(b.tick(),b.hardware().instructions)end
yes(b.set_slice('R',7));eq(b.tick(64),7);eq(b.tick(3),3);eq(b.tick(65),0);eq(b.status().scheduler_ticks,6);eq(b.status().profile.operations,130)
-- Suspend retains an in-flight job, rejects new events, consumes receipt, and prevents stepping.
local t=Sup(S,host);local transfer=script('PRINT MONEY + MONEY + MONEY\nDOWNLOAD PLANET 3');yes(t.register('T',transfer,{download={Planet=true}}));yes(t.configure_hardware('micro'));eq(#t.dispatch('MANUAL',1),1);yes(t.set_slice('T',1));eq(t.tick(),1);local snap=t.debug_snapshot('T');yes(t.suspend_process('T'));eq(t.debug_snapshot('T').queue[1].pc,snap.queue[1].pc);local n,id,why=t.tick();eq(n,0);eq(id,nil);eq(why,'all pending processes suspended');eq(t.status().idle_ticks,1);eq(t.status().programs[1].resources.suspended,true);local report=t.dispatch('MANUAL',2,'T');eq(report[1].accepted,false);eq(report[1].reason,'process suspended');eq(t.dispatch('MANUAL',2),nil);yes(t.pause());eq(t.debug_step('T'),0);yes(t.resume_process('T'));eq(t.debug_step('T'),1);yes(t.resume());yes(t.set_slice('T',64))
local startmoves=moves;local startreads=reads
for i=1,40 do local r,m=reads,moves;local k=t.tick();yes(reads-r<=2);yes(moves-m<=1);yes(k<=8);if k==0 then break end end
eq(moves-startmoves,3);eq(t.status().profile.transfer_attempts,3);eq(t.status().profile.confirmed,3);eq(t.status().profile.read_attempts,3);eq(t.status().profile.debug_slices,1);eq(t.status().profile.rejected_events,1);eq(t.status().profile.accepted_events,1);eq(t.status().programs[1].status.pending,0)
local st=t.status();st.profile.confirmed=999;st.programs[1].resources.stats.confirmed=999;st.hardware.instructions=999;eq(t.status().profile.confirmed,3);eq(t.status().programs[1].resources.stats.confirmed,3);eq(t.hardware().instructions,8)
yes(t.remove('T'));eq(t.status().profile.confirmed,3);eq(t.hardware().reserved,0)
-- Breakpoint pause remains global; no suspension or alternate step can bypass it.
local d=Sup(S,host);yes(d.register('A',simple));yes(d.register('B',simple));yes(d.set_breakpoints('A',{3}));eq(#d.dispatch('MANUAL',1),2);n,id,why=d.tick();eq(n,0);eq(id,'A');eq(why,'breakpoint');eq(d.status().profile.breakpoints,1);eq(d.suspend_process('A'),false);eq(d.debug_step('B'),0);yes(d.suspend_process('B'));yes(d.cancel('A'));eq(d.status().profile.cancelled_jobs,1);eq(d.debug_step('B'),0);yes(d.resume());eq(d.tick(),0);yes(d.resume_process('B'));eq(d.tick(),3);eq(d.status().profile.operations,3)
-- Blocked outcomes are not confirmed. Uncertain/throwing host calls lock all processes.
for _,mode in ipairs({'blocked','uncertain','bogus','throw'})do
    local calls=0;local u=Sup(S,{read=host.read,transfer=function()calls=calls+1;if mode=='throw'then error('host exception')end;return mode,'test'end})
    for _,key in ipairs({'A','B'})do yes(u.register(key,script('UPLOAD JOKER 1'),{upload={Joker=true}}))end
    yes(u.set_priority('A','critical'));yes(u.set_priority('B','background'));eq(#u.dispatch('MANUAL',1),2);u.tick();eq(calls,1);local z=u.status();eq(z.profile.transfer_attempts,1);eq(z.profile.confirmed,0);eq(z.profile.blocked,mode=='blocked' and 1 or 0);eq(z.profile.uncertain,mode=='blocked' and 0 or 1);eq(z.locked,mode~='blocked')
    if mode~='blocked'then eq(z.programs[2].status.pending,0);eq(u.configure_hardware('micro'),false);eq(u.set_priority('B','critical'),false);eq(u.resume_process('B'),false);eq(u.tick(),0);eq(calls,1)end
end
-- Reentrant calls cannot modify reservations/scheduling while host effects run.
local r;r=Sup(S,{read=function()eq(r.configure_hardware('micro'),false);eq(r.suspend_process('A'),false);eq(r.set_priority('A','high'),false);eq(r.set_slice('A',1),false);eq(r.tick(),0);return 1 end,transfer=host.transfer});yes(r.register('A',script('PRINT MONEY')));eq(#r.dispatch('MANUAL',1),1);r.tick();eq(r.hardware().profile,'datacenter');eq(r.status().profile.read_attempts,1)
-- Workspace hardware settings, grants, counters and jobs are session-local.
local data=C.empty();local store={load=function()return C.copy(data)end,commit=function(rev,nextdata)if rev~=data.revision then return 'conflict'end;data=assert(C.copy(nextdata));return 'ok'end}
local w=assert(W(S,C,Sup,host,store));yes(w.create('A','A',simple,0));yes(w.configure_hardware('micro'));yes(w.activate('A',{},1));yes(w.set_priority('A','critical'));yes(w.set_slice('A',3));eq(#w.dispatch('MANUAL',1,'A'),1);yes(w.suspend_process('A'));eq(w.tick(),0);eq(w.status().revision,1);yes(w.close());eq(w.configure_hardware('edge'),false);eq(w.resume_process('A'),false)
w=assert(W(S,C,Sup,host,store));eq(w.hardware().profile,'datacenter');eq(w.hardware().reserved,0);eq(w.status().runtime.profile.operations,0);eq(w.get('A').active,false);yes(w.activate('A',{},1));eq(w.status().runtime.programs[1].resources.priority,'normal');eq(w.status().runtime.programs[1].resources.slice,64);eq(w.status().runtime.programs[1].resources.suspended,false);eq(w.tick(),0)
print('PASS HYPERVISOR: '..count..' assertions (admission, weighted fairness, process controls, profiling, lock and reload)')
return count
