-- SSSL 1.0.0: run-scoped virtual hardware and cooperative scheduling.
-- All vRAM credits are simulated reservations, not real memory measurements.
-- Exactly one tick OR debug step per settled host frame, never both.
local PROFILES={
    micro={slots=2,memory=64,instructions=8},
    edge={slots=4,memory=192,instructions=16},
    core={slots=6,memory=320,instructions=32},
    datacenter={slots=8,memory=512,instructions=64},
}
local PROFILE_ORDER={'micro','edge','core','datacenter'}
local WEIGHTS={background=1,normal=2,high=3,critical=4}
local EVENTS={MANUAL=true,ROUND_START=true,ROUND_END=true,BOSS_ACTIVE=true,INVENTORY_FULL=true,SHOP_ENTER=true,SHOP_EXIT=true,HAND_END=true}
local function int(n,a,b)return type(n)=='number' and n==n and n%1==0 and n>=a and n<=b end
local function stats()return {slices=0,debug_slices=0,operations=0,read_attempts=0,transfer_attempts=0,confirmed=0,blocked=0,uncertain=0,wait_ticks=0,accepted_events=0,rejected_events=0,cancelled_jobs=0,breakpoints=0,exceptions=0}end
local function copy(t)local c={};for k,v in pairs(t)do c[k]=v end;return c end
return function(S,host)
    assert(type(S)=='table' and S.VERSION=='1.0.0' and type(S.new)=='function','SSSL 1.0.0 required')
    assert(type(host)=='table' and type(host.read)=='function' and type(host.transfer)=='function','invalid host')
    local frame_limit=S.limits().frame
    local order,programs={},{}
    local cursor,receipt=1,0
    local paused,locked,busy=false,false,false
    local fault,breakpoint=nil,nil
    local profile='datacenter';local reserved=0;local total=stats();local ticks,idle_ticks=0,0
    local read,transfer=host.read,host.transfer
    local api={}
    local function id_ok(id)return type(id)=='string' and #id<=48 and id:match('^[A-Za-z_][A-Za-z_0-9]*$')~=nil end
    local function writable()
        if locked then return false,'supervisor uncertainty lock' end
        if busy then return false,'supervisor busy' end
        return true
    end
    local function add(p,k,n)
        n=n or 1;p.stats[k]=math.min(1e12,p.stats[k]+n);total[k]=math.min(1e12,total[k]+n)
    end
    local function reset_weights()for _,key in ipairs(order)do programs[key].credit=0 end end
    local function cancel(p)local n=p.vm.state().pending;local ok,why=p.vm.cancel();if ok then add(p,'cancelled_jobs',n);p.credit=0 end;return ok,why end
    local function trip(id,reason)
        locked=true;paused=true;breakpoint=nil;fault={program=id,reason=reason}
        for _,key in ipairs(order)do cancel(programs[key])end
    end
    local function proc(id)local p=programs[id];if not p then return nil,'unknown program' end;return p end
    local function profile_state()
        local p=PROFILES[profile];return {profile=profile,slots=p.slots,used_slots=#order,memory=p.memory,reserved=reserved,free=p.memory-reserved,instructions=math.min(p.instructions,frame_limit),reads=S.limits().reads,transfers=1}
    end
    function api.hardware()
        local t=profile_state();t.profiles={}
        for i,k in ipairs(PROFILE_ORDER)do local p=copy(PROFILES[k]);p.id=k;t.profiles[i]=p end
        return t
    end
    function api.configure_hardware(name)
        local ok,why=writable();if not ok then return false,why end
        local p=type(name)=='string' and PROFILES[name];if not p then return false,'unknown hardware profile' end
        if #order>p.slots or reserved>p.memory then return false,'profile cannot fit active reservations; deactivate programs first' end
        profile=name;return true,profile_state()
    end
    function api.register(id,source,permissions)
        local ok,why=writable();if not ok then return false,why end
        if not id_ok(id) or programs[id] then return false,'invalid or duplicate program ID' end
        if #order>=PROFILES[profile].slots then return false,'program limit' end
        local handle,err=S.compile(source);if not handle then return false,err end
        local meta=S.describe(handle)
        -- Deterministic virtual reservation, independent of actual Lua allocator.
        local memory=4+math.ceil(meta.source_bytes/1024)+math.ceil(meta.instructions/128)
        if reserved+memory>PROFILES[profile].memory then return false,'virtual RAM reservation limit' end
        local p={handle=handle,events={},memory=memory,priority='normal',slice=frame_limit,suspended=false,credit=0,stats=stats()}
        local wrapped={}
        function wrapped.read(path)
            add(p,'read_attempts');return read(path)
        end
        function wrapped.transfer(direction,partition)
            add(p,'transfer_attempts')
            -- Count actual calls including exceptions. Preserve VM uncertainty behavior.
            local ok,state,reason=pcall(transfer,direction,partition)
            if not ok then add(p,'uncertain');error(state,0) end
            if state=='ok' then add(p,'confirmed')elseif state=='blocked' then add(p,'blocked')else add(p,'uncertain')end
            return state,reason
        end
        local vm,err=S.new(handle,wrapped,permissions);if not vm then return false,err end
        p.vm=vm;for _,e in ipairs(meta.events)do p.events[e]=true end
        programs[id]=p;order[#order+1]=id;reserved=reserved+memory;reset_weights()
        return true,meta
    end
    function api.remove(id)
        local ok,why=writable();if not ok then return false,why end
        local p,err=proc(id);if not p then return false,err end
        if p.vm.state().pending>0 then return false,'cancel pending jobs before removal' end
        for i,k in ipairs(order)do if k==id then table.remove(order,i);if i<cursor then cursor=cursor-1 end;break end end
        if cursor>#order then cursor=1 end;programs[id]=nil;reserved=reserved-p.memory;reset_weights();return true
    end
    function api.set_priority(id,priority)
        local ok,why=writable();if not ok then return false,why end
        local p,err=proc(id);if not p then return false,err end
        if type(priority)~='string' or not WEIGHTS[priority] then return false,'invalid priority' end
        p.priority=priority;reset_weights();return true
    end
    function api.set_slice(id,n)
        local ok,why=writable();if not ok then return false,why end
        local p,err=proc(id);if not p then return false,err end
        if not int(n,1,frame_limit)then return false,'invalid process slice' end
        p.slice=n;return true
    end
    function api.suspend_process(id)
        local ok,why=writable();if not ok then return false,why end
        local p,err=proc(id);if not p then return false,err end
        if breakpoint==id then return false,'resume or cancel breakpoint before suspension' end
        p.suspended=true;reset_weights();return true
    end
    function api.resume_process(id)
        local ok,why=writable();if not ok then return false,why end
        local p,err=proc(id);if not p then return false,err end
        p.suspended=false;reset_weights();return true
    end
    function api.dispatch(event,id,target)
        local ok,why=writable();if not ok then return nil,why end
        if paused then return nil,'supervisor paused' end
        if type(event)~='string' or not EVENTS[event] then return nil,'unknown event' end
        if not int(id,1,1e12) or id<=receipt then return nil,'stale or invalid dispatch receipt' end
        if target~=nil and not programs[target] then return nil,'unknown target program' end
        receipt=id;local results={}
        for _,key in ipairs(order)do
            if target==nil or target==key then
                local p=programs[key]
                if p.events[event]then
                    local accepted,reason
                    if p.suspended then accepted,reason=false,'process suspended' else accepted,reason=p.vm.emit(event,id)end
                    add(p,accepted and 'accepted_events' or 'rejected_events')
                    results[#results+1]={program=key,accepted=accepted,reason=reason}
                end
            end
        end
        return results
    end
    local function execute(key,budget,debug)
        local p=programs[key];add(p,'slices');if debug then add(p,'debug_slices')end
        busy=true;local success,steps,err
        if debug then success,steps,err=pcall(p.vm.debug_step)else success,steps,err=pcall(p.vm.tick,budget)end
        busy=false
        if not success then add(p,'exceptions');trip(key,debug and 'debug step exception; reconcile native state' or 'runtime exception; reconcile native state');return 0,key,'supervisor uncertainty lock' end
        add(p,'operations',steps)
        if p.vm.state().locked then trip(key,'runtime reported uncertainty; reconcile native state');return steps,key,'supervisor uncertainty lock' end
        if err=='breakpoint' then paused=true;breakpoint=key;add(p,'breakpoints')elseif debug then breakpoint=nil end
        return steps,key,err
    end
    function api.tick(budget)
        local ok,why=writable();if not ok then return 0,nil,why end
        if paused then return 0,nil,'supervisor paused' end
        if budget~=nil and not int(budget,1,frame_limit)then return 0,nil,'invalid tick budget' end
        ticks=math.min(1e12,ticks+1)
        -- Smooth weighted round robin. Equal weights retain original RR order.
        -- Idle/suspended processes accumulate no credit. One VM slice globally.
        local selected,index,sum,best=nil,nil,0,nil;local pending=false
        for offset=0,#order-1 do
            local i=(cursor+offset-1)%#order+1;local key=order[i];local p=programs[key]
            local has=p.vm.state().pending>0;if has then pending=true end
            if has and not p.suspended then
                local weight=WEIGHTS[p.priority];sum=sum+weight;p.credit=math.min(64,p.credit+weight)
                if not best or p.credit>best then selected,index,best=key,i,p.credit end
            else p.credit=0 end
        end
        if not selected then idle_ticks=math.min(1e12,idle_ticks+1);return 0,nil,pending and 'all pending processes suspended' or nil end
        local p=programs[selected];p.credit=math.max(-64,p.credit-sum);cursor=index%#order+1
        for _,key in ipairs(order)do local q=programs[key];if key~=selected and not q.suspended and q.vm.state().pending>0 then add(q,'wait_ticks')end end
        return execute(selected,math.min(budget or frame_limit,PROFILES[profile].instructions,p.slice),false)
    end
    function api.set_breakpoints(id,lines)
        local ok,why=writable();if not ok then return false,why end
        if not programs[id]then return false,'unknown program' end;return programs[id].vm.set_breakpoints(lines)
    end
    function api.debug_step(id)
        local ok,why=writable();if not ok then return 0,nil,why end
        if not paused then return 0,nil,'pause supervisor before stepping' end
        if breakpoint and breakpoint~=id then return 0,nil,'step the breakpoint program or resume first' end
        if not programs[id] or programs[id].vm.state().pending==0 then return 0,nil,'no pending target' end
        if programs[id].suspended then return 0,nil,'process suspended' end
        return execute(id,1,true)
    end
    function api.cancel(id)
        local ok,why=writable();if not ok then return false,why end
        if id~=nil and not programs[id]then return false,'unknown program' end
        if id==nil or id==breakpoint then breakpoint=nil end
        if id~=nil then return cancel(programs[id])end
        for _,key in ipairs(order)do cancel(programs[key])end;return true
    end
    function api.pause()local ok,why=writable();if not ok then return false,why end;paused=true;return true end
    function api.resume()local ok,why=writable();if not ok then return false,why end;paused=false;breakpoint=nil;return true end
    function api.state()return {paused=paused,locked=locked,busy=busy,last_dispatch_id=receipt,registered=#order,breakpoint=breakpoint}end
    local function resource(p)
        return {memory=p.memory,priority=p.priority,weight=WEIGHTS[p.priority],slice=p.slice,effective_slice=math.min(p.slice,PROFILES[profile].instructions,frame_limit),suspended=p.suspended,stats=copy(p.stats)}
    end
    function api.status()
        local t={paused=paused,locked=locked,busy=busy,last_dispatch_id=receipt,programs={},max_programs=PROFILES[profile].slots,breakpoint=breakpoint,hardware=profile_state(),profile=copy(total),scheduler_ticks=ticks,idle_ticks=idle_ticks}
        if fault then t.fault={program=fault.program,reason=fault.reason}end
        for _,key in ipairs(order)do local p=programs[key];t.programs[#t.programs+1]={id=key,status=p.vm.status(),resources=resource(p)}end
        return t
    end
    function api.inspect(id)local p=programs[id];if not p then return nil,'unknown program' end;return S.inspect(p.handle)end
    function api.debug_snapshot(id)local p=programs[id];if not p then return nil,'unknown program' end;return p.vm.debug_snapshot()end
    return api
end
