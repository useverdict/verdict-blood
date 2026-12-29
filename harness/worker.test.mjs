import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { mkdtemp, writeFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const v = id => ({kind:'identity', entityType:'Document', id});
test('executes and decodes SQLite plans with telemetry', async () => {
  const dir = await mkdtemp(join(tmpdir(), 'blood-mock-'));
  try {
    const mock = join(dir, 'compiler.mjs');
    await writeFile(mock, `#!/usr/bin/env node
import {createInterface} from 'node:readline';
for await (const line of createInterface({input:process.stdin})) {
 const r=JSON.parse(line); let x={id:r.id,ok:true};
 if(r.op==='compile') { const k=r.operation.kind; Object.assign(x, k==='authorize'?{sql:'SELECT EXISTS(SELECT 1 FROM docs WHERE id = ?1) AS allowed',params:[{kind:'text',value:'a'}],resultKind:'boolean'}:k==='query'?{sql:'SELECT id AS v0 FROM docs',params:[],resultKind:'tuples',resultTypes:['Document']}:k==='integers'?{sql:'SELECT -1 AS v0 UNION ALL SELECT -10',params:[],resultKind:'tuples',resultTypes:['int']} : k==='sql.exists'?{sql:'c.id IN (SELECT id FROM docs)',params:[],resultKind:'predicate',resultTypes:['Document']}:{sql:'SELECT id AS v0 FROM docs',params:[],resultKind:'values',resultTypes:['Document']}); }
 if(r.operation?.kind==='prove') {
   const yes=r.operation.predicate==='p';
   const steps=yes?[{predicate:'p',terms:[{kind:'int',value:'9223372036854775807'}]}]:[];
   Object.assign(x,{sql:"SELECT "+Number(yes)+" AS value, '"+JSON.stringify(steps)+"' AS steps",params:[],resultKind:'proof'});
 }
 console.log(JSON.stringify(x));
}`, {mode:0o755});
    const kinds=['authorize','enumerate','filter','query','sql.exists','sql.enumerate','integers'];
    const operations=kinds.map(kind=>({id:kind,kind,candidates:[v('b'),v('a'),v('b')],candidateDomain:[{...v('a'),entityType:'User'},v('a'),v('z')],resourceType:'Document',args:[{free:'x',typeName:'Document'}]}));
    const fact={predicate:'p',terms:[{kind:'int',value:'9223372036854775807'}]};
    operations.push({id:'yes',kind:'prove',...fact},{id:'no',kind:'prove',predicate:'q',terms:fact.terms});
    const bundle={seed:'s',renderedPolicyVd:'',declarations:{predicates:[]},groundFacts:[],physicalTables:[{tableName:'docs',columns:[{name:'id',sqlType:'text',nullable:false}],indexes:[{name:'idx_docs',method:'btree',columns:['id']}],rows:[{id:v('b')},{id:v('a')}]}],requests:[{id:'r',runtimeBindings:{},contextFacts:[],operations}]};
    const env={...process.env}; delete env.NODE_TEST_CONTEXT;
    const child=spawn(process.execPath,['harness/worker.mjs','--stdio','--dialect','sqlite','--compiler',mock],{env});
    let out='',err=''; child.stdout.on('data',x=>out+=x); child.stderr.on('data',x=>err+=x);
    child.stdin.end(JSON.stringify({id:'x',bundle})+'\n');
    const code=await new Promise(resolve=>child.on('close',resolve));
    assert.equal(code,0,err); assert.ok(out, `empty stdout; stderr: ${err}`); const response=JSON.parse(out); assert.equal(response.ok,true,JSON.stringify(response));
    const ops=response.requests[0].operations;
    assert.deepEqual(ops.slice(0,-2).map(x=>x.result),[{kind:'boolean',value:true},{kind:'values',values:[v('a'),v('b')]},{kind:'values',values:[v('b'),v('a'),v('b')]},{kind:'tuples',tuples:[[v('a')],[v('b')]]},{kind:'values',values:[v('a')]},{kind:'values',values:[v('a'),v('b')]},{kind:'tuples',tuples:[[{kind:'int',value:'-10'}],[{kind:'int',value:'-1'}]]}]);
    assert.deepEqual(ops.slice(-2).map(x=>x.result),[
      {kind:'proof',value:true,steps:[fact]},
      {kind:'proof',value:false,steps:[]}
    ]);
    for(const x of ops) { assert.equal(x.telemetry.sql.length,1); assert.ok(x.telemetry.explain.length); assert.equal(typeof x.telemetry.explain[0].detail,'string'); }
  } finally { await rm(dir,{recursive:true,force:true}); }
});
