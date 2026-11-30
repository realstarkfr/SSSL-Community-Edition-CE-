-- SSSL 1.0.0 - Kingsofnine Studios. Lua 5.1-compatible source; no eval.
local M={VERSION='1.0.0',API=1}
local limits={source=16384,lines=256,tokens=4096,line_tokens=96,depth=20,code=4096,variables=32,string=256,repeat_count=32,quantity=8,queue=8,steps=2048,frame=64,reads=2,logs=64,moves=16,number=1e12,functions=24,parameters=8,call_depth=8,stack=128}
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<=limits.number end
local function integer(n,a,b) return finite(n) and n%1==0 and n>=a and n<=b end
local function scalar(v) return finite(v) or type(v)=='boolean' or type(v)=='string' and #v<=limits.string end
-- Built-in calls are pure scalar operations. No host or VM references enter them.
local library={}
local function lib(name,arity,description,fn) library[name]={arity=arity,description=description,fn=fn} end
local function num(v) if not finite(v) then error('expected bounded number',0) end;return v+0.0 end
local function str(v) if type(v)~='string' then error('expected string',0) end;return v end
local function int(v,a,b) if not integer(v,a,b) then error('expected integer in range',0) end;return v end
local function ascii_upper(s) return (str(s):gsub('[a-z]',function(c)return string.char(c:byte()-32)end)) end
local function ascii_lower(s) return (str(s):gsub('[A-Z]',function(c)return string.char(c:byte()+32)end)) end
lib('MATH.ABS',1,'Absolute value',function(x)return math.abs(num(x))end)
lib('MATH.MIN',2,'Minimum of two numbers',function(a,b)return math.min(num(a),num(b))end)
lib('MATH.MAX',2,'Maximum of two numbers',function(a,b)return math.max(num(a),num(b))end)
lib('MATH.CLAMP',3,'Clamp value to inclusive range',function(x,a,b)x,a,b=num(x),num(a),num(b);if a>b then error('inverted range',0)end;return math.min(b,math.max(a,x))end)
lib('MATH.FLOOR',1,'Round toward negative infinity',function(x)return math.floor(num(x))end)
lib('MATH.CEIL',1,'Round toward positive infinity',function(x)return math.ceil(num(x))end)
lib('MATH.ROUND',1,'Round to nearest integer, ties away from zero',function(x)x=num(x);if x<0 then return math.ceil(x-0.5)end;return math.floor(x+0.5)end)
lib('MATH.SQRT',1,'Nonnegative square root',function(x)x=num(x);if x<0 then error('negative square root',0)end;return math.sqrt(x)end)
lib('MATH.POW',2,'Power within scalar bounds',function(a,b)return num(a)^num(b)end)
lib('TEXT.LENGTH',1,'Byte length of a string',function(s)return #str(s)end)
lib('TEXT.UPPER',1,'ASCII uppercase',ascii_upper)
lib('TEXT.LOWER',1,'ASCII lowercase',ascii_lower)
lib('TEXT.CONCAT',2,'Concatenate two strings within length limit',function(a,b)return str(a)..str(b)end)
lib('TEXT.SLICE',3,'Slice using one-based byte start and byte count',function(s,a,n)s=str(s);a=int(a,1,#s+1);n=int(n,0,#s-a+1);return s:sub(a,a+n-1)end)
lib('TEXT.CONTAINS',2,'Literal substring search',function(s,q)return str(s):find(str(q),1,true)~=nil end)
lib('TEXT.STARTS_WITH',2,'Literal prefix check',function(s,q)s,q=str(s),str(q);return s:sub(1,#q)==q end)
lib('TEXT.ENDS_WITH',2,'Literal suffix check',function(s,q)s,q=str(s),str(q);return #q==0 or s:sub(-#q)==q end)
lib('TEXT.EQUAL_IGNORE_CASE',2,'ASCII case-insensitive equality',function(a,b)return ascii_lower(a)==ascii_lower(b)end)
lib('UTIL.IS_NUMBER',1,'Is a number',function(x)return type(x)=='number'end)
lib('UTIL.IS_STRING',1,'Is a string',function(x)return type(x)=='string'end)
lib('UTIL.IS_BOOLEAN',1,'Is a boolean',function(x)return type(x)=='boolean'end)
lib('UTIL.TO_NUMBER',1,'Convert a strict signed decimal string',function(s)s=str(s);if not (s:match('^%-?%d+$') or s:match('^%-?%d+%.%d+$')) then error('invalid decimal',0)end;return num(tonumber(s))end)
lib('TRANSFER.SAFE_QUANTITY',2,'Advisory move count from stock and free slots, capped at eight',function(a,b)return math.min(int(a,0,limits.number),int(b,0,limits.number),limits.quantity)end)
lib('TRANSFER.CAN_MOVE',3,'Advisory capacity check for a requested quantity',function(a,b,n)a=int(a,0,limits.number);b=int(b,0,limits.number);n=int(n,1,limits.quantity);return a>=n and b>=n end)
function M.library()
    local out={};for name,v in pairs(library)do out[#out+1]={name=name,arity=v.arity,description=v.description}end
    table.sort(out,function(a,b)return a.name<b.name end);return out
end
local function fail(line,msg) error('line '..line..': '..msg,0) end
local partitions={TAROT='Tarot',PLANET='Planet',SPECTRAL='Spectral',BROADCAST='Broadcast',MODDED='Modded',JOKER='Joker'}
local events={MANUAL=true,ROUND_START=true,ROUND_END=true,BOSS_ACTIVE=true,INVENTORY_FULL=true,SHOP_ENTER=true,SHOP_EXIT=true,HAND_END=true}
local paths={MONEY=true,['INVENTORY.FREE']=true,['INVENTORY.JOKER_FREE']=true,['STORAGE.TOTAL']=true}
for p in pairs(partitions) do paths['STORAGE.'..p]=true end
local reserved={PROGRAM=true,WHEN=true,END=true,IF=true,ELSE=true,REPEAT=true,LET=true,SET=true,PRINT=true,UPLOAD=true,DOWNLOAD=true,TRUE=true,FALSE=true,AND=true,OR=true,NOT=true,MONEY=true,STORAGE=true,INVENTORY=true,FUNCTION=true,RETURN=true,ASSERT=true}
local function tokenize(line,ln)
    local a,i={},1
    local function push(k,v) a[#a+1]={k=k,v=v};if #a>limits.line_tokens then fail(ln,'too many tokens on line') end end
    while i<=#line do
        local c=line:sub(i,i);local rest=line:sub(i)
        if c:match('%s') then i=i+1
        elseif c=='#' then break
        elseif c=='"' then
            local j=i+1;local out={}
            while j<=#line and line:sub(j,j)~='"' do
                local x=line:sub(j,j)
                if x=='\\' then j=j+1;x=line:sub(j,j);if x~='\\' and x~='"' then fail(ln,'unsupported string escape') end end
                out[#out+1]=x;j=j+1
                if #out>limits.string then fail(ln,'string too long') end
            end
            if j>#line then fail(ln,'unterminated string') end
            push('literal',table.concat(out));i=j+1
        elseif c:match('%d') then
            local s=rest:match('^%d+%.%d+') or rest:match('^%d+')
            local n=tonumber(s);if not finite(n) then fail(ln,'number out of range') end;push('literal',n);i=i+#s
        elseif c:match('[A-Za-z_]') then
            local s=rest:match('^[A-Za-z_][A-Za-z_0-9]*');if #s>48 then fail(ln,'identifier too long') end
            push('word',s:upper());i=i+#s
        else
            local op=rest:sub(1,2)
            if op=='==' or op=='!=' or op=='<=' or op=='>=' then push('op',op);i=i+2
            elseif c:match('[+*/%%(),.=<>-]') then push('op',c);i=i+1
            else fail(ln,'invalid character '..c) end
        end
    end
    return a
end
local precedence={OR=1,AND=2,['==']=3,['!=']=3,['<']=3,['>']=3,['<=']=3,['>=']=3,['+']=4,['-']=4,['*']=5,['/']=5,['%']=5}
local compiled=setmetatable({},{__mode='k'})
local function compile(source)
    if type(source)~='string' or #source>limits.source then error('invalid source / source limit',0) end
    if source:find('%z') then error('NUL in source',0) end
    if source:find('[\1-\8\11\12\14-\31\127]') then error('unsupported control character in source',0) end
    local prog={handlers={},functions={}};local blocks,code,ln,total,ops={},nil,0,0,0
    local current_function,fn_count=nil,0
    local function emit(op,a,b) ops=ops+1;if ops>limits.code then fail(ln,'bytecode limit') end;code[#code+1]={op=op,a=a,b=b,line=ln};return #code end
    for line in (source..'\n'):gmatch('([^\n]*)\n') do
        ln=ln+1;if ln>limits.lines then fail(ln,'line limit') end
        local t=tokenize(line,ln);total=total+#t;if total>limits.tokens then fail(ln,'token limit') end
        local i=1
        local function peek() local x=t[i];return x and x.k~='literal' and x.v or nil end
        local function take() local x=t[i];i=i+1;return x end
        local function accept(v) if peek()==v then i=i+1;return true end end
        local function expect(v) if not accept(v) then fail(ln,'expected '..v) end end
        local function word() local x=take();if not x or x.k~='word' then fail(ln,'expected identifier') end;return x.v end
        local function name() local n=word();if reserved[n] then fail(ln,'reserved identifier '..n) end;return n end
        local function done() if i<=#t then fail(ln,'unexpected trailing token') end end
        local expr
        expr=function(min,depth)
            if depth>limits.depth then fail(ln,'expression nesting limit') end
            local tok=take();if not tok then fail(ln,'expected expression') end
            if tok.k=='literal' then emit('PUSH',tok.v)
            elseif tok.v=='TRUE' or tok.v=='FALSE' then emit('PUSH',tok.v=='TRUE')
            elseif tok.v=='(' then expr(1,depth+1);expect(')')
            elseif tok.v=='-' or tok.v=='NOT' then expr(6,depth+1);emit('UNARY',tok.v)
            elseif tok.k=='word' then
                local p=tok.v
                while accept('.') do p=p..'.'..word() end
                if accept('(') then
                    if reserved[p] then fail(ln,'reserved function name '..p) end
                    local argc=0
                    if not accept(')') then
                        repeat
                            argc=argc+1;if argc>limits.parameters then fail(ln,'argument limit') end
                            expr(1,depth+1)
                        until not accept(',')
                        expect(')')
                    end
                    emit(p:find('.',1,true) and 'BUILTIN' or 'CALL',p,argc)
                else
                    if paths[p] then
                        if current_function then fail(ln,'functions cannot read game state') end
                        emit('READ',p)
                    elseif p:find('.',1,true) or reserved[p] then fail(ln,'unknown value '..p)
                    else emit('VAR',p) end
                end
            else fail(ln,'invalid expression') end
            while true do
                local op=peek();local pr=precedence[op];if not pr or pr<min then break end;i=i+1
                if op=='AND' or op=='OR' then
                    local j=emit('LOGIC',op);expr(pr+1,depth+1);emit('BOOL');code[j].b=#code+1
                else expr(pr+1,depth+1);emit('BIN',op) end
            end
        end
        if #t>0 then
            local cmd=word()
            if not prog.name then
                if cmd~='PROGRAM' then fail(ln,'expected PROGRAM header') end;prog.name=name();done()
            elseif cmd=='FUNCTION' then
                if code then fail(ln,'nested FUNCTION') end
                local n=name();if prog.functions[n] then fail(ln,'duplicate function '..n) end
                fn_count=fn_count+1;if fn_count>limits.functions then fail(ln,'function limit') end
                local params,seen={},{};expect('(')
                if not accept(')') then
                    repeat
                        local x=name();if seen[x] then fail(ln,'duplicate parameter '..x) end
                        seen[x]=true;params[#params+1]=x;if #params>limits.parameters then fail(ln,'parameter limit') end
                    until not accept(',')
                    expect(')')
                end
                done();code={};current_function=n;prog.functions[n]={params=params,code=code,line=ln}
            elseif cmd=='WHEN' then
                if code then fail(ln,'nested WHEN') end
                local e=word();if not events[e] or prog.handlers[e] then fail(ln,'unknown or duplicate event '..e) end;done();code={};prog.handlers[e]=code
            elseif not code then fail(ln,'expected WHEN handler or FUNCTION')
            elseif cmd=='IF' then expr(1,1);done();blocks[#blocks+1]={kind='IF',j=emit('JFALSE')}
            elseif cmd=='ELSE' then
                done();local b=blocks[#blocks];if not b or b.kind~='IF' or b.other then fail(ln,'unexpected ELSE') end
                b.other=emit('JUMP');code[b.j].a=#code+1
            elseif cmd=='REPEAT' then expr(1,1);done();blocks[#blocks+1]={kind='REPEAT',j=emit('LOOP')}
            elseif cmd=='END' then
                done();local b=table.remove(blocks)
                if not b then emit(current_function and 'MISSING_RETURN' or 'HALT');code=nil;current_function=nil
                elseif b.kind=='IF' then code[b.other or b.j].a=#code+1
                else emit('NEXT',b.j+1);code[b.j].a=#code+1 end
            elseif cmd=='LET' or cmd=='SET' then local n=name();expect('=');expr(1,1);done();emit(cmd,n)
            elseif cmd=='RETURN' then
                if not current_function then fail(ln,'RETURN outside function') end
                expr(1,1);done();emit('RETURN')
            elseif cmd=='ASSERT' then
                expr(1,1);local msg='assertion failed'
                if accept(',') then local x=take();if not x or x.k~='literal' or type(x.v)~='string' then fail(ln,'ASSERT message must be a string literal') end;msg=x.v end
                done();emit('ASSERT',msg)
            elseif cmd=='PRINT' then
                if current_function then fail(ln,'functions cannot print') end
                expr(1,1);done();emit('PRINT')
            elseif cmd=='UPLOAD' or cmd=='DOWNLOAD' then
                if current_function then fail(ln,'functions cannot transfer cards') end
                local p=word();if not partitions[p] then fail(ln,'unknown partition '..p) end;expr(1,1);done();emit('TRANSFER',cmd:lower(),partitions[p])
            else fail(ln,'unknown statement '..cmd) end
            if #blocks>limits.depth then fail(ln,'block nesting limit') end
        end
    end
    if not prog.name or code or not next(prog.handlers) then fail(ln,'missing header, handler or END') end
    -- Link all calls, including forward references. Never accept untrusted bytecode.
    local function link(body)
        for _,ins in ipairs(body) do
            if ins.op=='BUILTIN' then
                local f=library[ins.a];if not f then fail(ins.line,'unknown library function '..ins.a) end
                if f.arity~=ins.b then fail(ins.line,'wrong argument count for '..ins.a) end
            elseif ins.op=='CALL' then
                local f=prog.functions[ins.a]
                if not f then fail(ins.line,'unknown function '..ins.a) end
                if #f.params~=ins.b then fail(ins.line,'wrong argument count for '..ins.a) end
            end
        end
    end
    for _,body in pairs(prog.handlers) do link(body) end
    for _,f in pairs(prog.functions) do link(f.code) end
    -- Conservative CFG validation: assume IF/LOOP conditions can take either branch.
    -- Every reachable normal function exit must be RETURN, even if the author
    -- expects a particular constant condition to always be true.
    for n,f in pairs(prog.functions) do
        local todo,seen={1},{}
        local function edge(pc) if not seen[pc] then seen[pc]=true;todo[#todo+1]=pc end end
        seen[1]=true
        while #todo>0 do
            local pc=table.remove(todo);local ins=f.code[pc]
            if not ins or ins.op=='MISSING_RETURN' then fail(f.line,'function '..n..' may exit without RETURN') end
            if ins.op=='RETURN' then -- terminal
            elseif ins.op=='JUMP' then edge(ins.a)
            elseif ins.op=='JFALSE' or ins.op=='LOOP' or ins.op=='NEXT' then edge(pc+1);edge(ins.a)
            elseif ins.op=='LOGIC' then edge(pc+1);edge(ins.b)
            else edge(pc+1) end
        end
    end
    local visiting,depths={},{}
    local function visit(n)
        local f=prog.functions[n]
        if visiting[n] then fail(f.line,'recursive function cycle '..n) end
        if depths[n] then return depths[n] end
        visiting[n]=true;local d=1
        for _,ins in ipairs(f.code) do if ins.op=='CALL' then d=math.max(d,1+visit(ins.a)) end end
        visiting[n]=nil;depths[n]=d
        if d>limits.call_depth then fail(f.line,'function call depth limit') end
        return d
    end
    for n in pairs(prog.functions) do visit(n) end
    prog.instructions=ops;prog.source_bytes=#source
    local handle={};compiled[handle]=prog;return handle
end
function M.compile(source) local ok,v=pcall(compile,source);if ok then return v end;return nil,tostring(v) end
function M.describe(handle)
    local p=compiled[handle];if not p then return nil,'invalid program' end
    local e,f,requirements,seen={},{},{},{}
    for k,body in pairs(p.handlers) do
        e[#e+1]=k
        for _,ins in ipairs(body) do
            if ins.op=='TRANSFER' then
                local key=ins.a..':'..ins.b
                if not seen[key] then seen[key]=true;requirements[#requirements+1]={direction=ins.a,partition=ins.b} end
            end
        end
    end
    for k in pairs(p.functions) do f[#f+1]=k end
    table.sort(e);table.sort(f);table.sort(requirements,function(a,b) return a.direction..a.partition<b.direction..b.partition end)
    return {name=p.name,events=e,version=M.VERSION,functions=f,permissions=requirements,instructions=p.instructions,source_bytes=p.source_bytes}
end
-- Detached compiler listing, for a trusted editor. Mutating it cannot alter code.
function M.inspect(handle)
    local p=compiled[handle];if not p then return nil,'invalid program' end
    local out={name=p.name,version=M.VERSION,handlers={},functions={}}
    local function listing(body)
        local t={};for i,ins in ipairs(body) do t[i]={pc=i,op=ins.op,a=ins.a,b=ins.b,line=ins.line} end;return t
    end
    for n,body in pairs(p.handlers) do out.handlers[n]=listing(body) end
    for n,f in pairs(p.functions) do local params={};for i,v in ipairs(f.params) do params[i]=v end;out.functions[n]={params=params,line=f.line,code=listing(f.code)} end
    return out
end
function M.limits() local t={};for k,v in pairs(limits) do t[k]=v end;return t end
local function neednum(v) if not finite(v) then error('expected bounded number',0) end;return v end
local function needbool(v) if type(v)~='boolean' then error('expected boolean',0) end;return v end
local function binary(op,a,b)
    if op=='==' then return a==b elseif op=='!=' then return a~=b end
    a=neednum(a)+0.0;b=neednum(b)+0.0
    if op=='<' then return a<b elseif op=='>' then return a>b elseif op=='<=' then return a<=b elseif op=='>=' then return a>=b end
    if (op=='/' or op=='%') and b==0 then error('division by zero',0) end
    local x;if op=='+' then x=a+b elseif op=='-' then x=a-b elseif op=='*' then x=a*b elseif op=='/' then x=a/b elseif op=='%' then x=a%b else error('invalid operator',0) end
    return neednum(x)
end
local function text(v) if type(v)=='string' then return v:sub(1,256) elseif type(v)=='number' or type(v)=='boolean' then return tostring(v) else return 'host error' end end
function M.new(handle,host,opts)
    local p=compiled[handle];if not p or type(host)~='table' or type(host.read)~='function' or type(host.transfer)~='function' then return nil,'invalid program or host' end
    opts=opts or {};if type(opts)~='table' then return nil,'invalid options' end;local allow={};for _,d in ipairs({'upload','download'}) do allow[d]={};for _,v in pairs(partitions) do allow[d][v]=type(opts[d])=='table' and opts[d][v]==true end end
    local q,logs={},{};local paused,locked,running=false,false,false;local receipts={};local last_id=0;local api={}
    local read,transfer=host.read,host.transfer
    local breakpoints,hit={},nil
    local function log(j,level,msg) if #logs>=limits.logs then table.remove(logs,1) end;logs[#logs+1]={event=j and j.event or '',level=level,message=text(msg),event_id=j and j.id or nil,scope=j and j.scope or nil,line=j and j.line or nil} end
    local function stop(j,msg,uncertain) log(j,'ERROR',msg);table.remove(q,1);if uncertain then locked=true;paused=true;q={} end end
    function api.emit(event,id)
        if running or paused then return false,'runtime busy or paused' end
        if not p.handlers[event] then return false,'no handler' end
        if not integer(id,1,limits.number) or id<=last_id then return false,'stale event receipt' end
        if #q>=limits.queue or receipts[event] then return false,'event queue full or event already pending' end
        last_id=id;receipts[event]=true;q[#q+1]={event=event,id=id,scope=event,frames={},code=p.handlers[event],pc=1,stack={},vars={},loops={},steps=0,moves=0,varcount=0};return true
    end
    function api.pause() if running then return false,'runtime busy' end;paused=true;return true end
    function api.resume() if running or locked then return false,'uncertainty lock or runtime busy' end;paused=false;return true end
    function api.cancel() if running then return false,'runtime busy' end;q={};receipts={};hit=nil;return true end
    -- Breakpoints are trusted, session-local source lines; never persisted.
    function api.set_breakpoints(lines)
        if running or locked then return false,'runtime busy or locked' end
        if type(lines)~='table' or getmetatable(lines)~=nil then return false,'invalid breakpoint list' end
        local executable={};for _,body in pairs(p.handlers) do for _,ins in ipairs(body) do executable[ins.line]=true end end
        for _,f in pairs(p.functions) do for _,ins in ipairs(f.code) do executable[ins.line]=true end end
        local nextpoints,n={},0
        for k,line in pairs(lines) do
            if not integer(k,1,64) or not integer(line,1,limits.lines) or not executable[line] or nextpoints[line] then return false,'invalid, duplicate or non-executable breakpoint' end
            n=n+1;nextpoints[line]=true
        end
        for i=1,n do if lines[i]==nil then return false,'sparse breakpoint list' end end
        breakpoints=nextpoints;return true
    end
    function api.state() return {paused=paused,locked=locked,pending=#q,last_event_id=last_id} end
    function api.status()
        local l={};for i,v in ipairs(logs) do l[i]={event=v.event,level=v.level,message=v.message,event_id=v.event_id,scope=v.scope,line=v.line} end
        return {name=p.name,paused=paused,locked=locked,pending=#q,last_event_id=last_id,logs=l}
    end
    function api.debug_snapshot()
        local out={paused=paused,locked=locked,pending=#q,queue={},breakpoint=hit and {line=hit.line,scope=hit.scope,event_id=hit.id} or nil}
        if running then return nil,'runtime busy' end
        local function vars(v) local t={};for k,x in pairs(v) do t[k]=x end;return t end
        for i,j in ipairs(q) do
            local item={event=j.event,id=j.id,scope=j.scope,pc=j.pc,line=j.code[j.pc] and j.code[j.pc].line,steps=j.steps,moves=j.moves,variables=vars(j.vars),stack_size=#j.stack,frames={}}
            for k,f in ipairs(j.frames) do item.frames[k]={scope=f.scope,pc=f.pc,line=f.line,variables=vars(f.vars),stack_size=#f.stack} end
            if j.transfer then local x=j.transfer;item.transfer={direction=x.direction,partition=x.partition,remaining=x.left,confirmed=x.moved,line=x.line} end
            out.queue[i]=item
        end
        return out
    end
    local function step(j,ins)
        local s=j.stack;local function push(v) if not scalar(v) then error('invalid scalar',0) end;if #s>=limits.stack then error('operand stack limit',0) end;s[#s+1]=v end
        local function pop() if #s==0 then error('stack underflow',0) end;return table.remove(s) end
        local op=ins.op;j.line=ins.line;j.pc=j.pc+1
        if op=='PUSH' then push(ins.a)
        elseif op=='VAR' then local v=j.vars[ins.a];if v==nil then error('unknown variable '..ins.a,0) end;push(v)
        elseif op=='READ' then local v,why=read(ins.a);if v==nil then error('read rejected: '..text(why),0) end;push(v)
        elseif op=='UNARY' then local v=pop();if ins.a=='NOT' then push(not needbool(v)) else push(-neednum(v)) end
        elseif op=='BIN' then local b,a=pop(),pop();push(binary(ins.a,a,b))
        elseif op=='BOOL' then push(needbool(pop()))
        elseif op=='LOGIC' then local v=needbool(pop());if (ins.a=='AND' and not v) or (ins.a=='OR' and v) then push(v);j.pc=ins.b end
        elseif op=='LET' then if j.vars[ins.a]==nil then j.varcount=j.varcount+1;if j.varcount>limits.variables then error('variable limit',0) end end;j.vars[ins.a]=pop()
        elseif op=='SET' then if j.vars[ins.a]==nil then error('SET requires existing variable',0) end;j.vars[ins.a]=pop()
        elseif op=='BUILTIN' then
            local f=library[ins.a];if not f then error('invalid library call',0)end
            local args={};for i=ins.b,1,-1 do args[i]=pop() end
            local value=f.fn((table.unpack or unpack)(args,1,ins.b));push(value)
        elseif op=='CALL' then
            local f=p.functions[ins.a];if not f or #j.frames>=limits.call_depth then error('invalid call or call depth exceeded',0) end
            local args={};for i=ins.b,1,-1 do args[f.params[i]]=pop() end
            j.frames[#j.frames+1]={scope=j.scope,code=j.code,pc=j.pc,line=j.line,stack=j.stack,vars=j.vars,varcount=j.varcount,loops=j.loops}
            j.scope=ins.a;j.code=f.code;j.pc=1;j.stack={};j.vars=args;j.varcount=ins.b;j.loops={}
        elseif op=='RETURN' then
            local v=pop();local f=table.remove(j.frames);if not f then error('RETURN without caller',0) end
            j.scope=f.scope;j.code=f.code;j.pc=f.pc;j.line=f.line;j.stack=f.stack;j.vars=f.vars;j.varcount=f.varcount;j.loops=f.loops
            if #j.stack>=limits.stack then error('operand stack limit',0) end;j.stack[#j.stack+1]=v
        elseif op=='MISSING_RETURN' then error('missing RETURN',0)
        elseif op=='ASSERT' then if not needbool(pop()) then error(ins.a,0) end
        elseif op=='PRINT' then log(j,'INFO',pop())
        elseif op=='JFALSE' then if not needbool(pop()) then j.pc=ins.a end
        elseif op=='JUMP' then j.pc=ins.a
        elseif op=='LOOP' then local n=pop();if not integer(n,0,limits.repeat_count) then error('invalid repeat count',0) end;if n==0 then j.pc=ins.a else j.loops[#j.loops+1]=n end
        elseif op=='NEXT' then local i=#j.loops;j.loops[i]=j.loops[i]-1;if j.loops[i]>0 then j.pc=ins.a else j.loops[i]=nil end
        elseif op=='TRANSFER' then local n=pop();if not integer(n,1,limits.quantity) then error('invalid transfer quantity',0) end;if not allow[ins.a][ins.b] then error('permission denied for '..ins.a..' '..ins.b,0) end;if j.moves+n>limits.moves then error('event move budget exceeded',0) end;j.transfer={direction=ins.a,partition=ins.b,left=n,moved=0,line=ins.line}
        elseif op=='HALT' then log(j,'DONE','handler complete');return 'done'
        else error('invalid opcode',0) end
    end
    local function tick(budget,single)
        if running or paused then return 0,'runtime busy or paused' end
        budget=budget or limits.frame;if not integer(budget,1,limits.frame) then return 0,'invalid tick budget' end
        running=true;local count,reads=0,0
        while #q>0 and count<budget do
            local j=q[1]
            local ins=j.code[j.pc];local line=not j.transfer and ins and ins.line
            -- Stop before the first instruction on a line. Resume/step may execute
            -- that line once; a later visit (including a backwards jump) can break again.
            if not j.transfer and line then
                local previous=j.debug_visit
                local entered=not previous or previous.scope~=j.scope or previous.line~=line or j.pc<=previous.pc
                if entered and breakpoints[line] and not single and not (hit and hit.id==j.id and hit.scope==j.scope and hit.pc==j.pc) then
                    hit={id=j.id,scope=j.scope,pc=j.pc,line=line};running=false;return count,'breakpoint'
                end
                j.debug_visit={scope=j.scope,line=line,pc=j.pc}
            end
            hit=nil;count=count+1;j.steps=j.steps+1
            if j.steps>limits.steps then stop(j,'instruction budget exceeded');receipts[j.event]=nil
            elseif j.transfer then
                local x=j.transfer
                local ok,state,why=pcall(transfer,x.direction,x.partition)
                if not ok or (state~='ok' and state~='blocked' and state~='uncertain') then stop(j,'uncertain host transfer: '..text(ok and state or state),true);receipts={}
                elseif state~='ok' then stop(j,'transfer stopped after '..x.moved..' confirmed move(s): '..text(why),state=='uncertain');receipts[j.event]=nil;if locked then receipts={} end
                else j.moves=j.moves+1;x.moved=x.moved+1;x.left=x.left-1;if x.left==0 then log(j,'INFO',x.direction..' '..x.partition..': '..x.moved..' confirmed');j.transfer=nil end end
                break -- at most one native mutation attempt per tick
            else
                local ins=j.code[j.pc];local ok,result=pcall(step,j,ins)
                if not ok then stop(j,'line '..(ins and ins.line or '?')..': '..text(result));receipts[j.event]=nil
                elseif result=='done' then table.remove(q,1);receipts[j.event]=nil end
                if ins and ins.op=='READ' then reads=reads+1;if reads>=limits.reads then break end end
            end
        end
        running=false;return count
    end
    function api.tick(budget) return tick(budget,false) end
    -- Supervisor owns frame scheduling. A debug step is a single instruction OR
    -- a single pending transfer attempt, not a whole source statement.
    function api.debug_step() return tick(1,true) end
    return api
end
return M
