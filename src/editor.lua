-- Bounded source editor. Positions are zero-based byte offsets; UTF-8 continuation
-- bytes are not valid cursor stops. Original CRLF and arbitrary source bytes are retained.
local M={}
local words={PROGRAM=true,FUNCTION=true,WHEN=true,END=true,IF=true,ELSE=true,REPEAT=true,LET=true,SET=true,RETURN=true,ASSERT=true,PRINT=true,UPLOAD=true,DOWNLOAD=true,AND=true,OR=true,NOT=true}
local values={TRUE=true,FALSE=true,MONEY=true,STORAGE=true,INVENTORY=true,MANUAL=true,ROUND_START=true,ROUND_END=true,BOSS_ACTIVE=true,INVENTORY_FULL=true,SHOP_ENTER=true,SHOP_EXIT=true,HAND_END=true,TAROT=true,PLANET=true,SPECTRAL=true,BROADCAST=true,MODDED=true,JOKER=true}
local library={['MATH.ABS']=true,['MATH.MIN']=true,['MATH.MAX']=true,['MATH.CLAMP']=true,['MATH.FLOOR']=true,['MATH.CEIL']=true,['MATH.ROUND']=true,['MATH.SQRT']=true,['MATH.POW']=true,['TEXT.LENGTH']=true,['TEXT.UPPER']=true,['TEXT.LOWER']=true,['TEXT.CONCAT']=true,['TEXT.SLICE']=true,['TEXT.CONTAINS']=true,['TEXT.STARTS_WITH']=true,['TEXT.ENDS_WITH']=true,['TEXT.EQUAL_IGNORE_CASE']=true,['UTIL.IS_NUMBER']=true,['UTIL.IS_STRING']=true,['UTIL.IS_BOOLEAN']=true,['UTIL.TO_NUMBER']=true,['TRANSFER.SAFE_QUANTITY']=true,['TRANSFER.CAN_MOVE']=true}
local function boundary(s,n)
    if type(n)~='number' or n%1~=0 or n<0 or n>#s then return false end
    local b=s:byte(n+1);return n==0 or not b or b<128 or b>=192
end
local function prev(s,n) n=math.max(0,n-1);while n>0 and not boundary(s,n) do n=n-1 end;return n end
local function nextpos(s,n) n=math.min(#s,n+1);while n<#s and not boundary(s,n) do n=n+1 end;return n end
function M.highlight(line)
    local out,i={},1
    while i<=#line do
        local tail=line:sub(i);local c=tail:sub(1,1);local t,kind
        if c=='#' then t=tail;kind='comment'
        elseif c=='"' then
            local j=2;local closed=false
            while j<=#tail do local x=tail:sub(j,j);if x=='\\' then j=j+2 elseif x=='"' then j=j+1;closed=true;break else j=j+1 end end
            t=tail:sub(1,j-1);kind=closed and 'string' or 'error'
        elseif c:match('[A-Za-z_]') then
            local qualified=tail:match('^[A-Za-z_][A-Za-z_0-9]*%.[A-Za-z_][A-Za-z_0-9]*')
            if qualified and library[qualified:upper()] then t=qualified;kind='value'
            else t=tail:match('^[A-Za-z_][A-Za-z_0-9]*');local u=t:upper();kind=words[u] and 'keyword' or values[u] and 'value' or 'identifier' end
        elseif c:match('%d') then t=tail:match('^%d+%.%d+') or tail:match('^%d+');kind='number'
        elseif c:match('%s') then t=tail:match('^%s+');kind='plain'
        elseif c:match('[+*/%%(),.=<>-]') or tail:sub(1,2)=='!=' then t=(tail:sub(1,2):match('^[=!<>]=$') and tail:sub(1,2)) or c;kind='operator'
        else t=c;kind='error' end
        out[#out+1]={text=t,kind=kind,first=i,last=i+#t-1};i=i+#t
    end
    return out
end
function M.new(C,source)
    assert(C.source_ok(source),'invalid initial source')
    local s,caret,anchor=source,0,0
    local undo,redo={},{};local version=0;local api={}
    local function snapshot()return {source=s,caret=caret,anchor=anchor}end
    local function push(t,v)if #t>=32 then table.remove(t,1)end;t[#t+1]=v end
    local function apply(v)s=v.source;caret=v.caret;anchor=v.anchor;version=version+1 end
    function api.state()return {source=s,caret=caret,anchor=anchor,version=version,can_undo=#undo>0,can_redo=#redo>0}end
    function api.select(a,b)if not boundary(s,a) or not boundary(s,b) then return false,'invalid cursor' end;anchor=a;caret=b;return true end
    function api.replace(a,b,text)
        if not boundary(s,a) or not boundary(s,b) or a>b or not C.source_ok(text) then return false,'invalid edit' end
        local v=s:sub(1,a)..text..s:sub(b+1);if not C.source_ok(v) then return false,'source limit or invalid bytes' end
        local pos=a+#text;while pos<#v and not boundary(v,pos) do pos=pos+1 end
        if v==s then caret=pos;anchor=caret;return true end
        push(undo,snapshot());redo={};apply({source=v,caret=pos,anchor=pos});return true
    end
    function api.insert(text)return api.replace(math.min(anchor,caret),math.max(anchor,caret),text)end
    function api.backspace()if anchor~=caret then return api.insert('')end;return api.replace(prev(s,caret),caret,'')end
    function api.delete()if anchor~=caret then return api.insert('')end;return api.replace(caret,nextpos(s,caret),'')end
    function api.move(direction,extend)
        local n=caret
        if direction=='left' then n=not extend and anchor~=caret and math.min(anchor,caret) or prev(s,n)
        elseif direction=='right' then n=not extend and anchor~=caret and math.max(anchor,caret) or nextpos(s,n)
        else return false,'unknown direction' end
        caret=n;if not extend then anchor=n end;return true
    end
    function api.undo()if #undo==0 then return false,'nothing to undo' end;push(redo,snapshot());apply(table.remove(undo));return true end
    function api.redo()if #redo==0 then return false,'nothing to redo' end;push(undo,snapshot());apply(table.remove(redo));return true end
    function api.lines()
        local rows,offset={},0
        for line in (s..'\n'):gmatch('([^\n]*)\n') do rows[#rows+1]={text=line,offset=offset};offset=offset+#line+1 end
        return rows
    end
    function api.position()local rows=api.lines();for i=#rows,1,-1 do if caret>=rows[i].offset then return i,caret-rows[i].offset end end end
    return api
end
return M
