-- SSSL 0.3.0 WORKSPACE. Declarative, bounded data; never load/eval.
local M={SCHEMA=1}
local MAX_ENTRIES,MAX_SOURCE,MAX_TOTAL,MAX_LABEL,MAX_RECORD,MAX_REV=32,16384,262144,96,270336,1000000000
function M.limits() return {entries=MAX_ENTRIES,source=MAX_SOURCE,total_source=MAX_TOTAL,label=MAX_LABEL,record=MAX_RECORD,revision=MAX_REV} end
local function plain(t) return type(t)=='table' and getmetatable(t)==nil end
local function int(n,min,max) return type(n)=='number' and n==n and n%1==0 and n>=min and n<=max end
local function fields(t,allowed)
    if not plain(t) then return false end
    for k in pairs(t) do if not allowed[k] then return false end end
    return true
end
function M.id_ok(id) return type(id)=='string' and #id<=48 and id:match('^[A-Za-z_][A-Za-z_0-9]*$')~=nil end
function M.source_ok(s)
    return type(s)=='string' and #s<=MAX_SOURCE and not s:find('[%z\1-\8\11\12\14-\31\127]')
end
function M.label_ok(s) return type(s)=='string' and #s>0 and #s<=MAX_LABEL and not s:find('[%z\1-\31\127]') end
local root_fields={schema=true,revision=true,entries=true}
local entry_fields={id=true,label=true,source=true}
function M.copy(data)
    if not fields(data,root_fields) or data.schema~=1 or not int(data.revision,0,MAX_REV) or not plain(data.entries) then return nil,'invalid workspace schema' end
    local n=0
    for k in pairs(data.entries) do if not int(k,1,MAX_ENTRIES) then return nil,'invalid entry index' end;n=n+1 end
    local out={schema=1,revision=data.revision,entries={}};local seen,total={},0
    for i=1,n do
        local e=data.entries[i]
        if not fields(e,entry_fields) or not M.id_ok(e.id) or not M.label_ok(e.label) or not M.source_ok(e.source) or seen[e.id] then return nil,'invalid or duplicate entry '..i end
        total=total+#e.source;if total>MAX_TOTAL then return nil,'total source limit' end
        seen[e.id]=true;out.entries[i]={id=e.id,label=e.label,source=e.source}
    end
    return out
end
function M.empty() return {schema=1,revision=0,entries={}} end
local function checksum(s)
    local a,b=1,0
    for i=1,#s do a=(a+s:byte(i))%65521;b=(b+a)%65521 end
    return string.format('%04x%04x',b,a)
end
local function decimal(n) return string.format('%.0f',n) end
local function pack(s) return decimal(#s)..'\n'..s end
function M.encode(data)
    local d,err=M.copy(data);if not d then return nil,err end
    local a={decimal(d.revision),'\n',decimal(#d.entries),'\n'}
    for _,e in ipairs(d.entries) do a[#a+1]=pack(e.id);a[#a+1]=pack(e.label);a[#a+1]=pack(e.source) end
    local body=table.concat(a);local record='SSSLW1\n'..checksum(body)..'\n'..body
    if #record>MAX_RECORD then return nil,'record limit' end
    return record
end
function M.decode(record)
    if type(record)~='string' or #record>MAX_RECORD or record:sub(1,7)~='SSSLW1\n' or record:sub(16,16)~='\n' then return nil,'invalid workspace header or record size' end
    local body=record:sub(17);if checksum(body)~=record:sub(8,15) then return nil,'workspace checksum mismatch' end
    local pos=1
    local function number(max)
        local stop=body:find('\n',pos,true);if not stop or stop-pos>10 or stop==pos then error('invalid field length',0) end
        local s=body:sub(pos,stop-1);local n=tonumber(s)
        if not s:match('^%d+$') or not int(n,0,max) or decimal(n)~=s then error('invalid numeric field',0) end
        pos=stop+1;return n
    end
    local function field(max)
        local n=number(max);if pos+n-1>#body then error('truncated field',0) end
        local s=body:sub(pos,pos+n-1);pos=pos+n;return s
    end
    local ok,d=pcall(function()
        local t={schema=1,revision=number(MAX_REV),entries={}};local count=number(MAX_ENTRIES)
        for i=1,count do t.entries[i]={id=field(48),label=field(MAX_LABEL),source=field(MAX_SOURCE)} end
        if pos~=#body+1 then error('trailing workspace data',0) end
        return t
    end)
    if not ok then return nil,d end
    return M.copy(d)
end
return M
