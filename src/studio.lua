-- Trusted controller, one workspace and one scheduler. No host game hooks.
return function(W,E,C)
    local api={};local id,label,revision,base,editor,compiled;local points_by_id={}
    local function active()local p=id and W.get(id);return p and p.active end
    local function invalidate()compiled=nil;if id and not active() then points_by_id[id]=nil end end
    local function dirty()return editor and editor.state().source~=base or false end
    local function managed()local p=id and W.get(id);return p and p.managed or false end
    local function editable()return editor and not managed() and not active() and not W.status().locked and not W.status().closed end
    local function editcall(method,...)
        if not editable() then return false,'no editable source; deactivate first' end
        local before=editor.state().version;local ok,why=editor[method](...)
        if editor.state().version~=before then invalidate() end;return ok,why
    end
    function api.open(key)
        if dirty() then return false,'save or discard current draft first' end
        local p,r=W.get(key);if not p then return false,r end
        id,label,revision,base=p.id,p.label,r,p.source;editor=E.new(C,p.source);invalidate();return true
    end
    function api.clear()
        if dirty() or active() then return false,'save/discard and deactivate before closing source' end
        id,label,revision,base,editor,compiled=nil,nil,nil,nil,nil,nil;return true
    end
    function api.discard()
        if not editor then return false,'no open source' end
        local p,r=W.get(id);if not p then return false,r end
        editor=E.new(C,p.source);base,label,revision=p.source,p.label,r;invalidate();return true
    end
    function api.create(key,name,source)
        if dirty() then return false,'save or discard current draft first' end
        local _,r=W.list();local ok,why=W.create(key,name,source,r);if not ok then return false,why end;return api.open(key)
    end
    function api.select(a,b)if not editor then return false,'no open source' end;return editor.select(a,b)end
    function api.move(d,extend)if not editor then return false,'no open source' end;return editor.move(d,extend)end
    for _,method in ipairs({'replace','insert','backspace','delete','undo','redo'}) do local m=method;api[m]=function(...)return editcall(m,...)end end
    function api.save()
        if not editable() then return false,'no editable source' end
        if not dirty() then return true,revision end
        local source=editor.state().source;local ok,r=W.replace(id,label,source,revision)
        if ok then revision=r;base=source end;return ok,r
    end
    function api.compile()
        if not editor then return false,'no open source' end
        local meta,listing=W.validate(editor.state().source)
        if not meta then compiled=nil;return false,{message=listing,line=tonumber(tostring(listing):match('^line (%d+):'))}end
        compiled={version=editor.state().version,revision=revision};return true,meta,listing
    end
    function api.activate(grants)
        if not editor or dirty() or not compiled or compiled.version~=editor.state().version or compiled.revision~=revision then return false,'save and compile exact source before approval' end
        local p,r=W.get(id);if not p or r~=revision or p.source~=base then return false,'stale source approval; reopen draft' end
        return W.activate(id,grants,revision)
    end
    function api.breakpoints(lines)
        if not active() then return false,'activate before setting breakpoints' end
        local ok,why=W.set_breakpoints(id,lines);if ok then local points={};for i,v in ipairs(lines)do points[i]=v end;points_by_id[id]=points end;return ok,why
    end
    function api.run()
        if not active() or dirty() then return false,'activate saved source first' end
        local st=W.status().runtime;local result,why=W.dispatch('MANUAL',st.last_dispatch_id+1,id)
        if not result then return false,why end
        if #result~=1 then return false,'no MANUAL handler' end
        return result[1].accepted,result[1].reason
    end
    function api.pause()return W.pause()end
    function api.resume()return W.resume()end
    function api.stop()if not active() then return false,'no active program' end;return W.cancel(id)end
    function api.deactivate()if not active() then return false,'no active program' end;local ok,why=W.deactivate(id);if ok then points_by_id[id]=nil end;return ok,why end
    -- These are alternate frame operations. Never call both in the same frame.
    function api.tick(budget)return W.tick(budget)end
    function api.step()if not active() then return 0,nil,'no active program' end;return W.debug_step(id)end
    function api.snapshot()
        local p={};for i,v in ipairs(points_by_id[id] or {})do p[i]=v end
        local state=W.status();local runtime
        for _,v in ipairs(state.runtime.programs) do if v.id==id then runtime=v.status end end
        return {id=id,label=label,revision=revision,dirty=dirty(),managed=managed(),active=active() or false,editor=editor and editor.state(),lines=editor and editor.lines(),breakpoints=p,workspace=state,runtime=runtime,debug=id and W.debug_snapshot(id) or nil,compiled=compiled~=nil}
    end
    return api
end
