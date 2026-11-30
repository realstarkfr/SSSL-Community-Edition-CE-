-- Offline trusted driver example. In-memory store here; use love_workspace_store.lua in DATAVERSE.
local S=dofile('src/sssl.lua')
local C=dofile('src/workspace_codec.lua')
local Supervisor=dofile('src/supervisor.lua')
local Workspace=dofile('src/workspace.lua')
local snapshot=C.empty()
local store={load=function()return C.copy(snapshot)end,commit=function(expected,candidate)
    if expected~=snapshot.revision then return 'conflict' end
    snapshot=assert(C.copy(candidate));return 'ok'
end}
local host={read=function()return nil,'offline example' end,transfer=function()return 'blocked','offline example' end}
local w=assert(Workspace(S,C,Supervisor,host,store))
local source='PROGRAM WorkspaceDemo\nWHEN MANUAL\nPRINT 42\nEND'
assert(w.create('demo','Workspace demo',source,0))
local metadata=assert(w.check('demo'));print('Validated '..metadata.name)
assert(w.activate('demo',{},1));assert(w.dispatch('MANUAL',1,'demo')[1].accepted)
for i=1,20 do if w.tick()==0 then break end end
for _,entry in ipairs(w.status().runtime.programs[1].status.logs) do print(entry.level,entry.message) end
assert(w.close())
local reopened=assert(Workspace(S,C,Supervisor,host,store))
assert(reopened.export_source('demo')==source);assert(#reopened.status().runtime.programs==0)
print('Reopened source library with no active jobs or permissions.')
