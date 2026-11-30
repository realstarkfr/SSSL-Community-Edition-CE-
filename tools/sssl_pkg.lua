-- Offline package builder/inspector. Reads stdin, writes stdout; no installation.
-- lua tools/sssl_pkg.lua pack id 1.0.0 [dependency@1.0.0 ...] < program.sssl
local dir=(arg[0] or ''):match('^(.*[/\\])') or './'
local S=dofile(dir..'../src/sssl.lua');local C=dofile(dir..'../src/workspace_codec.lua')
local P=dofile(dir..'../src/package_manager.lua')(S,C)
local function fail(s)io.stderr:write(tostring(s):gsub('[%z\1-\31\127]','?'),'\n');os.exit(1)end
local input=io.read(P.TRANSPORT_MAX+1) or '';local mode=arg[1]
if mode=='pack' then
    local deps={};for i=4,#arg do deps[#deps+1]=arg[i]end
    local raw,why=P.pack(arg[2],arg[3],deps,input);if not raw then fail(why)end;io.write(raw)
elseif mode=='inspect' or mode=='unpack' then
    local p,why=P.inspect(input);if not p then fail(why)end
    if mode=='unpack' then io.write(p.source)else
        print(p.id..'@'..p.version..' | '..p.name)
        for _,d in ipairs(p.dependencies)do print('Requires '..d.id..'@'..d.version)end
        for _,v in ipairs(p.permissions)do print('Requests '..v.direction..' '..v.partition)end
        print('Source bytes: '..#p.source..' | inactive on import')
    end
else fail('usage: pack ID VERSION [DEP@VERSION ...] | inspect | unpack')end
