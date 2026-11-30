-- Injected into the RC8 smoke fixture by run_rc8_integration.py, not game code.
;(function()
local before=checks
local S=dofile('sssl_test/sssl.lua');local A=dofile('sssl_test/rc8_adapter.lua')
local function vm(body,opts)
    local host=A(T,active,function() return G end)
    local p=assert(S.compile('PROGRAM QA\nWHEN MANUAL\n'..body..'\nEND'))
    local r=assert(S.new(p,host,opts));ok(r.emit('MANUAL',1));return r
end
local function drain(r) local i=0;while r.status().pending>0 do i=i+1;assert(i<3000);r.tick() end;return r.status() end
boot();G.OVERLAY_MENU=nil;G.action=nil;G.F_NO_SAVING=nil;G.CONTROLLER.locked=false
local saves=0;save_run=function()saves=saves+1 end
local c=center6('j_sssl_scaled','Joker','TestMod');local v=held6(c);v.ability.x_mult=12.25;v.custom_native={tag='sssl'};local key=key6(v)
local r=vm('UPLOAD JOKER 1',{upload={Joker=true}});local st=drain(r);eq(st.logs[#st.logs].level,'DONE');eq(#G.jokers.cards,0);eq(stored(key),1);eq(saves,1);eq(rev(g),1)
r=vm('IF STORAGE.JOKER == 1 AND INVENTORY.JOKER_FREE > 0\nDOWNLOAD JOKER 1\nEND',{download={Joker=true}});st=drain(r);eq(st.logs[#st.logs].level,'DONE');eq(stored(key),0);eq(#G.jokers.cards,1);eq(G.jokers.cards[1].ability.x_mult,12.25);eq(G.jokers.cards[1].custom_native.tag,'sssl');eq(saves,2);eq(rev(g),2);eq(g[transmod.PENDING],nil)
r=vm('UPLOAD JOKER 1');st=drain(r);eq(st.logs[#st.logs].level,'ERROR');eq(#G.jokers.cards,1);eq(rev(g),2)
-- Native menu gate must stop automation without a mutation.
r=vm('UPLOAD JOKER 1',{upload={Joker=true}});G.OVERLAY_MENU={};st=drain(r);G.OVERLAY_MENU=nil;eq(st.logs[#st.logs].level,'ERROR');eq(#G.jokers.cards,1);eq(rev(g),2)
-- Bound run identity must reject a stale scheduled job.
r=vm('UPLOAD JOKER 1',{upload={Joker=true}});boot();st=drain(r);eq(st.logs[#st.logs].level,'ERROR');eq(rev(g),0);eq(saves,2)
-- A real RC8 journal lock stops and locks the VM, with no automatic retry.
local center,k=stock();g[transmod.PENDING]={status='uncertain'};r=vm('DOWNLOAD JOKER 1',{download={Joker=true}});st=drain(r);ok(st.locked);eq(r.resume(),false);eq(stored(k),1);eq(saves,2);g[transmod.PENDING]=nil
-- Native save rejection after committed transfer is surfaced and never replayed.
boot();v=held6(center6('j_sssl_save','Joker'));key=key6(v);save_run=function()return false end;r=vm('UPLOAD JOKER 1',{upload={Joker=true}});st=drain(r);ok(st.locked);eq(stored(key),1);eq(#G.jokers.cards,0);eq(rev(g),1);eq(r.resume(),false)
print('PASS SSSL + RC8 actual transfer service: '..(checks-before)..' additional assertions (native game objects mocked)')
end)()
;(function()
local before=checks
local S=dofile('sssl_test/sssl.lua');local A=dofile('sssl_test/rc8_adapter.lua');local Supervisor=dofile('sssl_test/supervisor.lua')
boot();G.OVERLAY_MENU=nil;G.action=nil;G.F_NO_SAVING=nil;G.CONTROLLER.locked=false
local saves=0;save_run=function()saves=saves+1 end
local c1=held6(center6('j_sssl_super_a','Joker','TestMod'));c1.ability.x_mult=7.5;local k1=key6(c1)
local c2=held6(center6('j_sssl_super_b','Joker','TestMod'));c2.custom_native={tag='subroutine'};local k2=key6(c2)
local sup=Supervisor(S,A(T,active,function()return G end))
local up='PROGRAM UploadJob\nFUNCTION One(n)\nRETURN n + 1\nEND\nWHEN MANUAL\nUPLOAD JOKER One(0)\nEND'
ok((sup.register('A',up,{upload={Joker=true}})));ok((sup.register('B',up,{upload={Joker=true}})));eq(#sup.dispatch('MANUAL',1),2)
for i=1,16 do local before_rev=rev(g);local n=sup.tick();ok(rev(g)-before_rev<=1);if n==0 then break end end
eq(rev(g),2);eq(saves,2);eq(stored(k1),1);eq(stored(k2),1);eq(#G.jokers.cards,0)
ok(sup.remove('A'));ok(sup.remove('B'))
local down='PROGRAM DownloadJob\nFUNCTION Safe(n)\nRETURN n > 0\nEND\nWHEN MANUAL\nIF Safe(STORAGE.JOKER)\nDOWNLOAD JOKER 1\nEND\nEND'
ok((sup.register('C',down,{download={Joker=true}})));ok((sup.register('D',down,{download={Joker=true}})));eq(#sup.dispatch('MANUAL',2),2)
for i=1,16 do local before_rev=rev(g);local n=sup.tick();ok(rev(g)-before_rev<=1);if n==0 then break end end
eq(rev(g),4);eq(saves,4);eq(#G.jokers.cards,2);eq(stored(k1),0);eq(stored(k2),0)
local a,b=false,false;for _,c in ipairs(G.jokers.cards) do if c.ability.x_mult==7.5 then a=true end;if c.custom_native and c.custom_native.tag=='subroutine' then b=true end end;ok(a);ok(b)
-- Save rejection after one confirmed mutation trips the global supervisor lock.
ok(sup.remove('C'));ok(sup.remove('D'));ok((sup.register('E',up,{upload={Joker=true}})));ok((sup.register('F',up,{upload={Joker=true}})));eq(#sup.dispatch('MANUAL',3),2)
save_run=function()return false end;sup.tick();ok(sup.status().locked);eq(sup.status().fault.program,'E');eq(sup.status().programs[2].status.pending,0);eq(rev(g),5);eq(#G.jokers.cards,1);eq(sup.tick(),0);eq(sup.resume(),false);eq(sup.dispatch('MANUAL',4),nil);eq(rev(g),5)
print('PASS SSSL SUPERVISOR + RC8: '..(checks-before)..' additional assertions (native objects mocked)')
end)()
;(function()
local before=checks
local S=dofile('sssl_test/sssl.lua');local A=dofile('sssl_test/rc8_adapter.lua');local Supervisor=dofile('sssl_test/supervisor.lua')
local C=dofile('sssl_test/workspace_codec.lua');local W=dofile('sssl_test/workspace.lua');local Store=dofile('sssl_test/love_workspace_store.lua')
local files={};local failwrite=false
local fs={getInfo=function(k) if files[k] then return {type='file',size=#files[k]} end end,read=function(k)return files[k]end,write=function(k,v) if failwrite then files[k]=v:sub(1,10);return false end;files[k]=v;return true end}
boot();G.OVERLAY_MENU=nil;G.action=nil;G.F_NO_SAVING=nil;G.CONTROLLER.locked=false
local saves=0;save_run=function()saves=saves+1 end
local c=held6(center6('j_sssl_workspace','Joker','TestMod'));c.ability.x_mult=19.25;c.custom_native={tag='workspace'};local key=key6(c)
local up='PROGRAM Vault\nWHEN MANUAL\nUPLOAD JOKER 1\nEND'
local down='PROGRAM Restore\nWHEN MANUAL\nDOWNLOAD JOKER 1\nEND'
local function open()return assert(W(S,C,Supervisor,A(T,active,function()return G end),Store(C,fs))) end
local function drain(w)for i=1,20 do if w.tick()==0 then return end end;error('workspace drain failed') end
local w=open();ok((w.import_source('vault','Vault',up,0)));ok((w.create('restore','Restore',down,1)));eq(w.status().revision,2);eq(rev(g),0);eq(saves,0)
ok((w.activate('vault',{upload={Joker=true}},2)));eq(#w.dispatch('MANUAL',1,'vault'),1);drain(w);eq(rev(g),1);eq(stored(key),1);eq(#G.jokers.cards,0);eq(saves,1)
ok((w.activate('restore',{download={Joker=true}},2)));eq(#w.dispatch('MANUAL',2,'restore'),1);ok((w.close()));eq(w.tick(),0)
w=open();eq(#w.status().runtime.programs,0);eq(w.status().runtime.last_dispatch_id,0);eq(w.tick(),0);eq(rev(g),1);eq(stored(key),1);eq(saves,1)
ok((w.activate('restore',{},2)));eq(#w.dispatch('MANUAL',1,'restore'),1);drain(w);eq(rev(g),1);eq(stored(key),1);eq(saves,1);ok((w.deactivate('restore')))
ok((w.activate('restore',{download={Joker=true}},2)));eq(#w.dispatch('MANUAL',2,'restore'),1);drain(w);eq(rev(g),2);eq(stored(key),0);eq(#G.jokers.cards,1);eq(G.jokers.cards[1].ability.x_mult,19.25);eq(G.jokers.cards[1].custom_native.tag,'workspace');eq(saves,2);eq(g[transmod.PENDING],nil)
-- A workspace configuration write failure cancels queued native effects.
ok((w.activate('vault',{upload={Joker=true}},2)));eq(#w.dispatch('MANUAL',3,'vault'),1);failwrite=true;eq(w.create('draft','Draft','PROGRAM',2),false);ok(w.status().locked);eq(w.tick(),0);eq(rev(g),2);eq(#G.jokers.cards,1);eq(saves,2);eq(Store(C,fs).load(),nil)
print('PASS SSSL WORKSPACE + RC8: '..(checks-before)..' additional assertions (native game and LÖVE FS mocked)')
end)()
;(function()
local before=checks
local S=dofile('sssl_test/sssl.lua');local A=dofile('sssl_test/rc8_adapter.lua');local Sup=dofile('sssl_test/supervisor.lua');local C=dofile('sssl_test/workspace_codec.lua');local W=dofile('sssl_test/workspace.lua');local E=dofile('sssl_test/editor.lua');local Studio=dofile('sssl_test/studio.lua')
boot();G.OVERLAY_MENU=nil;G.action=nil;G.F_NO_SAVING=nil;G.CONTROLLER.locked=false
local saves=0;save_run=function()saves=saves+1 end
local v=held6(center6('j_sssl_debug','Joker','TestMod'));v.ability.x_mult=23.5;v.custom_native={tag='studio'};local key=key6(v)
local data=C.empty();local store={load=function()return C.copy(data)end,commit=function(r,d)if r~=data.revision then return 'conflict' end;data=assert(C.copy(d));return 'ok'end}
local w=assert(W(S,C,Sup,A(T,active,function()return G end),store));local st=Studio(w,E,C)
local up='PROGRAM DebugUp\nWHEN MANUAL\nUPLOAD JOKER 1\nEND';local down='PROGRAM DebugDown\nWHEN MANUAL\nDOWNLOAD JOKER 1\nEND'
ok((st.create('up','Upload',up)));ok((st.compile()));ok((st.activate({upload={Joker=true}})));ok((st.breakpoints({3})));ok((st.run()));local n,id,why=st.tick();eq(n,0);eq(id,'up');eq(why,'breakpoint');eq(rev(g),0);eq(saves,0);eq(st.step(),1);eq(st.step(),1);eq(rev(g),0);eq(st.snapshot().debug.queue[1].transfer.remaining,1);eq(st.step(),1);eq(rev(g),1);eq(saves,1);eq(stored(key),1);eq(#G.jokers.cards,0);eq(st.tick(),0);ok((st.stop()));ok((st.deactivate()));ok((st.resume()))
ok((st.create('down','Download',down)));ok((st.compile()));ok((st.activate({download={Joker=true}})));ok((st.breakpoints({3})));ok((st.run()));n,id,why=st.tick();eq(why,'breakpoint');eq(st.step(),1);eq(st.step(),1);eq(st.step(),1);eq(rev(g),2);eq(saves,2);eq(#G.jokers.cards,1);eq(G.jokers.cards[1].ability.x_mult,23.5);eq(G.jokers.cards[1].custom_native.tag,'studio');eq(stored(key),0);ok((st.stop()));ok((st.deactivate()));ok((st.resume()))
-- Uncertain native save during a debugger step must globally lock and cancel other jobs.
ok((st.open('up')));ok((st.compile()));ok((st.activate({upload={Joker=true}})));ok((st.breakpoints({3})));ok((st.run()));ok((st.open('down')));ok((st.compile()));ok((st.activate({download={Joker=true}})));ok((st.run()));ok((st.open('up')))
n,id,why=st.tick();eq(why,'breakpoint');eq(st.step(),1);eq(st.step(),1);save_run=function()return false end;eq(st.step(),1);ok(w.status().locked);eq(w.status().runtime.programs[2].status.pending,0);eq(rev(g),3);eq(stored(key),1);eq(st.step(),0);eq(st.tick(),0);eq(st.resume(),false);eq(rev(g),3);eq(#G.jokers.cards,0)
print('PASS SSSL DEVELOPER STUDIO + RC8: '..(checks-before)..' additional assertions (native game objects mocked)')
end)()
;(function()
local before=checks
local originaleq=eq
local function eq(a,b,why)originaleq(a,b,(why or '')..' at test line '..debug.getinfo(2,'l').currentline)end
local function ok(a,why)originaleq(a,true,(why or '')..' at test line '..debug.getinfo(2,'l').currentline)end
local S=dofile('sssl_test/sssl.lua');local A=dofile('sssl_test/rc8_adapter.lua');local Sup=dofile('sssl_test/supervisor.lua');local C=dofile('sssl_test/workspace_codec.lua');local W=dofile('sssl_test/workspace.lua')
boot();G.OVERLAY_MENU=nil;G.action=nil;G.F_NO_SAVING=nil;G.CONTROLLER.locked=false
local saves=0;save_run=function()saves=saves+1 end
local a=held6(center6('j_sssl_hyper_a','Joker','TestMod'));a.ability.x_mult=41.25;a.custom_native={tag='hypervisor'};local ka=key6(a)
local b=held6(center6('j_sssl_hyper_b','Joker','TestMod'));b.ability.x_mult=3.5;local kb=key6(b)
local data=C.empty();local store={load=function()return C.copy(data)end,commit=function(r,d)if r~=data.revision then return 'conflict'end;data=assert(C.copy(d));return 'ok'end}
local function open()return assert(W(S,C,Sup,A(T,active,function()return G end),store))end
local up='PROGRAM UploadJob\nWHEN MANUAL\nUPLOAD JOKER 1\nEND';local down='PROGRAM DownloadJob\nWHEN MANUAL\nDOWNLOAD JOKER 1\nEND'
local w=open();ok((w.configure_hardware('micro')));ok((w.create('A','A',up,0)));ok((w.create('B','B',up,1)));ok((w.create('C','C',down,2)))
ok((w.activate('A',{upload={Joker=true}},3)));ok((w.activate('B',{upload={Joker=true}},3)));eq(w.activate('C',{download={Joker=true}},3),false);eq(w.hardware().reserved,12);eq(w.hardware().used_slots,2)
ok((w.set_priority('A','critical')));ok((w.set_priority('B','background')));ok((w.set_slice('A',1)));ok((w.set_slice('B',8)))
eq(#w.dispatch('MANUAL',1,'A'),1);eq(#w.dispatch('MANUAL',2,'B'),1);ok((w.suspend_process('B')))
local n,id=w.tick();eq(n,1);eq(id,'A');eq(rev(g),0);n,id=w.tick();eq(n,1);eq(id,'A');eq(rev(g),0);n,id=w.tick();eq(n,1);eq(id,'A');eq(rev(g),1);eq(saves,1);eq(#G.jokers.cards,1);eq(w.status().runtime.profile.confirmed,1)
local key_stored=stored(ka)==1 and ka or kb;ok(stored(key_stored)==1);ok((w.resume_process('B')))
for i=1,20 do local before_rev=rev(g);local n=w.tick();ok(rev(g)-before_rev<=1);ok(n<=8);if n==0 then break end end
eq(rev(g),2);eq(saves,2);eq(#G.jokers.cards,0);eq(stored(ka),1);eq(stored(kb),1);eq(w.status().runtime.profile.transfer_attempts,2);eq(w.status().runtime.profile.confirmed,2)
ok((w.deactivate('A')));ok((w.deactivate('B')));eq(w.hardware().reserved,0);ok((w.activate('C',{download={Joker=true}},3)));eq(#w.dispatch('MANUAL',3,'C'),1)
for i=1,20 do local before_rev=rev(g);local n=w.tick();ok(rev(g)-before_rev<=1);if n==0 then break end end
eq(rev(g),3);eq(saves,3);eq(#G.jokers.cards,1);eq(w.status().runtime.profile.confirmed,3)
eq(#w.dispatch('MANUAL',4,'C'),1);ok((w.suspend_process('C')));eq(w.tick(),0);ok((w.close()));w=open();eq(w.hardware().profile,'datacenter');eq(w.hardware().reserved,0);eq(w.status().runtime.profile.confirmed,0);eq(w.tick(),0);eq(rev(g),3)
ok((w.activate('C',{download={Joker=true}},3)));eq(#w.dispatch('MANUAL',1,'C'),1);for i=1,20 do if w.tick()==0 then break end end
eq(rev(g),4);eq(saves,4);eq(stored(ka),0);eq(stored(kb),0);eq(#G.jokers.cards,2);local aa,bb=false,false;for _,card in ipairs(G.jokers.cards)do if card.ability.x_mult==41.25 and card.custom_native and card.custom_native.tag=='hypervisor'then aa=true end;if card.ability.x_mult==3.5 then bb=true end end;ok(aa);ok(bb)
-- Uncertain save from a high-priority job globally stops other work and resource changes.
ok((w.deactivate('C')));ok((w.activate('A',{upload={Joker=true}},3)));ok((w.activate('B',{upload={Joker=true}},3)));ok((w.set_priority('A','critical')));ok((w.set_priority('B','background')));eq(#w.dispatch('MANUAL',2,'A'),1);eq(#w.dispatch('MANUAL',3,'B'),1);save_run=function()return false end
w.tick();ok(w.status().locked);eq(w.status().runtime.profile.transfer_attempts,2);eq(w.status().runtime.profile.confirmed,1);eq(w.status().runtime.profile.uncertain,1);eq(w.status().runtime.programs[2].status.pending,0);eq(w.configure_hardware('micro'),false);eq(w.resume_process('B'),false);eq(w.set_priority('B','critical'),false);eq(w.tick(),0);eq(rev(g),5);eq(#G.jokers.cards,1)
print('PASS SSSL HYPERVISOR + RC8: '..(checks-before)..' additional assertions (native game objects mocked)')
end)()
;(function()
local before=checks
local S=dofile('sssl_test/sssl.lua');local A=dofile('sssl_test/rc8_adapter.lua')
boot();G.OVERLAY_MENU=nil;G.action=nil;G.F_NO_SAVING=nil;G.CONTROLLER.locked=false
local saves=0;save_run=function()saves=saves+1 end
local card=held6(center6('j_sssl_stdlib','Joker','TestMod'));card.ability.x_mult=52.5;card.custom_native={tag='stdlib'};local key=key6(card)
local host=A(T,active,function()return G end)
local function run(body,opts)
 local p=assert(S.compile('PROGRAM LibraryQA\nWHEN MANUAL\n'..body..'\nEND'));local vm=assert(S.new(p,host,opts));ok(vm.emit('MANUAL',1));for i=1,30 do if vm.state().pending==0 then break end;local r=rev(g);vm.tick();ok(rev(g)-r<=1)end;eq(vm.state().pending,0);return vm.status()
end
local st=run('UPLOAD JOKER MATH.CLAMP(2, 1, 1)',{upload={Joker=true}});eq(st.logs[#st.logs].level,'DONE');eq(rev(g),1);eq(stored(key),1);eq(#G.jokers.cards,0);eq(saves,1)
local down='LET qty = TRANSFER.SAFE_QUANTITY(STORAGE.JOKER, INVENTORY.JOKER_FREE)\nIF qty > 0\nDOWNLOAD JOKER qty\nEND'
st=run(down,{});eq(st.logs[#st.logs].level,'ERROR');eq(rev(g),1);eq(stored(key),1)
st=run(down,{download={Joker=true}});eq(st.logs[#st.logs].level,'DONE');eq(rev(g),2);eq(stored(key),0);eq(#G.jokers.cards,1);eq(G.jokers.cards[1].ability.x_mult,52.5);eq(G.jokers.cards[1].custom_native.tag,'stdlib');eq(saves,2)
st=run('UPLOAD JOKER MATH.SQRT(-1)',{upload={Joker=true}});eq(st.logs[#st.logs].level,'ERROR');eq(rev(g),2);eq(saves,2);eq(#G.jokers.cards,1);eq(g[transmod.PENDING],nil)
print('PASS SSSL STANDARD LIBRARY + RC8: '..(checks-before)..' additional assertions (native objects mocked)')
end)()
;(function()
local before=checks
local function ok(v)eq(v,true)end
local S=dofile('sssl_test/sssl.lua');local A=dofile('sssl_test/rc8_adapter.lua');local Sup=dofile('sssl_test/supervisor.lua');local C=dofile('sssl_test/workspace_codec.lua');local W=dofile('sssl_test/workspace.lua');local P=dofile('sssl_test/package_manager.lua')(S,C)
boot();G.OVERLAY_MENU=nil;G.action=nil;G.F_NO_SAVING=nil;G.CONTROLLER.locked=false
local saves=0;save_run=function()saves=saves+1 end
local card=held6(center6('j_sssl_pkg','Joker','TestMod'));card.ability.x_mult=61.25;card.custom_native={tag='package'};local key=key6(card)
local data=C.empty();local reject=false;local store={load=function()return C.copy(data)end,commit=function(r,d)if reject then return 'uncertain' end;if r~=data.revision then return 'conflict'end;data=assert(C.copy(d));return 'ok'end}
local function open()return assert(W(S,C,Sup,A(T,active,function()return G end),store,P))end
local function pack(id,v,deps,body)return assert(P.pack(id,v,deps,'PROGRAM PackageQA\nWHEN MANUAL\n'..body..'\nEND'))end
local up=pack('vault','1.0.0',{},'UPLOAD JOKER 1');local down=pack('restore','1.0.0',{'vault@1.0.0'},'DOWNLOAD JOKER 1');local w=open()
eq(w.package_plan(down),nil);eq(w.package_install(down,0),false);eq(w.status().revision,0);ok(w.package_install(up,0));ok(w.package_install(down,1));eq(w.status().revision,2);eq(rev(g),0);eq(saves,0);eq(w.dispatch('MANUAL',1,'__pkg_vault'),nil);eq(w.tick(),0)
ok(w.activate('__pkg_vault',{},2));eq(#w.dispatch('MANUAL',1,'__pkg_vault'),1);for i=1,20 do if w.tick()==0 then break end end;eq(rev(g),0);eq(saves,0);ok(w.deactivate('__pkg_vault'))
ok(w.activate('__pkg_vault',{upload={Joker=true}},2));eq(#w.dispatch('MANUAL',2,'__pkg_vault'),1);for i=1,20 do if w.tick()==0 then break end end;eq(rev(g),1);eq(stored(key),1);eq(#G.jokers.cards,0);eq(saves,1);ok(w.deactivate('__pkg_vault'))
eq(w.package_remove('vault',2),false);eq(w.package_plan(pack('vault','2.0.0',{},'UPLOAD JOKER 1')),nil)
ok(w.activate('__pkg_restore',{download={Joker=true}},2));eq(#w.dispatch('MANUAL',3,'__pkg_restore'),1);ok(w.close());w=open();eq(w.tick(),0);eq(rev(g),1);eq(saves,1);eq(w.package_list()[1].active,false);eq(w.package_export('restore'),down)
ok(w.activate('__pkg_restore',{download={Joker=true}},2));eq(#w.dispatch('MANUAL',1,'__pkg_restore'),1);for i=1,20 do if w.tick()==0 then break end end;eq(rev(g),2);eq(stored(key),0);eq(#G.jokers.cards,1);eq(G.jokers.cards[1].ability.x_mult,61.25);eq(G.jokers.cards[1].custom_native.tag,'package');eq(saves,2)
ok(w.activate('__pkg_vault',{upload={Joker=true}},2));eq(#w.dispatch('MANUAL',2,'__pkg_vault'),1);reject=true;eq(w.package_install(pack('extra','1.0.0',{},'PRINT 1'),2),false);ok(w.status().locked);eq(w.tick(),0);eq(rev(g),2);eq(saves,2);eq(#G.jokers.cards,1);eq(g[transmod.PENDING],nil)
print('PASS SSSL PACKAGE MANAGER + RC8: '..(checks-before)..' additional assertions (native objects mocked)')
end)()
;(function()
local before=checks
local S=dofile('sssl_test/sssl.lua');local A=dofile('sssl_test/rc8_adapter.lua');local Sup=dofile('sssl_test/supervisor.lua');local C=dofile('sssl_test/workspace_codec.lua');local W=dofile('sssl_test/workspace.lua');local P=dofile('sssl_test/package_manager.lua')(S,C);local D=dofile('sssl_test/frame_driver.lua')
boot();G.OVERLAY_MENU=nil;G.action=nil;G.F_NO_SAVING=nil;G.CONTROLLER.locked=false
local saves=0;save_run=function()saves=saves+1 end
local card=held6(center6('j_sssl_genesis','Joker','TestMod'));card.ability.x_mult=77.5;card.custom_native={tag='genesis'};local key=key6(card)
local data=C.empty();local store={load=function()return C.copy(data)end,commit=function(r,d)if r~=data.revision then return 'conflict'end;data=assert(C.copy(d));return 'ok'end}
local w=assert(W(S,C,Sup,A(T,active,function()return G end),store,P));local settled=false;local d=D(w,active,function()return G end,function()return settled end)
local up='PROGRAM Up\nWHEN MANUAL\nUPLOAD JOKER 1\nEND';local down='PROGRAM Down\nWHEN MANUAL\nDOWNLOAD JOKER 1\nEND'
eq(w.create('up','Up',up,0),true);eq(w.create('down','Down',down,1),true);eq(w.activate('up',{upload={Joker=true}},2),true);eq(w.activate('down',{download={Joker=true}},2),true);eq(#w.dispatch('MANUAL',1,'up'),1)
eq(d.frame(1),0);eq(rev(g),0);settled=true;eq(d.frame(1),0);G.OVERLAY_MENU=true;eq(d.frame(2),0);eq(rev(g),0);G.OVERLAY_MENU=nil;G.CONTROLLER.locked=true;eq(d.frame(3),0);eq(rev(g),0);G.CONTROLLER.locked=false
for i=4,20 do local r=rev(g);d.frame(i);ok(rev(g)-r<=1);eq(d.frame(i),0)end;eq(rev(g),1);eq(stored(key),1);eq(saves,1);eq(#G.jokers.cards,0)
eq(#w.dispatch('MANUAL',2,'down'),1);eq(w.pause(),true);G.OVERLAY_MENU=true;eq(d.request_step('down'),true);eq(d.frame(21),0);eq(d.status().pending_step,'down');eq(rev(g),1);G.OVERLAY_MENU=nil;eq(d.frame(22),1);eq(d.status().pending_step,nil);eq(d.frame(22),0);eq(w.resume(),true)
for i=23,40 do local r=rev(g);d.frame(i);ok(rev(g)-r<=1);eq(d.frame(i),0)end;eq(rev(g),2);eq(stored(key),0);eq(saves,2);eq(#G.jokers.cards,1);eq(G.jokers.cards[1].ability.x_mult,77.5);eq(G.jokers.cards[1].custom_native.tag,'genesis')
eq(#w.dispatch('MANUAL',3,'up'),1);eq(d.close(),true);eq(d.frame(41),0);eq(w.status().closed,true);eq(rev(g),2);eq(saves,2);eq(#G.jokers.cards,1)
print('PASS SSSL GENESIS FRAME DRIVER + RC8: '..(checks-before)..' additional assertions (native objects mocked)')
end)()
