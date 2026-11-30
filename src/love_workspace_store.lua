-- Two alternating checksummed records. Single writer, trusted LÖVE filesystem.
-- No source-controlled filenames, no execution of stored data, no automatic rollback.
return function(C,fs)
    assert(C.SCHEMA==1 and type(fs)=='table' and type(fs.getInfo)=='function' and type(fs.read)=='function' and type(fs.write)=='function','workspace codec and LÖVE filesystem required')
    local names={'kingsofnine_sssl_workspace_a.dat','kingsofnine_sssl_workspace_b.dat'}
    local max=C.limits().record
    local function readslot(i)
        local ok,info=pcall(fs.getInfo,names[i]);if not ok then return nil,'slot metadata failed' end
        if info==nil then return nil,nil end
        if type(info)~='table' or info.type~='file' or type(info.size)~='number' or info.size<0 or info.size>max then return nil,'invalid slot type or size' end
        local good,raw=pcall(fs.read,names[i]);if not good or type(raw)~='string' or #raw~=info.size then return nil,'slot read failed or changed' end
        local d,err=C.decode(raw);if not d then return nil,err end
        if d.revision<1 or (d.revision%2==1 and 1 or 2)~=i then return nil,'invalid slot revision' end
        return d,nil
    end
    local function load()
        local a,ea=readslot(1);local b,eb=readslot(2)
        if ea or eb then return nil,'workspace slot error: '..(ea or eb) end
        if not a and not b then return C.empty() end
        if a and not b and a.revision==1 then return a end
        if not a or not b or math.abs(a.revision-b.revision)~=1 then return nil,'workspace slots incomplete or nonconsecutive; review backups' end
        return a.revision>b.revision and a or b
    end
    local api={load=load}
    function api.commit(expected,nextdata)
        local raw,err=C.encode(nextdata);if not raw then return 'blocked',err end
        if type(expected)~='number' or expected<0 or nextdata.revision~=expected+1 then return 'blocked','invalid revision transition' end
        local current,why=load();if not current then return 'uncertain',why end
        if current.revision~=expected then return 'conflict','workspace revision changed' end
        local i=nextdata.revision%2==1 and 1 or 2
        local ok,result=pcall(fs.write,names[i],raw)
        if not ok or result~=true then return 'uncertain','workspace write not confirmed' end
        local after,reason=load();if not after then return 'uncertain',reason end
        if after.revision~=nextdata.revision or C.encode(after)~=raw then return 'uncertain','workspace readback mismatch' end
        return 'ok'
    end
    return api
end
