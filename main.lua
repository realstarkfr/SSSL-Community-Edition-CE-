-- Standalone LÖVE developer preview only. Never load this entrypoint in Balatro.
-- The actual DATAVERSE menu must embed src/studio.lua and use native-safe scheduling.
local function loadmod(n)return require('src.'..n)end
local S,C,Supervisor,W,Store,E,Studio=loadmod('sssl'),loadmod('workspace_codec'),loadmod('supervisor'),loadmod('workspace'),loadmod('love_workspace_store'),loadmod('editor'),loadmod('studio')
local Package=loadmod('package_manager')(S,C)
local workspace,studio,load_error
local g=love.graphics
local font,small,large,mono
local status='Ready';local diagnostic,manifest,listing
local top,left,libtop=1,0,1
local cache_source,cache_rows=nil,{}
local focus=true;local pending_step=false;local buttons={};local resource_page=false
local package_page=false;local pkg_items,pkg_revision,pkg_selection,pkg_review,pkg_raw,pkg_remove_review={},0,nil,nil,nil,nil;local pkg_top=1
local W0,H0=1280,800
local X,Y,EW,EH=239,114,695,430
local LH=21
local colors={bg={.045,.065,.10},panel={.075,.105,.16},edge={.17,.23,.32},fg={.88,.92,.97},dim={.52,.62,.72},cyan={.35,.85,.94},green={.45,.9,.65},red={1,.44,.47},amber={1,.77,.38},selection={.17,.30,.43}}
local syntax={keyword={.75,.65,1},value={.40,.85,.95},number={1,.77,.38},string={.48,.87,.64},comment={.42,.56,.49},operator={.75,.82,.92},error={1,.44,.47},plain=colors.fg,identifier=colors.fg}
local function printable(s) -- ASCII-only preview rendering; source bytes are never changed.
    return (tostring(s or ''):gsub('\t','    '):gsub('[\r]',''):gsub('[\0-\8\11\12\14-\31\127-\255]','?'))
end
local function color(c)g.setColor(c[1],c[2],c[3],1)end
local function rect(c,x,y,w,h,r)color(c);g.rectangle('fill',x,y,w,h,r or 0,r or 0)end
local function text(s,x,y,c,f)g.setFont(f or font);color(c or colors.fg);g.print(printable(s),x,y)end
local function clip(x,y,w,h) local sw,sh=g.getDimensions();g.setScissor(x*sw/W0,y*sh/H0,w*sw/W0,h*sh/H0)end
local function unclip()g.setScissor()end
local function button(label,x,y,w,fn,enabled)
    local on=enabled~=false;rect(on and colors.edge or colors.panel,x,y,w,29,5)
    text(label,x+8,y+6,on and colors.fg or colors.dim,small)
    if on then buttons[#buttons+1]={x=x,y=y,w=w,h=29,fn=fn}end
end
local function report(ok,why,success)status=ok and (success or 'OK') or tostring(type(why)=='table' and why.message or why or 'Rejected');return ok end
local function clearcheck()diagnostic=nil;manifest=nil;listing=nil end
local function resetview()top,left=1,0;clearcheck();focus=true end
local function snap()return studio and studio.snapshot()end
local function ensure_caret()
    local s=snap();if not s or not s.editor then return end
    local pos=s.editor.caret;local rows=s.lines;local ln=1
    for i=#rows,1,-1 do if pos>=rows[i].offset then ln=i;break end end
    if ln<top then top=ln elseif ln>=top+19 then top=ln-18 end
    local px=mono:getWidth(printable(rows[ln].text:sub(1,pos-rows[ln].offset)))
    local width=EW-67;if px<left then left=px elseif px>left+width-12 then left=px-width+12 end
end
local function edit(method,...)
    if not studio then return end
    local old=snap();local ok,why=studio[method](...);if not ok then report(ok,why);return end
    if old and old.editor and snap().editor.version~=old.editor.version then clearcheck();status='Draft edited' end
    ensure_caret()
end
local function do_compile()
    local ok,a,b=studio.compile();clearcheck()
    if ok then manifest,listing=a,b;status='Compiled '..a.name else diagnostic=a;report(false,a)end
end
local function newprogram(source)
    local entries=workspace.list();local used={};for _,v in ipairs(entries)do used[v.id]=true end
    local n=1;while used['Program'..n] do n=n+1 end
    local id='Program'..n;local ok,why=studio.create(id,id,source or ('PROGRAM '..id..'\nWHEN MANUAL\n    PRINT 42\nEND\n'))
    if report(ok,why,'Created '..id) then resetview()end
end
local function choose(id)local ok,why=studio.open(id);if report(ok,why,'Opened '..id)then resetview()end end
local function action(method,success,...)
    pending_step=false;local ok,why=studio[method](...);report(ok,why,success)
end
local function transfer_summary(meta)
    local t={};for _,p in ipairs(meta.permissions)do t[#t+1]=p.direction..' '..p.partition end;return t
end
function love.load()
    font=g.newFont(15);small=g.newFont(13);large=g.newFont(23);mono=g.newFont(15)
    love.keyboard.setKeyRepeat(true)
    local host={read=function()return nil,'game query unavailable in standalone Studio' end,transfer=function()return 'blocked','native transfers disabled in standalone Studio' end}
    workspace,load_error=W(S,C,Supervisor,host,Store(C,love.filesystem),Package);if not workspace then return end
    studio=Studio(workspace,E,C)
    local entries=workspace.list();if #entries>0 then choose(entries[1].id)else newprogram()end
end
function love.update()
    if not studio then return end
    if pending_step then
        pending_step=false;local n,_,why=studio.step();status=n>0 and 'Executed one VM operation' or tostring(why or 'No pending operation')
    else
        local st=workspace.status();if st.locked or st.closed or st.runtime.paused then return end
        local n,id,why=studio.tick();if why=='breakpoint' then status='Breakpoint reached: '..id elseif why and id then status=why end
    end
end
local function draw_editor(s)
    rect(colors.panel,X,Y,EW,EH,6);text('SOURCE  /  '..(s.id or 'No program')..(s.dirty and '  *' or ''),X+12,Y+8,colors.cyan,small)
    if not s.editor then return end
    if cache_source~=s.editor.source then cache_source=s.editor.source;cache_rows={} end
    local bp={};for _,ln in ipairs(s.breakpoints)do bp[ln]=true end
    local curr=s.debug and s.debug.queue[1];local curline=curr and (curr.transfer and curr.transfer.line or curr.line)
    local lo,hi=math.min(s.editor.anchor,s.editor.caret),math.max(s.editor.anchor,s.editor.caret)
    local tx=X+61;clip(X+3,Y+32,EW-6,EH-35)
    for i=top,math.min(#s.lines,top+18)do
        local row=s.lines[i];local yy=Y+33+(i-top)*LH
        if i==curline then rect({.13,.23,.21},X+4,yy,EW-8,LH)end
        if diagnostic and diagnostic.line==i then rect({.30,.13,.17},X+4,yy,EW-8,LH)end
        if bp[i] then color(colors.red);g.circle('fill',X+12,yy+9,5)end
        text(i,X+22,yy+1,colors.dim,small)
        if lo<hi and hi>row.offset and lo<=row.offset+#row.text then
            local a=math.max(0,lo-row.offset);local b=math.min(#row.text,hi-row.offset)
            local ax=mono:getWidth(printable(row.text:sub(1,a)));local bx=mono:getWidth(printable(row.text:sub(1,b)))
            if hi>row.offset+#row.text then bx=bx+5 end
            clip(tx,yy,EW-65,LH);rect(colors.selection,tx+ax-left,yy,bx-ax,LH);clip(X+3,Y+32,EW-6,EH-35)
        end
        clip(tx,yy,EW-65,LH)
        if not cache_rows[i] then
            local tokens={};local xx=0
            for _,token in ipairs(E.highlight(row.text))do local p=printable(token.text);local width=mono:getWidth(p);tokens[#tokens+1]={text=p,x=xx,width=width,kind=token.kind};xx=xx+width end
            cache_rows[i]=tokens
        end
        for _,token in ipairs(cache_rows[i])do
            if token.x>left+EW-65 then break end
            if token.x+token.width>=left then text(token.text,tx+token.x-left,yy,syntax[token.kind],mono)end
        end
        if focus and s.editor.caret>=row.offset and s.editor.caret<=row.offset+#row.text then
            local cx=tx+mono:getWidth(printable(row.text:sub(1,s.editor.caret-row.offset)))-left;rect(colors.cyan,cx,yy+1,1,17)
        end
        clip(X+3,Y+32,EW-6,EH-35)
    end
    unclip()
end
local function draw_inspector(s)
    local x=947;rect(colors.panel,x,Y,319,EH,6);clip(x+8,Y+4,303,EH-8)
    text('INSPECTOR',x+12,Y+8,colors.cyan,small);local y=Y+37
    local function line(v,c)if y<Y+EH-18 then text(v,x+12,y,c,small);y=y+20 end end
    line(s.workspace.locked and 'LOCKED - reconcile' or s.workspace.runtime.paused and 'PAUSED' or s.active and 'ACTIVE' or 'INACTIVE',s.workspace.locked and colors.red or colors.green)
    line('Revision: '..tostring(s.revision or '-'));line('Breakpoints: '..#s.breakpoints)
    if manifest then
        line('Compiled: '..manifest.name,colors.green);line('Events: '..table.concat(manifest.events,', '))
        line('Functions: '..#manifest.functions);local n=0;for _,ops in pairs(listing.handlers)do n=n+#ops end;for _,f in pairs(listing.functions)do n=n+#f.code end
        line('Bytecode operations: '..n);line('Requested permissions:',colors.amber)
        local req=transfer_summary(manifest);if #req==0 then line('None')else for _,v in ipairs(req)do line(v..' (denied)')end end
    elseif diagnostic then line('Compile error: line '..tostring(diagnostic.line or '?'),colors.red)end
    local q=s.debug and s.debug.queue[1]
    if q then
        line('DEBUG: '..q.scope..' / PC '..q.pc,colors.cyan);line('Steps '..q.steps..'  Moves '..q.moves);line('Stack '..q.stack_size..'  Frames '..#q.frames)
        if q.transfer then line('Pending '..q.transfer.direction..' '..q.transfer.partition..' x'..q.transfer.remaining,colors.amber)end
        local keys={};for k in pairs(q.variables)do keys[#keys+1]=k end;table.sort(keys)
        for _,k in ipairs(keys)do line(k..' = '..tostring(q.variables[k]))end
    end
    unclip()
end
local priorities={'background','normal','high','critical'}
local slices={8,16,32,64}
local function next_value(values,current)
    for i,v in ipairs(values)do if v==current then return values[i%#values+1] end end
    return values[1]
end
local function resource_action(method,success,...)
    pending_step=false;local ok,why=workspace[method](...);report(ok,why,success)
end
local function draw_resources(s)
    local hw=workspace.hardware();local rt=s.workspace.runtime;local usable=not s.workspace.locked and not s.workspace.closed
    rect(colors.panel,14,90,1252,652,6)
    text('HYPERVISOR / RESOURCE MANAGER',26,102,colors.cyan,large)
    text('Virtual resources, not physical CPU/RAM. Session-only settings.',26,134,colors.dim,small)
    local x=26
    for _,p in ipairs(hw.profiles)do
        local id=p.id
        button((hw.profile==id and '* ' or '')..id:upper(),x,166,157,function()resource_action('configure_hardware','Hardware: '..id,id)end,usable)
        text(p.slots..' slots / '..p.memory..' vRAM / '..p.instructions..' ops',x,201,colors.dim,small);x=x+168
    end
    local r=hw.reserved/hw.memory
    text('vRAM '..hw.reserved..' / '..hw.memory..' credits',735,166,colors.cyan,small)
    rect(colors.edge,735,190,300,10,3);rect(colors.green,735,190,300*r,10,3)
    text('VM slots '..hw.used_slots..' / '..hw.slots..' | '..hw.instructions..' ops per tick',735,207,colors.fg,small)
    text('Global cap: '..hw.reads..' reads / '..hw.transfers..' transfer attempt per tick',735,227,colors.dim,small)
    text('PROCESS',26,259,colors.cyan,small);text('STATE / QUEUE',202,259,colors.cyan,small)
    text('vRAM',382,259,colors.cyan,small);text('PRIORITY',445,259,colors.cyan,small)
    text('SLICE / EFFECTIVE',590,259,colors.cyan,small);text('OPS / READS / MOVES',750,259,colors.cyan,small);text('CONTROL',994,259,colors.cyan,small)
    for i,p in ipairs(rt.programs)do
        local id=p.id;local res=p.resources;local yy=283+(i-1)*45;local st=p.status;local stats=res.stats
        rect(colors.bg,22,yy,1236,40,4)
        clip(26,yy,170,40);text(id,26,yy+11,colors.fg,small);unclip()
        local label=res.suspended and 'SUSPENDED' or st.pending>0 and (rt.paused and 'PAUSED' or 'READY') or 'IDLE'
        text(label..' / '..st.pending,202,yy+11,res.suspended and colors.amber or colors.fg,small)
        text(res.memory,382,yy+11,colors.fg,small)
        button(res.priority:upper(),445,yy+5,125,function()resource_action('set_priority','Priority updated: '..id,id,next_value(priorities,res.priority))end,usable)
        button(res.slice..' / '..res.effective_slice,590,yy+5,135,function()resource_action('set_slice','Slice updated: '..id,id,next_value(slices,res.slice))end,usable)
        text(stats.operations..' / '..stats.read_attempts..' / '..stats.confirmed,750,yy+11,colors.fg,small)
        button(res.suspended and 'Wake' or 'Suspend',994,yy+5,100,function()resource_action(res.suspended and 'resume_process' or 'suspend_process',res.suspended and 'Process awake: '..id or 'Process suspended: '..id,id)end,usable)
        button('Cancel',1104,yy+5,90,function()resource_action('cancel','Jobs cancelled: '..id,id)end,usable and st.pending>0)
    end
    local p=rt.profile
    text('SESSION PROFILER',26,653,colors.cyan,small)
    text('Ticks '..rt.scheduler_ticks..'   Idle '..rt.idle_ticks..'   Slices '..p.slices..'   Debug '..p.debug_slices..'   Operations '..p.operations..'   Reads '..p.read_attempts,26,675,colors.fg,small)
    text('Transfers '..p.transfer_attempts..'   Confirmed '..p.confirmed..'   Blocked '..p.blocked..'   Uncertain '..p.uncertain..'   Cancelled jobs '..p.cancelled_jobs..'   Wait ticks '..p.wait_ticks,26,697,colors.fg,small)
    if rt.locked then text('UNCERTAINTY LOCK - reconcile before restarting',26,719,colors.red,small)end
end
local function refresh_packages()
    local list,rev=workspace.package_list();if not list then status=tostring(rev);return end
    pkg_items,pkg_revision=list,rev;pkg_top=math.max(1,math.min(pkg_top,math.max(1,#list-11)))
    local found=false;for _,p in ipairs(list)do if p.id==pkg_selection then found=true end end
    if not found then pkg_selection=list[1] and list[1].id or nil end
    pkg_review,pkg_raw,pkg_remove_review=nil,nil,nil
end
local function draw_packages(s)
    rect(colors.panel,14,114,420,632,6);rect(colors.panel,446,114,820,632,6)
    text('INSTALLED PACKAGES',26,128,colors.cyan,large)
    text(#pkg_items..' installed | workspace revision '..pkg_revision,26,164,colors.dim,small)
    button('Previous',26,190,105,function()pkg_top=math.max(1,pkg_top-12)end,pkg_top>1)
    button('Next',140,190,105,function()pkg_top=math.min(math.max(1,#pkg_items-11),pkg_top+12)end,pkg_top+11<#pkg_items)
    local chosen
    for _,p in ipairs(pkg_items)do if p.id==pkg_selection then chosen=p end end
    for i=pkg_top,math.min(#pkg_items,pkg_top+11)do local p=pkg_items[i];local yy=230+(i-pkg_top)*33
        button((p.id==pkg_selection and '> ' or '')..p.id..' @ '..p.version..(p.active and ' *' or ''),26,yy,390,function()pkg_selection=p.id;pkg_remove_review=nil end,true)
    end
    local usable=not s.workspace.locked and not s.workspace.closed and not s.dirty
    text('PACKAGE MANAGER',462,128,colors.cyan,large)
    text('Local source bundles only. No automatic execution or permission grants.',462,162,colors.dim,small)
    button('Review clipboard',462,190,153,function()
        pkg_raw=love.system.getClipboardText();pkg_review,pkg_remove_review=nil,nil
        local p,why=workspace.package_plan(pkg_raw);if p then pkg_review=p;status='Review package before installing' else pkg_raw=nil;status=tostring(why)end
    end,usable)
    button('Install / upgrade',625,190,151,function()
        if not pkg_review then return end;local p=pkg_review;local ok,why=workspace.package_install(pkg_raw,p.revision)
        if report(ok,why,'Installed '..p.id..' @ '..p.version..' (inactive)')then
            pkg_selection=p.id;refresh_packages();if s.id==p.key then choose(p.key) end
        else refresh_packages()end
    end,usable and pkg_review~=nil)
    button('Copy bundle',786,190,115,function()local raw,why=workspace.package_export(pkg_selection);if raw then love.system.setClipboardText(raw);status='Copied package bundle' else status=tostring(why)end end,chosen~=nil)
    button('Open source',911,190,115,function()if chosen and not s.dirty then choose(chosen.key);package_page=false;focus=true end end,chosen~=nil and not s.dirty)
    button(pkg_remove_review and 'Confirm remove' or 'Remove',1036,190,145,function()
        if not chosen then return end
        if pkg_remove_review~=chosen.id then pkg_remove_review=chosen.id;pkg_review,pkg_raw=nil,nil;status='Confirm removal of '..chosen.id;return end
        local ok,why=workspace.package_remove(chosen.id,pkg_revision)
        if report(ok,why,'Removed '..chosen.id)and s.id==chosen.key then studio.clear();resetview()end
        refresh_packages()
    end,usable and chosen~=nil and not chosen.active)
    local p=pkg_review or chosen
    if not p then text('Build a .sspkg with tools/sssl_pkg.lua; copy its contents and review.',462,240,colors.dim,small);return end
    text((pkg_review and 'IMPORT REVIEW: ' or 'INSTALLED: ')..p.id..' @ '..p.version,462,240,colors.cyan,large)
    if p.previous then text('Upgrade from '..p.previous,462,274,colors.amber,small)end
    local deps={};for _,d in ipairs(p.dependencies)do deps[#deps+1]=d.id..'@'..d.version end
    local grants={};for _,v in ipairs(p.permissions)do grants[#grants+1]=v.direction..':'..v.partition end
    clip(462,302,786,104);text('Dependencies: '..(#deps>0 and table.concat(deps,', ') or 'none'),462,302,colors.fg,small)
    text('Requested permissions: '..(#grants>0 and table.concat(grants,', ') or 'none'),462,328,colors.amber,small)
    text('Permissions are NOT granted by installation.',462,354,colors.green,small)
    text('Source preview (open saved source for full review):',462,380,colors.dim,small);unclip()
    clip(462,410,786,315);local n=0;for line in (p.source..'\n'):gmatch('([^\n]*)\n')do n=n+1;if n>14 then break end;text(n..'  '..line,462,412+(n-1)*21,colors.fg,mono)end;unclip()
end
function love.draw()
    local sw,sh=g.getDimensions();g.clear(colors.bg[1],colors.bg[2],colors.bg[3],1);g.push();g.scale(sw/W0,sh/H0);buttons={}
    text('SSSL / DEVELOPER STUDIO',15,11,colors.cyan,large);text('1.0.3  |  STABLE PREVIEW',446,17,colors.dim,small)
    if not studio then text(load_error or 'Workspace unavailable',15,90,colors.red);g.pop();return end
    local s=snap();local editable=s.editor and not s.managed and not s.active and not s.workspace.locked;local usable=not s.workspace.locked and not s.workspace.closed
    button(resource_page and 'Editor' or 'Resources',1196,49,70,function()resource_page=not resource_page;package_page=false;focus=not resource_page end,true)
    button(package_page and 'Editor' or 'Packages',1090,84,115,function()package_page=not package_page;resource_page=false;focus=not package_page;if package_page then refresh_packages()end end,true)
    if package_page then draw_packages(s);clip(12,760,1255,35);text(status,15,769,colors.fg,small);unclip();g.pop();return end
    if resource_page then
        draw_resources(s);clip(12,760,1255,35);text(status,15,769,s.workspace.locked and colors.red or colors.fg,small);unclip();g.pop();return
    end
    button('New',15,49,62,function()newprogram()end,usable)
    button('Import text',83,49,100,function()newprogram(love.system.getClipboardText())end,usable)
    button('Export text',189,49,99,function()love.system.setClipboardText(snap().editor.source);status='Copied source to clipboard'end,s.editor~=nil)
    button('Save',294,49,62,function()action('save','Source saved')end,editable)
    button('Discard',362,49,72,function()local ok,why=studio.discard();if report(ok,why,'Draft discarded')then resetview()end end,editable)
    button('Undo',440,49,62,function()edit('undo')end,editable and s.editor.can_undo)
    button('Redo',508,49,62,function()edit('redo')end,editable and s.editor.can_redo)
    button('Compile',576,49,79,do_compile,s.editor~=nil)
    button('Activate',661,49,80,function()action('activate','Activated (no transfer grants)',{})end,usable and not s.active and s.compiled and not s.dirty)
    button('Run',747,49,57,function()action('run','MANUAL event queued')end,usable and s.active and not s.workspace.runtime.paused)
    button('Pause',810,49,64,function()action('pause','Supervisor paused')end,usable and s.active and not s.workspace.runtime.paused)
    button('Step',880,49,58,function()pending_step=true end,usable and s.active and s.workspace.runtime.paused)
    button('Resume',944,49,75,function()action('resume','Supervisor resumed')end,usable and s.workspace.runtime.paused)
    button('Stop',1025,49,56,function()action('stop','Pending jobs cancelled')end,usable and s.active)
    button('Deactivate',1087,49,103,function()action('deactivate','Program deactivated')end,usable and s.active)
    text('No native game access. Managed package source is read-only.',15,88,colors.dim,small)
    rect(colors.panel,14,Y,212,EH,6);text('WORKSPACE',26,Y+8,colors.cyan,small)
    local entries=workspace.list();for i=libtop,math.min(#entries,libtop+12)do local p=entries[i];local yy=Y+34+(i-libtop)*29;button((p.active and '* ' or '')..p.id,22,yy,196,function()choose(p.id)end,true)end
    draw_editor(s);draw_inspector(s)
    rect(colors.panel,14,556,1252,200,6);text('CONSOLE',26,565,colors.cyan,small)
    clip(22,588,1234,160)
    if diagnostic then text(diagnostic.message or 'Compile failed',26,591,colors.red,small)else
        local logs=s.runtime and s.runtime.logs or {};for i=math.max(1,#logs-7),#logs do local l=logs[i];text('['..l.level..'] '..(l.line and 'L'..l.line..' ' or '')..l.message,26,590+(i-math.max(1,#logs-7))*19,l.level=='ERROR' and colors.red or colors.green,small)end
        if #logs==0 then text('No runtime messages.',26,591,colors.dim,small)end
    end
    unclip();clip(12,760,1255,35);text(status,15,769,s.workspace.locked and colors.red or colors.fg,small);unclip();g.pop()
end
local function cursor_at(row,px)
    local s=row.text;local stops={0}
    for j=1,#s do local b=s:byte(j+1);if not b or b<128 or b>=192 then stops[#stops+1]=j end end
    local a,b=1,#stops
    local function width(j)return mono:getWidth(printable(s:sub(1,stops[j])))end
    while a<b do local m=math.floor((a+b)/2);if width(m)<px then a=m+1 else b=m end end
    if a>1 and math.abs(width(a-1)-px)<math.abs(width(a)-px) then a=a-1 end
    return row.offset+stops[a]
end
function love.mousepressed(x,y,b)
    if b~=1 or not studio then return end
    local sw,sh=g.getDimensions();x=x*W0/sw;y=y*H0/sh
    for _,v in ipairs(buttons)do if x>=v.x and x<v.x+v.w and y>=v.y and y<v.y+v.h then v.fn();return end end
    if resource_page or package_page then return end
    local s=snap();if not s.editor then return end
    if x>=X and x<X+EW and y>=Y+33 and y<Y+EH then
        local i=top+math.floor((y-Y-33)/LH);local row=s.lines[i];if not row then return end
        if x<X+20 then
            local t={};local found=false;for _,ln in ipairs(s.breakpoints)do if ln==i then found=true else t[#t+1]=ln end end;if not found then t[#t+1]=i end;table.sort(t);local ok,why=studio.breakpoints(t);report(ok,why,'Breakpoints updated');return
        end
        local n=cursor_at(row,math.max(0,x-X-61+left));local anchor=love.keyboard.isDown('lshift','rshift') and s.editor.anchor or n;studio.select(anchor,n);focus=true;ensure_caret()
    end
end
function love.wheelmoved(x,y)
    if not studio or resource_page or package_page then return end;local mx,my=love.mouse.getPosition();local sw,sh=g.getDimensions();mx=mx*W0/sw;my=my*H0/sh
    local s=snap();if mx<X and my>=Y and my<Y+EH then local entries=workspace.list();libtop=math.max(1,math.min(math.max(1,#entries-12),libtop-y))
    elseif s.lines then top=math.max(1,math.min(math.max(1,#s.lines-18),top-y));left=math.max(0,left+x*25)end
end
function love.textinput(t)if studio and not resource_page and not package_page and focus and snap().editor then edit('insert',t)end end
function love.keypressed(k)
    if resource_page or package_page then if k=='escape' then resource_page=false;package_page=false;focus=true end;return end
    if not studio or not snap().editor then return end
    local ctrl=love.keyboard.isDown('lctrl','rctrl','lgui','rgui');local shift=love.keyboard.isDown('lshift','rshift');local s=snap();local e=s.editor
    if ctrl then
        if k=='s' then action('save','Source saved')elseif k=='z' then edit(shift and 'redo' or 'undo')elseif k=='y' then edit('redo')
        elseif k=='a' then studio.select(0,#e.source)
        elseif k=='c' or k=='x' then local a,b=math.min(e.anchor,e.caret),math.max(e.anchor,e.caret);if a~=b then love.system.setClipboardText(e.source:sub(a+1,b));if k=='x' then edit('insert','')end end
        elseif k=='v' then edit('insert',love.system.getClipboardText())end;return
    end
    if k=='f5' then do_compile();return end
    if k=='left' or k=='right' then studio.move(k,shift);ensure_caret()
    elseif k=='backspace' then edit('backspace')elseif k=='delete' then edit('delete')elseif k=='return' or k=='kpenter' then edit('insert','\n')elseif k=='tab' then edit('insert','    ')
    elseif k=='up' or k=='down' or k=='home' or k=='end' then
        local ln=1;for i=#s.lines,1,-1 do if e.caret>=s.lines[i].offset then ln=i;break end end
        local r=s.lines[ln];local n
        if k=='home' then n=r.offset elseif k=='end' then n=r.offset+#r.text else local dst=s.lines[ln+(k=='up' and -1 or 1)];if dst then n=cursor_at(dst,mono:getWidth(printable(r.text:sub(1,e.caret-r.offset))))end end
        if n then studio.select(shift and e.anchor or n,n);ensure_caret()end
    end
end
function love.quit()if workspace then workspace.close()end end
