-- Trusted developer CLI. The player program is data, never Lua code.
-- Usage: lua tools/sssl_cli.lua compile|run|listing|library|check < program.sssl
local dir=(arg[0] or ''):match('^(.*[/\\])') or './'
local S=dofile(dir..'../src/sssl.lua')
local mode=arg[1]
local function safe(s)return (tostring(s):gsub('[%z\1-\31\127]',function(c)return string.format('\\x%02X',c:byte())end))end
local function report(s,code)io.write(safe(s),'\n');os.exit(code)end
if mode=='library' then for _,v in ipairs(S.library())do print(v.name..'\t'..v.arity..'\t'..v.description)end;os.exit(0)end
local source
if mode=='check' then
    -- Fixed, trusted diagnostic source; no input or game access.
    local family=_VERSION or 'unknown'
    local j=rawget(_G,'jit')
    local runtime=type(j)=='table' and type(j.version)=='string' and j.version or family
    if not (family=='Lua 5.1' or family=='Lua 5.2' or family=='Lua 5.3' or family=='Lua 5.4' or family=='Lua 5.5') then
        report('ERROR unsupported Lua runtime family: '..family,2)
    end
    print('RUNTIME '..safe(runtime)..' | '..safe(family))
    source=[[PROGRAM ToolchainCheck
WHEN MANUAL
    PRINT MATH.ABS(-42)
    ASSERT MATH.POW(2, 10) == 1024
    ASSERT TEXT.CONCAT("SS", "SL") == "SSSL"
    ASSERT 9 % 4 == 1
    LET n = 0
    REPEAT 3
        SET n = n + 1
    END
    ASSERT n == 3
END
]]
    mode='run'
elseif mode=='compile' or mode=='run' or mode=='listing' then
    source=io.read(S.limits().source+1) or ''
else report('ERROR invalid command',2)end
local p,e=S.compile(source);if not p then report('ERROR '..e,1)end
local desc=S.describe(p)
print('OK '..desc.name..' | '..desc.instructions..' instructions | SSSL '..S.VERSION)
if mode=='compile' then os.exit(0)end
if mode=='listing' then
    local listing=S.inspect(p)
    local function show(name,body)
        print('['..name..']')
        for _,ins in ipairs(body)do print(string.format('%04d  line %-3d %-15s %s %s',ins.pc,ins.line,ins.op,safe(ins.a==nil and '' or ins.a),safe(ins.b==nil and '' or ins.b)))end
    end
    for _,name in ipairs(desc.events)do show(name,listing.handlers[name])end
    for _,name in ipairs(desc.functions)do show(name,listing.functions[name].code)end
    os.exit(0)
end
local host={read=function()return nil,'offline developer CLI: game state unavailable'end,transfer=function()return 'blocked','offline developer CLI: no card access'end}
local vm=assert(S.new(p,host,{}));local ok,why=vm.emit('MANUAL',1)
if not ok then report('ERROR '..tostring(why),1)end
local ticks=0
while vm.state().pending>0 do
    ticks=ticks+1;if ticks>2048 then report('ERROR offline tick limit',1)end
    local n=vm.tick();if n==0 and vm.state().pending>0 then report('ERROR offline runtime stalled',1)end
end
local logs=vm.status().logs;local failed=false
for _,v in ipairs(logs)do
    print(v.level..(v.line and (' line '..v.line..': ') or ' ')..safe(v.message));if v.level=='ERROR' then failed=true end
end
os.exit(failed and 1 or 0)
