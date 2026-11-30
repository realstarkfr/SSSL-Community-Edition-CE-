-- WORKSPACE: trusted host API. Source/config only on disk; execution remains run scoped.
return function(S,C,Supervisor,host,store,Package)
    assert(S.VERSION=='1.0.0' and C.SCHEMA==1 and type(Supervisor)=='function','SSSL 1.0.0 modules required')
    assert(type(store)=='table' and type(store.load)=='function' and type(store.commit)=='function','workspace store required')
    local ok,loaded,err=pcall(store.load)
    if not ok then return nil,'workspace load exception' end
    if not loaded then return nil,err or 'workspace load failed' end
    local data,why=C.copy(loaded);if not data then return nil,why end
    local function reserved(id)return type(id)=='string' and id:sub(1,6):lower()=='__pkg_' end
    for _,e in ipairs(data.entries)do if reserved(e.id) and not Package then return nil,'managed packages require package manager module' end end
    if Package then local catalog,why=Package.catalog(data.entries);if not catalog then return nil,why end end
    local sup=Supervisor(S,host);local active={};local locked,busy,closed=false,false,false;local fault
    local api={}
    local function find(id)
        for i,e in ipairs(data.entries) do if e.id==id then return i,e end end
    end
    local function lock(reason)
        locked=true;fault=reason
        -- A native uncertainty lock is already terminal in the supervisor.
        -- Storage uncertainty also stops all pending execution.
        sup.cancel();sup.pause()
    end
    local function guard()
        if closed then return false,'workspace closed' end
        if locked then return false,fault end
        if busy then return false,'workspace busy' end
        return true
    end
    local function save(nextdata)
        nextdata.revision=data.revision+1
        local copy,err=C.copy(nextdata);if not copy then return false,err end
        busy=true;local ok,result,reason=pcall(store.commit,data.revision,copy);busy=false
        if not ok or (result~='ok' and result~='blocked' and result~='conflict') then lock('workspace write uncertain; review saved slots');return false,fault end
        if result=='conflict' then lock('workspace revision conflict; reopen after review');return false,fault end
        if result=='blocked' then return false,type(reason)=='string' and reason or 'workspace commit blocked' end
        -- Store contract: ok means exact candidate accepted. Never expose our state table.
        data=nextdata;return true,data.revision
    end
    function api.list()
        local out={}
        for i,e in ipairs(data.entries) do out[i]={id=e.id,label=e.label,bytes=#e.source,active=active[e.id]==true,managed=reserved(e.id)} end
        return out,data.revision
    end
    function api.get(id)
        local _,e=find(id);if not e then return nil,'unknown program' end
        return {id=e.id,label=e.label,source=e.source,active=active[id]==true,managed=reserved(id)},data.revision
    end
    function api.export_source(id)
        local _,e=find(id);if not e then return nil,'unknown program' end;return e.source,data.revision
    end
    function api.validate(source)
        if not C.source_ok(source) then return nil,'invalid or oversized source' end
        local h,err=S.compile(source);if not h then return nil,err end
        return S.describe(h),S.inspect(h)
    end
    function api.check(id)
        local _,e=find(id);if not e then return nil,'unknown program' end;return api.validate(e.source)
    end
    local function revision(expected) return expected==data.revision end
    function api.create(id,label,source,expected)
        local yes,err=guard();if not yes then return false,err end
        if not revision(expected) then return false,'stale workspace revision' end
        if reserved(id) or not C.id_ok(id) or find(id) or not C.label_ok(label) or not C.source_ok(source) then return false,'invalid or duplicate program' end
        local nextdata=assert(C.copy(data));nextdata.entries[#nextdata.entries+1]={id=id,label=label,source=source};return save(nextdata)
    end
    -- Import text only. A valid script is never automatically activated or granted permissions.
    function api.import_source(id,label,source,expected)
        return api.create(id,label,source,expected)
    end
    function api.replace(id,label,source,expected)
        local yes,err=guard();if not yes then return false,err end
        if not revision(expected) then return false,'stale workspace revision' end
        local i=find(id);if reserved(id) then return false,'managed package; use package manager' end;if not i or active[id] then return false,'unknown or active program; stop before editing' end
        if not C.label_ok(label) or not C.source_ok(source) then return false,'invalid label or source' end
        local nextdata=assert(C.copy(data));nextdata.entries[i]={id=id,label=label,source=source};return save(nextdata)
    end
    function api.delete(id,expected)
        local yes,err=guard();if not yes then return false,err end
        if not revision(expected) then return false,'stale workspace revision' end
        local i=find(id);if reserved(id) then return false,'managed package; use package manager' end;if not i or active[id] then return false,'unknown or active program; stop before deleting' end
        local nextdata=assert(C.copy(data));table.remove(nextdata.entries,i);return save(nextdata)
    end
    -- Managed source and package metadata share the exact same checksummed commit.
    function api.package_list()
        if not Package then return nil,'package manager unavailable' end
        local items,why=Package.catalog(data.entries);if not items then return nil,why end
        for _,p in ipairs(items)do p.active=active[p.key]==true end;return items,data.revision
    end
    local function candidate(raw)
        if not Package then return nil,'package manager unavailable' end
        local p,why=Package.inspect(raw);if not p then return nil,why end
        local i,e=find(p.key);if active[p.key] then return nil,'deactivate package before upgrading' end
        if e then local old=assert(Package.inspect(e.source));if Package.compare(p.version,old.version)~=1 then return nil,'upgrade requires a strictly newer version' end;p.previous=old.version end
        local d=assert(C.copy(data));d.entries[i or (#d.entries+1)]={id=p.key,label=p.id..'@'..p.version,source=p.bundle}
        local valid,err=C.copy(d);if not valid then return nil,err end
        local graph,reason=Package.catalog(valid.entries);if not graph then return nil,reason end
        return valid,p
    end
    function api.package_plan(raw)
        local yes,err=guard();if not yes then return nil,err end
        local d,p=candidate(raw);if not d then return nil,p end;p.revision=data.revision;return p
    end
    function api.package_install(raw,expected)
        local yes,err=guard();if not yes then return false,err end
        if not revision(expected) then return false,'stale package approval revision' end
        local d,p=candidate(raw);if not d then return false,p end
        return save(d)
    end
    function api.package_export(id)
        if not Package or type(id)~='string' then return nil,'package manager unavailable or invalid id' end
        local _,e=find(Package.key(id));if not e then return nil,'package not installed' end;return e.source,data.revision
    end
    function api.package_remove(id,expected)
        local yes,err=guard();if not yes then return false,err end
        if not Package or type(id)~='string' then return false,'package manager unavailable or invalid id' end
        if not revision(expected) then return false,'stale package approval revision' end
        local key=Package.key(id);local i=find(key);if not i or active[key] then return false,'unknown or active package; deactivate first' end
        local d=assert(C.copy(data));table.remove(d.entries,i)
        local graph,why=Package.catalog(d.entries);if not graph then return false,why end
        return save(d)
    end
    local function grant_copy(grants,meta)
        local requested={upload={},download={}};local out={upload={},download={}}
        for _,p in ipairs(meta.permissions) do requested[p.direction][p.partition]=true end
        if type(grants)~='table' or getmetatable(grants)~=nil then return nil,'explicit permission table required' end
        for d,ps in pairs(grants) do
            if not requested[d] or type(ps)~='table' or getmetatable(ps)~=nil then return nil,'invalid permission direction' end
            for p,value in pairs(ps) do
                if not requested[d][p] or type(value)~='boolean' then return nil,'permission not requested by source' end
                if value then out[d][p]=true end
            end
        end
        return out
    end
    function api.activate(id,grants,expected)
        local yes,err=guard();if not yes then return false,err end
        if not revision(expected) then return false,'stale approval revision' end
        local _,e=find(id);if not e or active[id] then return false,'unknown or already active program' end
        local h,reason=S.compile(e.source);if not h then return false,reason end
        local meta=S.describe(h);local permissions,why=grant_copy(grants,meta);if not permissions then return false,why end
        local registered,result=sup.register(id,e.source,permissions)
        if registered then active[id]=true end
        return registered,result
    end
    function api.deactivate(id)
        local yes,err=guard();if not yes then return false,err end
        if not active[id] then return false,'program not active' end
        local cancelled,reason=sup.cancel(id);if not cancelled then return false,reason end
        local removed,why=sup.remove(id);if removed then active[id]=nil end;return removed,why
    end
    function api.dispatch(event,receipt,id)
        local yes,err=guard();if not yes then return nil,err end
        if event~='MANUAL' or not active[id] then return nil,'only targeted MANUAL dispatch is enabled in WORKSPACE' end
        return sup.dispatch(event,receipt,id)
    end
    function api.tick(budget)
        local yes,err=guard();if not yes then return 0,nil,err end
        busy=true;local good,n,id,reason=pcall(sup.tick,budget);busy=false
        if not good then lock('supervisor exception; reconcile RC8 before restarting');return 0,nil,fault end
        if sup.state().locked then lock('native transfer uncertainty; reconcile RC8 before restarting') end
        return n,id,reason
    end
    function api.set_breakpoints(id,lines)
        local yes,err=guard();if not yes then return false,err end
        if not active[id] then return false,'program not active' end
        return sup.set_breakpoints(id,lines)
    end
    function api.debug_step(id)
        local yes,err=guard();if not yes then return 0,nil,err end
        if not active[id] then return 0,nil,'program not active' end
        busy=true;local good,n,key,why=pcall(sup.debug_step,id);busy=false
        if not good then lock('debugger exception; reconcile RC8 before restarting');return 0,nil,fault end
        if sup.state().locked then lock('native transfer uncertainty; reconcile RC8 before restarting') end
        return n,key,why
    end
    function api.pause() local yes,err=guard();if not yes then return false,err end;return sup.pause() end
    function api.resume() local yes,err=guard();if not yes then return false,err end;return sup.resume() end
    function api.cancel(id) local yes,err=guard();if not yes then return false,err end;return sup.cancel(id) end
    function api.debug_snapshot(id) return sup.debug_snapshot(id) end
    -- Trusted run-scoped resource controls; no source syntax or persistence changes.
    function api.hardware() return sup.hardware() end
    for _,method in ipairs({'configure_hardware','set_priority','set_slice','suspend_process','resume_process'}) do
        local m=method;api[m]=function(...)
            local yes,err=guard();if not yes then return false,err end
            return sup[m](...)
        end
    end
    function api.status()
        return {revision=data.revision,count=#data.entries,locked=locked,busy=busy,closed=closed,fault=fault,runtime=sup.status()}
    end
    function api.close()
        if busy then return false,'workspace busy' end
        if closed then return true end
        sup.cancel();sup.pause()
        if not sup.state().locked then for id in pairs(active) do sup.remove(id) end end
        active={};closed=true;return true
    end
    return api
end
