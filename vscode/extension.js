'use strict';
const vscode = require('vscode');
const {invoke} = require('./bridge');
const data = require('./language-data.json');
function activate(context) {
  const diagnostics=vscode.languages.createDiagnosticCollection('sssl');
  const output=vscode.window.createOutputChannel('SSSL');
  const timers=new Map(), pending=new Map();let running=false, disposed=false;
  const cfg=()=>vscode.workspace.getConfiguration('sssl');
  const executable=()=>cfg().get('luaExecutable','');
  const eligible=d=>d&&d.languageId==='sssl';
  function setDiagnostic(doc,result) {
    if (result.code===0 || result.infrastructure) {diagnostics.delete(doc.uri);return;}
    const error=result.text.split(/\r?\n/).find(l=>l.startsWith('ERROR'))||'ERROR compiler rejected source';
    const match=error.match(/^ERROR line (\d+):\s*(.*)$/);
    const i=Math.max(0,Math.min(doc.lineCount-1,match?Number(match[1])-1:0));
    const d=new vscode.Diagnostic(doc.lineAt(i).range,match?match[2]:error,vscode.DiagnosticSeverity.Error);d.source='SSSL';diagnostics.set(doc.uri,[d]);
  }
  async function drain() {
    if(running||disposed)return;running=true;
    try {while(pending.size&&!disposed){
      const [key,job]=pending.entries().next().value;pending.delete(key);
      const {doc,version}=job;
      if(!eligible(doc)||doc.isClosed||!vscode.workspace.isTrusted||!executable()||!cfg().get('diagnosticsOnEdit',true)||doc.version!==version)continue;
      const exe=executable(), result=await invoke(exe,'compile',doc.getText());
      if(!disposed&&!doc.isClosed&&doc.version===version&&vscode.workspace.isTrusted&&exe===executable()&&cfg().get('diagnosticsOnEdit',true))setDiagnostic(doc,result);
    }} finally {running=false;}
  }
  function cancel(doc){const k=doc.uri.toString();clearTimeout(timers.get(k));timers.delete(k);pending.delete(k);diagnostics.delete(doc.uri);}
  function schedule(doc) {
    if(!eligible(doc))return;cancel(doc);
    if(!vscode.workspace.isTrusted||!executable()||!cfg().get('diagnosticsOnEdit',true))return;
    const k=doc.uri.toString();if(timers.size>=16)return;
    timers.set(k,setTimeout(()=>{timers.delete(k);if(pending.size<16){pending.set(k,{doc,version:doc.version});void drain();}},450));
  }
  const selector={language:'sssl'};
  const words=[...data.keywords,...data.events,...data.partitions,...data.paths,'TRUE','FALSE'];
  const libraryByName=new Map(data.library.map(f=>[f.name,f]));
  function codePrefix(line){
    let quoted=false;
    for(let i=0;i<line.length;i++){
      if(quoted&&line[i]==='\\'){i++;continue;}
      if(line[i]==='"')quoted=!quoted;
      else if(!quoted&&line[i]==='#')return false;
    }
    return !quoted;
  }
  const hover=vscode.languages.registerHoverProvider(selector,{provideHover(doc,pos){
    const range=doc.getWordRangeAtPosition(pos,/[A-Za-z_][A-Za-z_0-9]*(?:\.[A-Za-z_][A-Za-z_0-9]*)*/);
    if(!range||!codePrefix(doc.lineAt(pos.line).text.slice(0,range.start.character)))return;
    const f=libraryByName.get(doc.getText(range).toUpperCase());
    if(!f)return;
    const signature=f.name+'('+Array.from({length:f.arity},(_,i)=>'arg'+(i+1)).join(', ')+')';
    const md=new vscode.MarkdownString();md.appendCodeblock(signature,'sssl');md.appendText(f.description);
    return new vscode.Hover(md,range);
  }});
  const completions=vscode.languages.registerCompletionItemProvider(selector,{provideCompletionItems(doc,pos){
    const prefix=doc.lineAt(pos.line).text.slice(0,pos.character);
    // Do not complete inside strings or comments. Account for escaped quotes.
    if(!codePrefix(prefix))return [];
    const partial=prefix.match(/[A-Za-z_][A-Za-z_0-9.]*$/)?.[0]||'';
    const tail=partial?(doc.lineAt(pos.line).text.slice(pos.character).match(/^[A-Za-z_0-9.]*/)?.[0]||''):'';
    const range=new vscode.Range(pos.line,pos.character-partial.length,pos.line,pos.character+tail.length);
    const list=[];
    for(const word of words){if(!word.startsWith(partial.toUpperCase()))continue;const item=new vscode.CompletionItem(word,vscode.CompletionItemKind.Keyword);item.range=range;list.push(item);}
    for(const f of data.library){if(!f.name.startsWith(partial.toUpperCase()))continue;const item=new vscode.CompletionItem(f.name,vscode.CompletionItemKind.Function);item.detail=f.description;item.range=range;item.insertText=new vscode.SnippetString(f.name+'('+Array.from({length:f.arity},(_,i)=>'${'+(i+1)+':arg'+(i+1)+'}').join(', ')+')');list.push(item);}
    return list;
  }},'.');
  let manualBusy=false;
  async function command(mode){
    const doc=vscode.window.activeTextEditor?.document;
    if(!eligible(doc)){vscode.window.showWarningMessage('Open an SSSL (.sssl) file first.');return;}
    if(!vscode.workspace.isTrusted){vscode.window.showWarningMessage('SSSL execution requires a trusted workspace.');return;}
    if(!executable()){vscode.window.showWarningMessage('Set sssl.luaExecutable to the absolute path of a trusted Lua executable, or run SSSL: Configure Lua Executable.');return;}
    if(manualBusy){vscode.window.showWarningMessage('An SSSL developer command is already running.');return;}
    if(mode==='run'&&await vscode.window.showInformationMessage('Run the MANUAL handler offline? No Balatro game access is available.','Run offline')!=='Run offline')return;
    if(manualBusy||disposed||!vscode.workspace.isTrusted)return;manualBusy=true;
    try{const version=doc.version,exe=executable(),r=await invoke(exe,mode,doc.getText());if(disposed)return;
      output.appendLine(`--- ${mode.toUpperCase()} | ${doc.uri.toString()} | revision ${version} ---`);output.appendLine(r.text);output.show(true);
      if(mode==='compile'&&!doc.isClosed&&doc.version===version&&exe===executable())setDiagnostic(doc,r);
      if(r.infrastructure)vscode.window.showWarningMessage('SSSL tool failed; see the SSSL output channel.');
    }finally{manualBusy=false;}
  }
  const runtimeName=r=>r.text.match(/^RUNTIME ([^\r\n]+)$/m)?.[1];
  const probePassed=r=>r.code===0&&!!runtimeName(r)&&/^OK TOOLCHAINCHECK \|/m.test(r.text)&&/^INFO line 3: 42(?:\.0+)?$/m.test(r.text)&&/^DONE line \d+: handler complete$/m.test(r.text);
  async function checkToolchain(){
    if(!vscode.workspace.isTrusted){vscode.window.showWarningMessage('SSSL toolchain check requires a trusted workspace.');return;}
    if(!executable()){vscode.window.showWarningMessage('No Lua executable configured. Run SSSL: Configure Lua Executable.');return;}
    if(manualBusy||disposed)return;
    manualBusy=true;
    try{
      const exe=executable(),r=await invoke(exe,'check','');
      if(disposed)return;
      output.appendLine('--- TOOLCHAIN CHECK (offline) ---');output.appendLine('Executable: '+exe);output.appendLine(r.text);output.show(true);
      if(exe!==executable())return;
      if(probePassed(r))vscode.window.showInformationMessage('SSSL compiler and offline runtime passed the toolchain check: '+runtimeName(r));
      else vscode.window.showWarningMessage('SSSL toolchain check failed. See Output > SSSL.');
    }finally{manualBusy=false;}
  }
  async function configureLua(){
    if(!vscode.workspace.isTrusted){vscode.window.showWarningMessage('SSSL configuration requires a trusted workspace.');return;}
    const selection=await vscode.window.showOpenDialog({canSelectFiles:true,canSelectFolders:false,canSelectMany:false,openLabel:'Select trusted standalone Lua executable'});
    if(!selection?.length||disposed||!vscode.workspace.isTrusted)return;
    const exe=selection[0].fsPath;
    if(await vscode.window.showWarningMessage('SSSL will execute this program as trusted code: '+exe,'Use executable')!=='Use executable')return;
    if(disposed||!vscode.workspace.isTrusted||manualBusy)return;
    manualBusy=true;
    try{
      const r=await invoke(exe,'check','');
      if(disposed||!vscode.workspace.isTrusted)return;
      if(!probePassed(r)){
        output.appendLine('--- LUA CONFIGURATION CHECK ---');output.appendLine(r.text);output.show(true);
        vscode.window.showWarningMessage('Selected executable failed the SSSL runtime check. Settings were not changed.');return;
      }
      await cfg().update('luaExecutable',exe,vscode.ConfigurationTarget.Global);
      if(!disposed)vscode.window.showInformationMessage('SSSL Lua executable configured and verified offline: '+runtimeName(r));
    }catch(e){if(!disposed)vscode.window.showWarningMessage('Could not save SSSL settings: '+e.message);}
    finally{manualBusy=false;}
  }
  context.subscriptions.push(diagnostics,output,completions,hover,
    vscode.commands.registerCommand('sssl.configureLua',configureLua),
    vscode.commands.registerCommand('sssl.checkToolchain',checkToolchain),
    vscode.commands.registerCommand('sssl.compile',()=>command('compile')),
    vscode.commands.registerCommand('sssl.run',()=>command('run')),
    vscode.commands.registerCommand('sssl.listing',()=>command('listing')),
    vscode.workspace.onDidOpenTextDocument(schedule),vscode.workspace.onDidChangeTextDocument(e=>schedule(e.document)),vscode.workspace.onDidCloseTextDocument(cancel),
    vscode.workspace.onDidChangeConfiguration(e=>{if(e.affectsConfiguration('sssl'))for(const doc of vscode.workspace.textDocuments)schedule(doc);}),
    vscode.workspace.onDidGrantWorkspaceTrust(()=>{for(const doc of vscode.workspace.textDocuments)schedule(doc);}),
    {dispose(){disposed=true;for(const t of timers.values())clearTimeout(t);timers.clear();pending.clear();}});
  for(const doc of vscode.workspace.textDocuments)schedule(doc);
}
module.exports={activate};
