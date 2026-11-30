local S=dofile('src/sssl.lua')
local count=0
local function eq(a,b,why) count=count+1;assert(a==b,(why or 'assertion')..': expected '..tostring(b)..' got '..tostring(a)) end
local function compile(body) return assert(S.compile('PROGRAM Test\nWHEN MANUAL\n'..body..'\nEND')) end
local stock,inventory,calls=10,0,0
local host={read=function(path) if path=='STORAGE.PLANET' then return stock elseif path=='INVENTORY.FREE' then return 5-inventory end;return nil,'unavailable' end,transfer=function(d,p) calls=calls+1;if d=='download' and p=='Planet' and stock>0 and inventory<5 then stock=stock-1;inventory=inventory+1;return 'ok' end;return 'blocked','capacity' end}
local function run(body,h,opts)
    local vm=assert(S.new(compile(body),h or host,opts));eq(vm.emit('MANUAL',1),true);local i=0;while vm.status().pending>0 do i=i+1;assert(i<5000);vm.tick() end;return vm,vm.status().logs
end
local _,l=run('LET x = 0\nREPEAT 5\nSET x = x + 2\nEND\nIF x == 10 AND NOT FALSE\nPRINT x\nELSE\nPRINT 0\nEND');eq(tonumber(l[1].message),10);eq(l[2].level,'DONE')
_,l=run('PRINT 2 + 3 * 4\nPRINT (2 + 3) * 4\nPRINT 8 - 3 - 2\nPRINT 8 / 2\nPRINT 9 % 4\nPRINT FALSE AND (1 / 0 == 0)\nPRINT TRUE OR (1 / 0 == 0)');eq(tonumber(l[1].message),14);eq(tonumber(l[2].message),20);eq(tonumber(l[3].message),3);eq(tonumber(l[4].message),4);eq(tonumber(l[5].message),1);eq(l[6].message,'false');eq(l[7].message,'true')
_,l=run('LET x = FALSE\nIF x\nPRINT "wrong"\nELSE\nPRINT "right # comment" # ignored\nEND\nREPEAT 0\nPRINT "wrong"\nEND');eq(l[1].message,'right # comment');eq(#l,2)
_,l=run('LET x = 0\nREPEAT 2\nREPEAT 3\nSET x = x + 1\nEND\nEND\nPRINT x');eq(tonumber(l[1].message),6)
for _,b in ipairs({'PRINT 1 / 0','PRINT 999999999999 * 999999999999','SET x = 1','PRINT missing','IF 1\nPRINT 1\nEND','REPEAT 33\nPRINT 1\nEND','DOWNLOAD PLANET 0','DOWNLOAD PLANET 9','DOWNLOAD PLANET 1.5','DOWNLOAD PLANET 1','PRINT STORAGE.MODDED'}) do _,l=run(b);eq(l[#l].level,'ERROR',b) end
eq(calls,0,'no host mutation from denied or invalid program')
for _,bad in ipairs({'','PROGRAM X','PROGRAM X\nWHEN BAD\nEND','PROGRAM X\nWHEN MANUAL\nPRINT os.execute("test")\nEND','PROGRAM X\nWHEN MANUAL\nUPLOAD ALL 1\nEND','PROGRAM X\nWHEN MANUAL\nELSE\nEND','PROGRAM X\nWHEN MANUAL\nIF TRUE\nEND','PROGRAM X\nWHEN MANUAL\nPRINT "unterminated\nEND','PROGRAM X\nWHEN MANUAL\nPRINT 1; PRINT 2\nEND','PROGRAM X\nWHEN MANUAL\nEND\nWHEN MANUAL\nEND','PROGRAM X\nWHEN MANUAL\nPRINT '..string.rep('(',21)..'1'..string.rep(')',21)..'\nEND',string.rep('a',16385)}) do eq(S.compile(bad),nil,'invalid source') end
local vm=assert(S.new(compile('IF STORAGE.PLANET >= 3\nDOWNLOAD PLANET 3\nEND'),host,{download={Planet=true}}));eq(vm.emit('MANUAL',1),true);eq(vm.emit('MANUAL',2),false);vm.tick();eq(calls,1);eq(stock,9);vm.tick();eq(calls,2);vm.tick();eq(calls,3);vm.tick();eq(stock,7);eq(inventory,3);eq(vm.status().pending,0);eq(vm.emit('MANUAL',1),false)
local v,log=run('DOWNLOAD PLANET 4\nPRINT "never"',host,{download={Planet=true}});eq(stock,5);eq(inventory,5);eq(log[#log].level,'ERROR');eq(v.status().locked,false);eq(log[#log].message:find('2 confirmed',1,true)~=nil,true)
local h={read=host.read,transfer=function() error('foreign exception') end};v,log=run('DOWNLOAD PLANET 1',h,{download={Planet=true}});eq(v.status().locked,true);eq(v.resume(),false);eq(v.emit('MANUAL',2),false)
local _,log=run('REPEAT 32\nREPEAT 32\nPRINT 1\nEND\nEND');eq(log[#log].level,'ERROR');eq(log[#log].message,'instruction budget exceeded');eq(#log,64)
vm=assert(S.new(compile('PRINT 1'),host));eq(vm.emit('MANUAL',1),true);eq(vm.pause(),true);eq(vm.tick(),0);eq(vm.resume(),true);eq(vm.cancel(),true);eq(vm.status().pending,0);eq(vm.emit('MANUAL',1),false);eq(vm.emit('MANUAL',2),true);eq(vm.tick(65),0);vm.tick();eq(vm.status().pending,0)
local f=assert(io.open('examples/auto_planet.sssl'));local p=assert(S.compile(f:read('*a')));f:close();eq(S.describe(p).events[1],'ROUND_START');eq(S.describe(p).name,'AUTOPLANET')
for _,name in ipairs({'organize','computation'}) do f=assert(io.open('examples/'..name..'.sssl'));eq(type(S.compile(f:read('*a'))),'table');f:close() end
-- Bound read work separately from bytecode steps; queue different events FIFO.
local reads=0;local rh={read=function()reads=reads+1;return 1 end,transfer=host.transfer}
vm=assert(S.new(compile('PRINT MONEY + MONEY + MONEY + MONEY + MONEY'),rh));eq(vm.emit('MANUAL',1),true);vm.tick();eq(reads,2);vm.tick();eq(reads,4);vm.tick();eq(reads,5);eq(tonumber(vm.status().logs[1].message),5);eq(vm.status().pending,0)
local events=assert(S.compile('PROGRAM Events\nWHEN MANUAL\nPRINT "manual"\nEND\nWHEN SHOP_ENTER\nPRINT "shop"\nEND'));vm=assert(S.new(events,host));eq(vm.emit('MANUAL',1),true);eq(vm.emit('SHOP_ENTER',2),true);eq(vm.emit('MANUAL',3),false);eq(vm.emit('SHOP_ENTER',1),false);vm.tick();eq(vm.status().logs[1].message,'manual');eq(vm.status().logs[3].message,'shop');eq(vm.status().pending,0);eq(vm.emit('MANUAL',3),true);vm.tick();eq(vm.status().pending,0)
-- Deterministic mutation/fuzz corpus: compiler must return a handle or diagnostic, never escape.
math.randomseed(9127);local alphabet='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789\n ()+-*/.#_"=<>!'
for i=1,500 do local a={};for j=1,math.random(1,160) do local k=math.random(#alphabet);a[j]=alphabet:sub(k,k) end;local ok,p,e=pcall(S.compile,table.concat(a));eq(ok,true);eq(p==nil and type(e)=='string' or type(p)=='table',true) end
print('PASS SSSL: '..count..' assertions (Lua runtime, synthetic host)')

local baseline=count
local function source(s) return assert(S.compile(s)) end
local function run_source(s,h,opts)
    local v=assert(S.new(source(s),h or host,opts));eq(v.emit('MANUAL',1),true)
    local i=0;while v.status().pending>0 do i=i+1;assert(i<3000);v.tick() end;return v.status().logs
end
local program=[[
PROGRAM Functions
FUNCTION Clamp(n, low, high)
    IF n < low
        RETURN low
    ELSE
        IF n > high
            RETURN high
        END
        RETURN n
    END
END
FUNCTION Twice(n)
    RETURN n * 2
END
FUNCTION Weighted(a, b)
    LET result = 0
    REPEAT b
        SET result = result + Twice(a)
    END
    RETURN result
END
WHEN MANUAL
    LET n = 50
    PRINT Clamp(Weighted(3, 4), 0, 20)
    PRINT n
    PRINT Later()
    ASSERT n == 50, "caller scope changed"
    PRINT FALSE AND Twice(1 / 0) == 1
END
FUNCTION Later()
    RETURN TRUE
END
]]
local log=run_source(program);eq(tonumber(log[1].message),20);eq(tonumber(log[2].message),50);eq(log[3].message,'true');eq(log[4].message,'false');eq(log[5].level,'DONE')
local tests={
 {'FUNCTION F(a,a)\nRETURN a\nEND','duplicate parameter'},
 {'FUNCTION F()\nRETURN 1\nEND\nFUNCTION F()\nRETURN 2\nEND','duplicate function'},
 {'FUNCTION F()\nIF TRUE\nRETURN 1\nEND\nEND','may exit without RETURN'},
 {'FUNCTION F()\nREPEAT 1\nRETURN 1\nEND\nEND','may exit without RETURN'},
 {'FUNCTION F()\nRETURN F()\nEND','recursive function cycle'},
 {'FUNCTION F()\nRETURN G()\nEND\nFUNCTION G()\nRETURN F()\nEND','recursive function cycle'},
 {'FUNCTION F()\nRETURN Missing()\nEND','unknown function'},
 {'FUNCTION F(a)\nRETURN a\nEND\nFUNCTION G()\nRETURN F()\nEND','wrong argument count'},
 {'FUNCTION F()\nRETURN MONEY\nEND','cannot read game state'},
 {'FUNCTION F()\nUPLOAD JOKER 1\nRETURN 1\nEND','cannot transfer'},
 {'FUNCTION F()\nPRINT 1\nRETURN 1\nEND','cannot print'},
 {'FUNCTION F()\nRETURN 1\nFUNCTION G()\nRETURN 2\nEND\nEND','nested FUNCTION'},
 {'FUNCTION F(a,b,c,d,e,f,g,h,i)\nRETURN a\nEND','parameter limit'},
}
for _,case in ipairs(tests) do local h,e=S.compile('PROGRAM QA\n'..case[1]..'\nWHEN MANUAL\nPRINT 1\nEND');eq(h,nil);eq(e:find(case[2],1,true)~=nil,true,e) end
for _,case in ipairs({{'RETURN 1','RETURN outside'}, {'PRINT Missing()','unknown function'}, {'ASSERT TRUE, 1','message must be a string'}, {'PRINT F(1,2,3,4,5,6,7,8,9)','argument limit'}}) do local h,e=S.compile('PROGRAM QA\nWHEN MANUAL\n'..case[1]..'\nEND');eq(h,nil);eq(e:find(case[2],1,true)~=nil,true,e) end
local chain={'PROGRAM Depth'};for i=1,9 do chain[#chain+1]='FUNCTION F'..i..'()\nRETURN '..(i==9 and '1' or 'F'..(i+1)..'()')..'\nEND' end;chain[#chain+1]='WHEN MANUAL\nPRINT F1()\nEND';local h,e=S.compile(table.concat(chain,'\n'));eq(h,nil);eq(e:find('depth limit',1,true)~=nil,true)
local limit={'PROGRAM Many'};for i=1,25 do limit[#limit+1]='FUNCTION F'..i..'()\nRETURN 1\nEND' end;limit[#limit+1]='WHEN MANUAL\nPRINT 1\nEND';h,e=S.compile(table.concat(limit,'\n'));eq(h,nil);eq(e:find('function limit',1,true)~=nil,true)
log=run_source('PROGRAM Test\nFUNCTION F(x)\nIF x\nRETURN FALSE\nELSE\nRETURN TRUE\nEND\nEND\nWHEN MANUAL\nPRINT F(TRUE)\nPRINT F(FALSE)\nEND');eq(log[1].message,'false');eq(log[2].message,'true')
log=run_source('PROGRAM Test\nFUNCTION F()\nRETURN 1 / 0\nEND\nWHEN MANUAL\nPRINT F()\nEND');eq(log[1].level,'ERROR');eq(log[1].scope,'F');eq(log[1].line,3);eq(log[1].event_id,1)
log=run_source('PROGRAM Test\nFUNCTION F()\nASSERT FALSE, "bad argument"\nRETURN 1\nEND\nWHEN MANUAL\nPRINT F()\nEND');eq(log[1].level,'ERROR');eq(log[1].message,'line 3: bad argument')
log=run_source('PROGRAM Test\nFUNCTION F()\nREPEAT 32\nREPEAT 32\nLET n = 1 + 2\nEND\nEND\nRETURN 1\nEND\nWHEN MANUAL\nPRINT F()\nEND');eq(log[1].message,'instruction budget exceeded')
local cp=source(program);local meta=S.describe(cp);eq(#meta.functions,4);eq(meta.functions[1],'CLAMP');eq(#meta.permissions,0)
local ir=S.inspect(cp);eq(ir.functions.CLAMP.params[1],'N');ir.functions.CLAMP.params[1]='WRONG';ir.functions.CLAMP.code[1].op='INVALID';eq(S.inspect(cp).functions.CLAMP.params[1],'N');eq(S.inspect(cp).functions.CLAMP.code[1].op,'VAR');eq(S.inspect({}),nil)
local v=assert(S.new(cp,host));eq(v.emit('MANUAL',10),true);local inside=false
for i=1,200 do
    v.tick(1);local snap=v.debug_snapshot();if snap.pending==0 then break end;local j=snap.queue[1]
    if j.scope=='WEIGHTED' then eq(j.id,10);eq(j.variables.A,3);eq(j.frames[1].variables.N,50);j.variables.A=999;eq(v.debug_snapshot().queue[1].variables.A,3);inside=true;break end
end
eq(inside,true);eq(v.pause(),true);eq(v.tick(1),0);eq(v.resume(),true);while v.status().pending>0 do v.tick() end;eq(tonumber(v.status().logs[1].message),20)
meta=S.describe(source('PROGRAM Test\nWHEN MANUAL\nUPLOAD JOKER 1\nDOWNLOAD PLANET 1\nUPLOAD JOKER 1\nEND'));eq(#meta.permissions,2);eq(meta.permissions[1].direction,'download');eq(meta.permissions[1].partition,'Planet');eq(meta.permissions[2].partition,'Joker')
-- Deterministic reference arithmetic through real function call frames.
for a=0,12 do for b=0,12 do local l=run_source('PROGRAM Calc\nFUNCTION F(a,b)\nRETURN a * b + a - b\nEND\nWHEN MANUAL\nPRINT F('..a..','..b..')\nEND');eq(tonumber(l[1].message),a*b+a-b) end end
print('PASS SUBROUTINE: '..(count-baseline)..' additional assertions (functions, compiler linking, diagnostics)')
local start=count
local factory=dofile('src/supervisor.lua')
local reads,moves=0,0
local superhost={read=function()reads=reads+1;return 1 end,transfer=function()moves=moves+1;return 'ok' end}
local sup=factory(S,superhost)
local function script(body) return 'PROGRAM QA\nWHEN MANUAL\n'..body..'\nEND' end
for i=1,8 do eq(sup.register('P'..i,script('PRINT MONEY + MONEY + MONEY\nDOWNLOAD PLANET 2'),{download={Planet=true}}),true) end
eq(sup.register('P9',script('PRINT 1')),false);eq(sup.register('P1',script('PRINT 1')),false)
local report=sup.dispatch('MANUAL',1);eq(#report,8);for _,r in ipairs(report) do eq(r.accepted,true) end
eq(sup.dispatch('MANUAL',1),nil);report=sup.dispatch('MANUAL',2);for _,r in ipairs(report) do eq(r.accepted,false) end
eq(sup.remove('P1'),false);eq(sup.pause(),true);eq(sup.tick(),0);eq(sup.dispatch('MANUAL',3),nil);eq(sup.resume(),true)
for i=1,8 do local r0,m0=reads,moves;local _,key=sup.tick();eq(key,'P'..i);eq(reads-r0<=2,true);eq(moves-m0<=1,true) end
local done=false;for i=1,200 do local r0,m0=reads,moves;local n=sup.tick();eq(reads-r0<=2,true);eq(moves-m0<=1,true);if n==0 then done=true;break end end
eq(done,true);eq(moves,16);eq(reads,24);eq(sup.remove('P1'),true);eq(sup.register('P9',script('PRINT 1')),true)
eq(sup.dispatch('MANUAL',2),nil);eq(#sup.dispatch('MANUAL',3,'P9'),1);local _,key=sup.tick();eq(key,'P9');eq(sup.status().last_dispatch_id,3);eq(sup.inspect('P9').name,'QA');eq(sup.debug_snapshot('P9').pending,0)
-- A single uncertainty locks all programs, not just the offending VM.
local uncertain_calls=0;local U=factory(S,{read=superhost.read,transfer=function()uncertain_calls=uncertain_calls+1;return 'uncertain','native journal' end})
eq(U.register('A',script('UPLOAD JOKER 1'),{upload={Joker=true}}),true);eq(U.register('B',script('DOWNLOAD PLANET 1'),{download={Planet=true}}),true);eq(#U.dispatch('MANUAL',1),2);U.tick();eq(U.status().locked,true);eq(U.status().fault.program,'A');eq(U.status().programs[2].status.pending,0);eq(U.resume(),false);eq(U.remove('A'),false);eq(U.dispatch('MANUAL',2),nil);eq(U.tick(),0);eq(uncertain_calls,1)
-- Reentrant host cannot schedule or remove while supervisor is ticking.
local R;R=factory(S,{read=function()eq(R.dispatch('MANUAL',2),nil);eq(R.remove('A'),false);eq(R.tick(),0);return 7 end,transfer=superhost.transfer});eq(R.register('A',script('PRINT MONEY')),true);eq(#R.dispatch('MANUAL',1),1);R.tick();eq(R.status().programs[1].status.logs[1].message,'7')
print('PASS SUPERVISOR: '..(count-start)..' additional assertions (fairness, shared limits, uncertainty)')
print('SUBTOTAL BEFORE EXAMPLE CHECKS: '..count..' assertions')
local start=count
for _,name in ipairs({'reserve_manager','functions'}) do local f=assert(io.open('examples/'..name..'.sssl'));local p,e=S.compile(f:read('*a'));f:close();eq(type(p),'table',e) end
local f=assert(io.open('examples/functions.sssl'));local example=f:read('*a');f:close();local l=run_source(example);eq(tonumber(l[1].message),55);eq(l[2].level,'DONE')
local depth={'PROGRAM DepthOK'};for i=1,8 do depth[#depth+1]='FUNCTION F'..i..'()\nRETURN '..(i==8 and '42' or 'F'..(i+1)..'()')..'\nEND' end;depth[#depth+1]='WHEN MANUAL\nPRINT F1()\nEND';l=run_source(table.concat(depth,'\n'));eq(tonumber(l[1].message),42)
print('PASS EXAMPLES AND BOUNDARY: '..(count-start)..' additional assertions')
print('FINAL TOTAL: '..count..' assertions')
local workspace_checks=dofile('tests/workspace_cases.lua')
print('WORKSPACE RELEASE TOTAL: '..(count+workspace_checks)..' assertions')
local studio_checks=dofile('tests/studio_cases.lua')
print('DEVELOPER STUDIO RELEASE TOTAL: '..(count+workspace_checks+studio_checks)..' assertions')
local hypervisor_checks=dofile('tests/hypervisor_cases.lua')
print('HYPERVISOR RELEASE TOTAL: '..(count+workspace_checks+studio_checks+hypervisor_checks)..' assertions')
local library_checks=dofile('tests/library_cases.lua')
print('DEVELOPER TOOLCHAIN RELEASE TOTAL: '..(count+workspace_checks+studio_checks+hypervisor_checks+library_checks)..' assertions')
local package_checks=dofile('tests/package_cases.lua')
print('PACKAGE MANAGER RELEASE TOTAL: '..(count+workspace_checks+studio_checks+hypervisor_checks+library_checks+package_checks)..' assertions')
local genesis_checks=dofile('tests/genesis_cases.lua')
print('GENESIS RELEASE TOTAL: '..(count+workspace_checks+studio_checks+hypervisor_checks+library_checks+package_checks+genesis_checks)..' assertions')
