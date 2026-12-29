#!/usr/bin/env node
import { existsSync, mkdtempSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';

const root=resolve(dirname(fileURLToPath(import.meta.url)),'..');
function conformanceCli() {
  const relative='verdict-conformance/packages/conformance/dist/cli.js';
  for(let dir=root; dirname(dir)!==dir; dir=dirname(dir)) {
    const candidate=resolve(dir,relative);
    if(existsSync(candidate)) return candidate;
  }
  return resolve(root,'..',relative);
}
const args=process.argv.slice(2), values={suite:'scenarios',dialect:'pg',seeds:'25','conformance-cli':conformanceCli()};
let json=false, skipBuild=false;
for(let i=0;i<args.length;i++) {
  const a=args[i];
  if(a==='--json') json=true;
  else if(a==='--skip-build') skipBuild=true;
  else if(a==='--help') {console.log('Usage: node harness/score.mjs [--suite scenarios|level1|level2|negative] [--dialect pg|sqlite] [--seeds N] [--skip-build] [--postgres-url URL] [--conformance-cli PATH] [--json]');process.exit(0);}
  else if(['--suite','--dialect','--seeds','--postgres-url','--conformance-cli'].includes(a) && args[i+1]) values[a.slice(2)]=args[++i];
  else throw Error(`Unknown or incomplete argument: ${a}`);
}
if(!['scenarios','level1','level2','negative'].includes(values.suite) || !['pg','sqlite'].includes(values.dialect) || !/^[1-9]\d*$/.test(values.seeds)) throw Error('Invalid suite, dialect, or seed count');
const start=performance.now();
if(!skipBuild) {
  const build=spawnSync('blood',['--db','.blood-db','build','--dev','-o','bin/verdict-blood'],{cwd:root,encoding:'utf8'});
  if(build.status!==0) {process.stderr.write(build.stderr||build.stdout||String(build.error)); process.exit(build.status||1);}
}
// The conformance CLI parses shell-style quotes in its worker command.
const q=s=>`'${String(s).replaceAll("'", "'\\''")}'`;
const worker=[process.execPath,resolve(root,'harness/worker.mjs'),values.suite==='negative'?'--negative-stdio':'--stdio',...(values.suite==='negative'?[]:['--dialect',values.dialect]),'--compiler',resolve(root,'bin/verdict-blood'),...(values['postgres-url']?['--postgres-url',values['postgres-url']]:[])].map(q).join(' ');
const cmd=[resolve(values['conformance-cli']),values.suite,'--worker',`blood=${worker}`,'--json'];
if(values.suite!=='negative') cmd.push('--dialect',values.dialect,'--require-telemetry');
if(values.suite!=='scenarios') cmd.push('--seeds',values.seeds);
// SQLite still defers proof compilation.
const manifestDir=values.suite==='scenarios' && values.dialect==='sqlite'?mkdtempSync(resolve(tmpdir(),'blood-score-')):null;
if(manifestDir) {
  const manifest=resolve(manifestDir,'manifest.json');
  writeFileSync(manifest,JSON.stringify({targets:[{target:'blood',dialect:values.dialect,skipped:1}]}));
  cmd.push('--manifest',manifest);
}
const run=spawnSync(process.execPath,cmd,{cwd:root,encoding:'utf8',maxBuffer:32*1024*1024});
if(manifestDir) rmSync(manifestDir,{recursive:true});
if(run.error) throw run.error;
let report;
try {report=JSON.parse(run.stdout);} catch {process.stderr.write(run.stderr||run.stdout||'No conformance report\n');process.exit(run.status||1);}
if(json) console.log(JSON.stringify(report));
else {
  const score=report.scores?.blood??{};
  const issues=report.issues??[]; const counts={};
  for(const issue of issues) {const check=(issue.split(/\s+/)[2]??'unknown').split('/').at(-1); counts[check]=(counts[check]??0)+1;}
  const unsupported=counts.unsupported??score.unsupportedOperations??0;
  console.log(`${values.suite}${values.suite==='negative'?'':` (${values.dialect})`}: ${score.passed??0} passed, ${score.failed??0} failed, ${score.partial??0} partial, ${score.skipped??0} skipped; ${unsupported} unsupported operations`);
  console.log(`Gate issues: ${Object.entries(counts).map(([k,v])=>`${k}=${v}`).join(', ')||'none'}`);
  console.log(`Shape vectors: ${Object.keys(report.vectors??{}).length?JSON.stringify(report.vectors):'none'}`);
  console.log(`Runtime: ${((performance.now()-start)/1000).toFixed(2)}s (conformance ${((report.elapsedMs??0)/1000).toFixed(2)}s)`);
}
process.exitCode=run.status || (report.fatal?1:0);
