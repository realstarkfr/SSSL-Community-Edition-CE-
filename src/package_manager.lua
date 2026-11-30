-- Declarative single-program packages. No Lua loading, network or file access.
-- The envelope is a valid SSSL comment; workspace schema 1 remains unchanged.
return function(S,C)
    assert(S.VERSION=='1.0.0' and C.SCHEMA==1,'SSSL package manager version mismatch')
    local M={};local PREFIX='__pkg_';local MAX=C.limits().source
    M.TRANSPORT_MAX=MAX+S.limits().lines
    local function normalize(s)
        if type(s)~='string' or #s>M.TRANSPORT_MAX then return nil end
        s=s:gsub('\r\n','\n');if s:find('\r',1,true) then return nil end;return s
    end
    function M.reserved(id)return type(id)=='string' and id:sub(1,#PREFIX):lower()==PREFIX end
    function M.key(id)return PREFIX..id end
    local function valid_id(id)return type(id)=='string' and #id<=32 and id:match('^[a-z][a-z0-9_]*$')~=nil end
    local function version(v)
        if type(v)~='string' or #v>17 then return nil end
        local a,b,c=v:match('^(%d+)%.(%d+)%.(%d+)$');if not a then return nil end
        local t={tonumber(a),tonumber(b),tonumber(c)}
        for i,s in ipairs({a,b,c})do if #s>5 or tostring(t[i])~=s then return nil end end
        return t
    end
    function M.compare(a,b)
        local x,y=version(a),version(b);if not x or not y then return nil end
        for i=1,3 do if x[i]~=y[i] then return x[i]<y[i] and -1 or 1 end end;return 0
    end
    local function checksum(s)
        local a,b=1,0;for i=1,#s do a=(a+s:byte(i))%65521;b=(b+a)%65521 end
        return string.format('%04x%04x',b,a)
    end
    local function dependencies(deps,self)
        if type(deps)~='table' or getmetatable(deps) then return nil,'dependency list required' end
        local n=0;for k in pairs(deps)do if type(k)~='number' or k%1~=0 or k<1 or k>8 then return nil,'dependency limit or invalid index' end;n=n+1 end
        local out,seen={},{}
        for i=1,n do
            local d=deps[i];if type(d)~='string' then return nil,'invalid dependency' end
            local id,v=d:match('^([a-z][a-z0-9_]*)@([%d.]+)$')
            if not valid_id(id) or not version(v) or id==self or seen[id] then return nil,'invalid, duplicate or self dependency' end
            seen[id]=true;out[i]=d
        end
        table.sort(out);return out
    end
    function M.pack(id,v,deps,source)
        source=normalize(source)
        if not valid_id(id) or not version(v) or not C.source_ok(source) then return nil,'invalid package identity, version or source' end
        local ds,err=dependencies(deps,id);if not ds then return nil,err end
        local manifest='# SSSLP1 '..id..' '..v..' '..(#ds==0 and '-' or table.concat(ds,','))
        local raw=manifest..' '..checksum(manifest..'\n'..source)..'\n'..source
        if #raw>MAX then return nil,'package exceeds source capacity' end
        local h,why=S.compile(raw);if not h then return nil,why end
        return raw
    end
    function M.inspect(raw)
        raw=normalize(raw)
        if not C.source_ok(raw) then return nil,'invalid or oversized package' end
        local header,source=raw:match('^([^\n]+)\n(.*)$');if not header then return nil,'invalid package framing' end
        local id,v,ds,sum=header:match('^# SSSLP1 ([a-z][a-z0-9_]*) ([%d.]+) ([a-z0-9_@.,%-]+) ([0-9a-f]+)$')
        if not id or #sum~=8 or #ds>512 then return nil,'invalid package manifest' end
        local dep={};if ds~='-' then for d in ds:gmatch('[^,]+')do dep[#dep+1]=d;if #dep>8 then return nil,'dependency limit' end end end
        local canonical,err=M.pack(id,v,dep,source);if not canonical then return nil,err end
        if canonical~=raw then return nil,'package checksum or canonical manifest mismatch' end
        local p=assert(S.compile(raw));local meta=S.describe(p)
        local normalized=assert(dependencies(dep,id));local refs={}
        for i,d in ipairs(normalized)do local k,ver=d:match('^([^@]+)@(.+)$');refs[i]={id=k,version=ver} end
        return {id=id,key=M.key(id),version=v,dependencies=refs,source=source,bundle=canonical,permissions=meta.permissions,events=meta.events,name=meta.name}
    end
    function M.catalog(entries)
        local by,ordered={},{}
        for _,e in ipairs(entries)do if M.reserved(e.id) then
            local p,why=M.inspect(e.source);if not p or p.bundle~=e.source or p.key~=e.id or e.label~=p.id..'@'..p.version or by[p.id] then return nil,'invalid managed entry: '..e.id..': '..tostring(why or 'identity mismatch') end
            by[p.id]=p;ordered[#ordered+1]=p
        end end
        local visiting,done={},{}
        local function visit(p)
            if visiting[p.id] then return false,'dependency cycle: '..p.id end
            if done[p.id] then return true end;visiting[p.id]=true
            for _,d in ipairs(p.dependencies)do local q=by[d.id];if not q or q.version~=d.version then return false,p.id..' requires '..d.id..'@'..d.version end
                local ok,err=visit(q);if not ok then return false,err end end
            visiting[p.id]=nil;done[p.id]=true;return true
        end
        for _,p in ipairs(ordered)do local ok,why=visit(p);if not ok then return nil,why end end
        table.sort(ordered,function(a,b)return a.id<b.id end);return ordered,by
    end
    return M
end
