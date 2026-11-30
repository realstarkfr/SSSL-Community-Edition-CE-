local S=dofile('src/sssl.lua');local count=0
local function eq(a,b,msg)count=count+1;assert(a==b,(msg or 'comparison')..': '..tostring(a)..' ~= '..tostring(b))end
local host={read=function()error('pure function touched host')end,transfer=function()error('pure function attempted transfer')end}
local function run(body)
 local p,e=S.compile('PROGRAM QA\nWHEN MANUAL\n'..body..'\nEND');assert(p,e)
 local vm=assert(S.new(p,host));eq(vm.emit('MANUAL',1),true)
 for i=1,100 do if vm.state().pending==0 then break end;vm.tick()end
 eq(vm.state().pending,0);return vm.status().logs
end
local cases={
 {'MATH.ABS(-4)',4},{'MATH.MIN(3, 7)',3},{'MATH.MAX(-3, -7)',-3},{'MATH.CLAMP(20, 0, 8)',8},
 {'MATH.FLOOR(-1.2)',-2},{'MATH.CEIL(-1.2)',-1},{'MATH.ROUND(-2.5)',-3},{'MATH.ROUND(2.5)',3},
 {'MATH.SQRT(81)',9},{'MATH.POW(2, 10)',1024},{'TEXT.LENGTH("abc")',3},
 {'TEXT.UPPER("Hi")','HI'},{'TEXT.LOWER("Hi")','hi'},{'TEXT.CONCAT("a", "b")','ab'},
 {'TEXT.SLICE("abc", 2, 2)','bc'},{'TEXT.SLICE("abc", 4, 0)',''},
 {'TEXT.CONTAINS("a%b", "%")',true},{'TEXT.CONTAINS("abc", ".")',false},
 {'TEXT.STARTS_WITH("abc", "ab")',true},{'TEXT.ENDS_WITH("abc", "bc")',true},{'TEXT.ENDS_WITH("abc", "")',true},
 {'TEXT.EQUAL_IGNORE_CASE("AbC", "aBc")',true},{'UTIL.IS_NUMBER(1)',true},{'UTIL.IS_NUMBER("1")',false},
 {'UTIL.IS_STRING("x")',true},{'UTIL.IS_BOOLEAN(FALSE)',true},{'UTIL.TO_NUMBER("-12.5")',-12.5},
 {'TRANSFER.SAFE_QUANTITY(100, 40)',8},{'TRANSFER.SAFE_QUANTITY(0, 40)',0},{'TRANSFER.CAN_MOVE(2, 3, 3)',false},
 {'TRANSFER.CAN_MOVE(2, 3, 2)',true},{'math.abs(-2) + MATH.MAX(1, 3)',5},
 {'FALSE AND MATH.SQRT(-1) == 0',false}
}
for _,c in ipairs(cases)do local l=run('PRINT '..c[1]);eq(l[#l].level,'DONE',c[1]);eq(type(c[2])=='number' and tonumber(l[1].message) or l[1].message,type(c[2])=='number' and c[2] or tostring(c[2]),c[1])end
for _,expr in ipairs({'MATH.SQRT(-1)','MATH.POW(1000000, 3)','MATH.POW(-1, 0.5)','MATH.CLAMP(1, 2, 1)','TEXT.LENGTH(1)','TEXT.CONCAT("'..string.rep('x',200)..'", "'..string.rep('y',200)..'")','TEXT.SLICE("abc", 0, 1)','TEXT.SLICE("abc", 1, 4)','UTIL.TO_NUMBER("1e3")','UTIL.TO_NUMBER(" 1")','UTIL.TO_NUMBER("1000000000001")','TRANSFER.SAFE_QUANTITY(-1, 2)','TRANSFER.CAN_MOVE(10, 10, 9)'})do local l=run('PRINT '..expr);eq(l[#l].level,'ERROR',expr)end
for _,expr in ipairs({'MATH.UNKNOWN(1)','MATH.ABS(1, 2)','TEXT.LENGTH()','OS.EXECUTE("x")','MATH.ABS','MATH.ABS.EXEC(1)'})do local p,e=S.compile('PROGRAM QA\nWHEN MANUAL\nPRINT '..expr..'\nEND');eq(p,nil,expr);eq(type(e),'string')end
local a=S.library();eq(#a,24);local first=a[1].name;a[1].name='BAD';eq(S.library()[1].name,first)
local src=assert(io.open('examples/standard_library.sssl'));local p=assert(S.compile(src:read('*a')));src:close();eq(#S.describe(p).permissions,0);local vm=assert(S.new(p,host));eq(vm.emit('MANUAL',1),true);while vm.state().pending>0 do vm.tick()end;local logs=vm.status().logs;eq(logs[1].message,'Hello, DATAVERSE');eq(tonumber(logs[2].message),9);eq(logs[3].level,'DONE')
-- Existing unqualified user function names still work.
local p=assert(S.compile('PROGRAM Math\nFUNCTION ABS(a)\nRETURN a\nEND\nWHEN MANUAL\nPRINT ABS(-3)\nEND'));eq(type(p),'table')
local E=dofile('src/editor.lua');for _,v in ipairs(S.library())do local t=E.highlight(v.name..'(1)');eq(t[1].text,v.name);eq(t[1].kind,'value')end
print('PASS STANDARD LIBRARY: '..count..' assertions');return count
