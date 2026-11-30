'use strict';
const cp = require('node:child_process');
const path = require('node:path');
const fs = require('node:fs');
const LIMIT = 16384;
const OUTPUT_LIMIT = 1024 * 1024;
// The executable is trusted configuration; SSSL source is always stdin data.
function invoke(executable, mode, source, cli = path.join(__dirname, 'tools', 'sssl_cli.lua')) {
  return new Promise(resolve => {
    const failure = message => ({code:2, text:message, infrastructure:true});
    if (!['compile','run','listing','check'].includes(mode)) return resolve(failure('Unknown SSSL command.'));
    if (typeof source !== 'string' || Buffer.byteLength(source, 'utf8') > LIMIT) return resolve({code:1,text:'ERROR source limit (16384 bytes)'});
    if (typeof executable !== 'string' || !path.isAbsolute(executable)) return resolve(failure('Set an absolute trusted Lua executable path in sssl.luaExecutable.'));
    try { if (!fs.statSync(executable).isFile()) return resolve(failure('Lua executable must be a file.')); } catch { return resolve(failure('Lua executable does not exist.')); }
    const env=Object.fromEntries(Object.entries(process.env).filter(([k])=>!/^LUA_(?:INIT|PATH|CPATH)(?:_|$)/i.test(k)));
    let child;
    try { child = cp.spawn(executable, [cli, mode], {shell:false, windowsHide:true, cwd:__dirname, env, stdio:['pipe','pipe','pipe']}); }
    catch (e) { return resolve(failure(`Unable to start Lua: ${e.message}`)); }
    let settled = false, bytes = 0, chunks = [];
    const finish = result => {if (!settled) { settled=true; clearTimeout(timer); resolve(result); }};
    const abort = message => {try {child.kill();} catch {} finish(failure(message));};
    const timer = setTimeout(() => abort('Lua process exceeded the five-second developer timeout.'), 5000);
    const append = b => {bytes += b.length; if (bytes > OUTPUT_LIMIT) abort('Compiler output limit exceeded.'); else if (!settled) chunks.push(b);};
    child.stdout.on('data',append);child.stderr.on('data',append);
    child.on('error',e=>finish(failure(`Unable to run Lua: ${e.message}`)));
    child.on('close',(code, signal)=>finish({code:code===null?2:code,text:Buffer.concat(chunks).toString('utf8').trimEnd(),infrastructure:code!==0&&code!==1,signal}));
    child.stdin.on('error',()=>{});child.stdin.end(source,'utf8');
  });
}
module.exports = {invoke, LIMIT};
