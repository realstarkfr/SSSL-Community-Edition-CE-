'use strict';
const assert=require('node:assert/strict');const fs=require('node:fs');const path=require('node:path');const Module=require('node:module');
const base=path.resolve(__dirname,'..'), ext=path.join(base,'vscode');const {invoke}=require(path.join(ext,'bridge.js'));const lua=process.argv[2];
let checks=0;const eq=(a,b)=>{assert.deepEqual(a,b);checks++;};const ok=a=>{assert.ok(a);checks++;};
const program=fs.readFileSync(path.join(base,'examples','standard_library.sssl'),'utf8');
const source=b=>`PROGRAM QA\nWHEN MANUAL\n${b}\nEND`;
(async()=>{
 eq(fs.readFileSync(path.join(base,'src','sssl.lua'),'utf8'),fs.readFileSync(path.join(ext,'src','sssl.lua'),'utf8'));
 eq(fs.readFileSync(path.join(base,'tools','sssl_cli.lua'),'utf8'),fs.readFileSync(path.join(ext,'tools','sssl_cli.lua'),'utf8'));
 const meta=require(path.join(ext,'language-data.json'));eq(meta.library.length,24);
 const pkg=require(path.join(ext,'package.json'));eq(pkg.contributes.languages[0].extensions,['.sssl']);
 for(const item of [...pkg.contributes.grammars,...pkg.contributes.snippets])ok(fs.existsSync(path.join(ext,item.path)));
 for(const r of Object.values(require(path.join(ext,'language-configuration.json')).indentationRules))ok(new RegExp(r));
 let r=await invoke(lua,'check','');eq(r.code,0);ok(/^RUNTIME .+ \| Lua 5\.[1-5]$/m.test(r.text));ok(/^INFO line 3: 42(?:\.0+)?$/m.test(r.text));ok(/^DONE line \d+: handler complete$/m.test(r.text));
 r=await invoke(lua,'compile',program);eq(r.code,0);ok(r.text.includes('SSSL 1.0.0'));
 r=await invoke(lua,'run',program);eq(r.code,0);ok(r.text.includes('Hello, DATAVERSE'));ok(r.text.includes('DONE'));
 r=await invoke(lua,'listing',program);eq(r.code,0);ok(r.text.includes('BUILTIN'));ok(r.text.includes('TRANSFER.SAFE_QUANTITY'));
 r=await invoke(lua,'compile',source('PRINT MATH.MIN(1)'));eq(r.code,1);ok(r.text.startsWith('ERROR line 3:'));
 r=await invoke(lua,'run',source('PRINT MATH.SQRT(-1)'));eq(r.code,1);ok(r.text.includes('negative square root'));
 r=await invoke(lua,'run',source('DOWNLOAD JOKER 1'));eq(r.code,1);ok(r.text.includes('permission denied'));
 r=await invoke(lua,'run',source('PRINT MONEY'));eq(r.code,1);ok(r.text.includes('game state unavailable'));
 r=await invoke(lua,'compile',source('PRINT OS.EXECUTE("whoami")'));eq(r.code,1);ok(r.text.includes('unknown library function'));
 r=await invoke(lua,'compile','x'.repeat(16385));eq(r.code,1);ok(r.text.includes('source limit'));
 r=await invoke('lua','compile',program);eq(r.infrastructure,true);r=await invoke(lua,'bogus',program);eq(r.infrastructure,true);
 // Extension host API mock, real compiler subprocess. No GUI/runtime claim.
 const commands={}, callbacks={}, reports=new Map(), lines=[], warnings=[];let completion,hover,selection=[],info=[],confirm=false,settings={luaExecutable:lua,diagnosticsOnEdit:true};
 const d={languageId:'sssl',version:1,isClosed:false,uri:{toString:()=> 'file:///test.sssl'},getText:(r)=>r?d.source.split('\n')[r.start.line].slice(r.start.character,r.end.character):d.source,getWordRangeAtPosition(pos,re){const text=this.lineAt(pos.line).text;const m=[...text.matchAll(new RegExp(re.source,'g'))].find(x=>pos.character>=x.index&&pos.character<=x.index+x[0].length);return m?{start:{line:pos.line,character:m.index},end:{line:pos.line,character:m.index+m[0].length}}:undefined;},source:program,get lineCount(){return this.source.split('\n').length;},lineAt(i){return {text:this.source.split('\n')[i],range:{line:i}};}};
 const disposable=()=>({dispose(){}});const vscode={
  languages:{createDiagnosticCollection:()=>({set:(u,v)=>reports.set(u.toString(),v),delete:u=>reports.delete(u.toString()),dispose(){}}),registerCompletionItemProvider:(s,p)=>{completion=p;return disposable();},registerHoverProvider:(s,p)=>{hover=p;return disposable();}},
  window:{activeTextEditor:{document:d},createOutputChannel:()=>({appendLine:s=>lines.push(s),show(){},dispose(){}}),showWarningMessage:(s,...a)=>{warnings.push(s);return confirm&&a.includes('Use executable')?'Use executable':undefined;},showInformationMessage:async(s)=>{info.push(s);return 'Run offline';},showOpenDialog:async()=>selection},
  workspace:{isTrusted:true,textDocuments:[d],getConfiguration:()=>({get:(k,v)=>settings[k]??v,update:async(k,v,target)=>{eq(target,1);settings[k]=v;}}),onDidOpenTextDocument:f=>(callbacks.open=f,disposable()),onDidChangeTextDocument:f=>(callbacks.change=f,disposable()),onDidCloseTextDocument:f=>(callbacks.close=f,disposable()),onDidChangeConfiguration:f=>(callbacks.config=f,disposable()),onDidGrantWorkspaceTrust:f=>(callbacks.trust=f,disposable())},
  ConfigurationTarget:{Global:1},MarkdownString:class{constructor(){this.value='';}appendCodeblock(s){this.value+=s;}appendText(s){this.value+=s;}},Hover:class{constructor(contents,range){Object.assign(this,{contents,range});}},commands:{registerCommand:(k,f)=>(commands[k]=f,disposable())}, Diagnostic:class {constructor(range,message,severity){Object.assign(this,{range,message,severity});}},DiagnosticSeverity:{Error:0},Range:class{constructor(...a){this.a=a;}},CompletionItem:class{constructor(label,kind){Object.assign(this,{label,kind});}},CompletionItemKind:{Keyword:1,Function:2},SnippetString:class{constructor(value){this.value=value;}}
 };
 const old=Module._load;Module._load=function(n,...args){return n==='vscode'?vscode:old.call(this,n,...args);};let extension;try{extension=require(path.join(ext,'extension.js'));}finally{Module._load=old;}
 const ctx={subscriptions:[]};extension.activate(ctx);eq(Object.keys(commands).length,5);
 d.source=source('PRINT MATH.A');d.version++;let items=completion.provideCompletionItems(d,{line:2,character:12});ok(items.some(i=>i.label==='MATH.ABS'));ok(items.some(i=>i.insertText?.value==='MATH.ABS(${1:arg1})'));
 d.source=source('PRINT math.abs(-2)');
 let h=hover.provideHover(d,{line:2,character:9});ok(h.contents.value.includes('MATH.ABS(arg1)'));ok(h.contents.value.includes('Absolute value'));
 d.source=source('PRINT "MATH.ABS"');eq(hover.provideHover(d,{line:2,character:10}),undefined);
 d.source=source('# MATH.ABS');eq(hover.provideHover(d,{line:2,character:5}),undefined);
 d.source=source('PRINT MATH.ABS');items=completion.provideCompletionItems(d,{line:2,character:12});eq(items.find(i=>i.label==='MATH.ABS').range.a,[2,6,2,14]);
 await commands['sssl.checkToolchain']();ok(info.some(s=>s.includes('passed the toolchain check')));ok(lines.some(s=>s.includes('TOOLCHAIN CHECK')));ok(lines.some(s=>s.startsWith('RUNTIME ')));ok(info.some(s=>/Lua 5\.[1-5]/.test(s)));
 selection=[{fsPath:lua}];confirm=true;settings.luaExecutable='';await commands['sssl.configureLua']();eq(settings.luaExecutable,lua);ok(info.some(s=>s.includes('configured and verified')));
 selection=[{fsPath:path.join(base,'not-a-real-executable')}];await commands['sssl.configureLua']();eq(settings.luaExecutable,lua);ok(warnings.some(s=>s.includes('Settings were not changed')));
 selection=[];await commands['sssl.configureLua']();eq(settings.luaExecutable,lua);
 selection=[{fsPath:lua}];confirm=false;await commands['sssl.configureLua']();eq(settings.luaExecutable,lua);
 vscode.workspace.isTrusted=false;await commands['sssl.configureLua']();await commands['sssl.checkToolchain']();ok(warnings.some(s=>s.includes('configuration requires a trusted workspace')));vscode.workspace.isTrusted=true;
 d.source=source('PRINT "MATH.A');eq(completion.provideCompletionItems(d,{line:2,character:13}),[]);
 d.source=source('PRINT MATH.MIN(1)');d.version++;callbacks.change({document:d});await new Promise(r=>setTimeout(r,1000));ok(reports.get(d.uri.toString())?.[0]?.message.includes('wrong argument count'));
 d.source=program;d.version++;await commands['sssl.compile']();ok(lines.some(s=>s.includes('OK STANDARDLIBRARY')));eq(reports.has(d.uri.toString()),false);
 await commands['sssl.run']();ok(lines.some(s=>s.includes('Hello, DATAVERSE')));
 await commands['sssl.listing']();ok(lines.some(s=>s.includes('BUILTIN')));
 vscode.workspace.isTrusted=false;await commands['sssl.compile']();ok(warnings.some(s=>s.includes('trusted workspace')));
 vscode.workspace.isTrusted=true;settings.luaExecutable='';await commands['sssl.compile']();ok(warnings.some(s=>s.includes('absolute path')));
 callbacks.close(d);for(const x of ctx.subscriptions)x.dispose();console.log(`PASS TOOLCHAIN: ${checks} checks (real Lua CLI subprocess, mocked VS Code extension APIs)`);
})().catch(e=>{console.error(e);process.exitCode=1;});
