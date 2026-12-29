#!/usr/bin/env node
import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';
import { DatabaseSync } from 'node:sqlite';
import pg from 'pg';

const args = process.argv.slice(2);
const opt = (name, fallback) => { const i=args.indexOf(name); return i<0 ? fallback : args[i+1]; };
const negative = args.includes('--negative-stdio');
const dialect = opt('--dialect','pg');
const compiler = opt('--compiler');
if (!compiler || (!negative && (!args.includes('--stdio') || !['pg','sqlite'].includes(dialect)))) throw Error('expected --stdio --dialect pg|sqlite --compiler PATH, or --negative-stdio --compiler PATH');
const child=spawn(compiler,[negative?'--negative-stdio':'--compile-stdio'],{stdio:['pipe','pipe','inherit']});
const lines=createInterface({input:child.stdout})[Symbol.asyncIterator]();
let serial=0;
async function call(request) {
  child.stdin.write(JSON.stringify(request)+'\n');
  const line=await lines.next();
  if(line.done) throw Error('compiler exited unexpectedly');
  const result=JSON.parse(line.value);
  if(result.id!==request.id) throw Error('compiler response ID mismatch');
  if(!result.ok) throw Error(`${result.error?.code}: ${result.error?.message}`);
  return result;
}
const quote = s => '"'+String(s).replaceAll('"','""')+'"';
const tableName = s => String(s).split('.').map(quote).join('.');
const raw = v => v == null ? null : v.kind==='identity'?v.id:v.kind==='timestamptz'?v.iso:v.value;
const bind = p => { let v=p.value; if (dialect==='sqlite') { if(Array.isArray(v)) return JSON.stringify(v); if(p.kind==='bool') return v?1:0; if(p.kind==='int8' || p.kind==='int4') return BigInt(v); } return v; };
const physical = (type, d) => {
  if (d==='sqlite') return /^(integer|bigint|boolean)$/.test(type)?'INTEGER':'TEXT';
  return ({'timestamptz:s':'timestamptz','timestamptz:ms':'timestamptz'})[type] ?? type;
};
const typeFor = t => t==='int'?'bigint':(t==='bool'||t==='boolean')?'boolean':t==='timestamptz'?'timestamptz':'text';
const canonicalTables = b => b.declarations.predicates.filter(p=>p.kind==='fact').map(p=>({tableName:p.name,columns:p.argTypes.map((t,i)=>({name:`c${i}`,sqlType:typeFor(t),nullable:false})),rows:(b.groundFacts??[]).filter(f=>f.predicate===p.name).map(f=>Object.fromEntries(f.terms.map((v,i)=>[`c${i}`,v])))}));
async function database(bundle) {
  let db, client, schema;
  if(dialect==='sqlite') db=new DatabaseSync(':memory:');
  else { client=new pg.Client({connectionString:opt('--postgres-url',process.env.VERDICT_PG_TEST_URL)}); await client.connect(); schema=`fuzz_blood_${process.pid}_${Math.random().toString(36).slice(2,10)}`; await client.query(`CREATE SCHEMA ${quote(schema)}`); await client.query(`SET search_path TO ${quote(schema)}`); }
  const exec=async (sql,params=[])=>{
    if(client) return (await client.query(sql,params)).rows;
    const stmt=db.prepare(sql); stmt.setReadBigInts(true);
    return stmt.all(...params);
  };
  const tables=(bundle.physicalTables?.length ? bundle.physicalTables : canonicalTables(bundle));
  try {
    for(const t of tables) {
      await exec(`CREATE TABLE ${tableName(t.tableName)} (${t.columns.map(c=>`${quote(c.name)} ${physical(c.sqlType,dialect)}${c.nullable?'':' NOT NULL'}`).join(', ')})`);
      for(const idx of t.indexes??[]) await exec(`CREATE INDEX ${quote(idx.name)} ON ${tableName(t.tableName)} (${idx.columns.map(quote).join(', ')})`);
      for(const row of t.rows??[]) {
        const vals=t.columns.map(c=> {let v=raw(row[c.name]); return dialect==='sqlite' && typeof v==='boolean' ? Number(v):v;});
        await exec(`INSERT INTO ${tableName(t.tableName)} VALUES (${vals.map((_,i)=>dialect==='pg'?`$${i+1}`:'?').join(', ')})`,vals);
      }
    }
    return {exec,tables,close:async()=>{if(client){try{await client.query(`DROP SCHEMA ${quote(schema)} CASCADE`);}finally{await client.end();}}else db.close();}};
  } catch(e) { if(client){try{await client.query(`DROP SCHEMA ${quote(schema)} CASCADE`);}finally{await client.end();}} else db.close(); throw e; }
}
const key = x => JSON.stringify(x);
function compareValue(a,b) {
  const kinds=['bool','int','timestamptz','string','identity'];
  if(a.kind!==b.kind) return kinds.indexOf(a.kind)-kinds.indexOf(b.kind);
  if(a.kind==='int'||a.kind==='timestamptz') {
    const x=BigInt(a.epochMicros??a.value), y=BigInt(b.epochMicros??b.value);
    return x<y?-1:x>y?1:0;
  }
  if(a.kind==='bool') return Number(a.value)-Number(b.value);
  return Buffer.compare(Buffer.from(a.entityType??''),Buffer.from(b.entityType??'')) ||
    Buffer.compare(Buffer.from(raw(a)),Buffer.from(raw(b)));
}
function sortedUnique(values) {
  return [...new Map(values.map(v=>[key(v),v])).values()].sort((a,b)=>{
    if(!Array.isArray(a)) return compareValue(a,b);
    for(let i=0;i<a.length;i++) {
      const order=compareValue(a[i],b[i]);
      if(order) return order;
    }
    return 0;
  });
}
function ground(value,type,tag) {
  if(tag != null) type=String(tag);
  if(value == null) throw Error('unexpected null result');
  if(type==='int' || type==='integer' || type==='bigint') return {kind:'int',value:String(value)};
  if(type==='bool' || type==='boolean') return {kind:'bool',value:value===true || value===1 || value===1n || value==='true'};
  if(type==='string' || type==='text') return {kind:'string',value:String(value)};
  if(type==='timestamptz') { const iso=new Date(value).toISOString(); return {kind:'timestamptz',epochMicros:String(BigInt(new Date(value).getTime())*1000n),iso}; }
  if(!type) throw Error('missing result type');
  return {kind:'identity',entityType:type,id:String(value)};
}
function decode(row,i,types,column) {
  const keys=Object.keys(row); const val=row[`t${i}_value`] ?? row[column ?? `v${i}`] ?? row[keys[i]];
  return ground(val,types?.[i],row[`t${i}_tag`]);
}
const valueType = v => v?.kind==='identity'?v.entityType:v?.kind==='bool'?'boolean':v?.kind;
const literal = v => {
  const x=raw(v);
  if(v.kind==='bool') return dialect==='pg'?(x?'TRUE':'FALSE'):(x?'1':'0');
  if(v.kind==='int') { if(!/^-?\d+$/.test(String(x))) throw Error('invalid integer candidate'); return String(x); }
  return "'"+String(x).replaceAll("'","''")+"'";
};
async function execute(db, plan, operation) {
  if(plan.staticResult) return {result:plan.staticResult,telemetry:{sql:[],paramCount:0}};
  if(plan.unsupported) return {result:{kind:'unsupported',reason:plan.reason}};
  let sql=plan.sql; const params=(plan.params??[]).map(bind);
  if(plan.resultKind==='predicate') {
    const pairs=operation.pairs;
    const candidates=pairs??(operation.candidateDomain??[]).filter(v=>!plan.resultTypes?.length || valueType(v)===plan.resultTypes[0]).map(x=>[x]);
    if(!candidates.length) return {result:{kind:'values',values:[]},telemetry:{sql:[],paramCount:0}};
    const cols=pairs?['actor_id','id']:['id'];
    const domain=candidates.map((p,i)=>`SELECT ${p.map((v,j)=>`${literal(v)} AS ${quote(cols[j])}`).join(', ')}`).join(' UNION ALL ');
    sql=`SELECT ${cols.map(c=>`c.${quote(c)}`).join(', ')} FROM (${domain}) AS c WHERE ${sql}`;
  }
  const rows=await db.exec(sql,params);
  const explain=await db.exec((dialect==='pg'?'EXPLAIN (FORMAT JSON) ':'EXPLAIN QUERY PLAN ')+sql,params);
  let result;
  if(plan.resultKind==='boolean') { const v=rows[0] && Object.values(rows[0])[0]; result={kind:'boolean',value:!!v && v!=='f' && v!=='false'}; }
  else if(plan.resultKind==='tuples') { const n=plan.resultTypes?.length ?? operation.args?.filter(a=>'free' in a).length ?? 0; result={kind:'tuples',tuples:sortedUnique(rows.map(r=>Array.from({length:n},(_,i)=>decode(r,i,plan.resultTypes))))}; }
  else if(plan.resultKind==='predicate') {
    const pairs=operation.pairs;
    const types=pairs?[valueType(pairs[0][0]),valueType(pairs[0][1])]:[plan.resultTypes?.[0] ?? valueType((operation.candidateDomain??[])[0])];
    const vals=rows.map(r=>pairs?colsDecode(r,types):ground(r.id,types[0]));
    result=pairs?{kind:'tuples',tuples:sortedUnique(vals)}:{kind:'values',values:sortedUnique(vals)};
  } else {
    let values;
    if(operation.kind==='filter' && rows.length && ('candidate_index' in rows[0])) {
      const selected=new Set(rows.map(r=>Number(r.candidate_index)));
      values=operation.candidates.filter((_,i)=>selected.has(i));
    } else {
      values=sortedUnique(rows.map(r=>decode(r,0,plan.resultTypes,plan.resultColumn)));
      if(operation.kind==='filter') {const allowed=new Set(values.map(key)); values=operation.candidates.filter(v=>allowed.has(key(v)));}
    }
    result={kind:'values',values};
  }
  return {result,telemetry:{sql:[sql],paramCount:params.length,explain:dialect==='pg'?explain[0]['QUERY PLAN']:explain.map(r=>({detail:r.detail}))}};
}
function colsDecode(row,types) {return [ground(row.actor_id,types[0]),ground(row.id,types[1])];}
async function evaluate(bundle) {
  const db=await database(bundle); const sessionId=`s${serial++}`; let loaded=false;
  try {
    await call({id:`${sessionId}:load`,op:'load',sessionId,dialect:dialect==='pg'?'postgres':'sqlite',profile:bundle.renderedPolicyVd?.includes('@profile("general")')?'general':'authorization',policyVd:bundle.renderedPolicyVd,tables:db.tables,contextPredicates:bundle.declarations.predicates.filter(p=>p.acceptContext).map(p=>p.name)}); loaded=true;
    const requests=[];
    for(const request of bundle.requests) {
      const operations=[];
      for(const operation of request.operations) {
        const sqlContext={startParameter:1,outerColumn:'c.id',outerPhysicalType:'text',outerActorColumn:'c.actor_id',outerActorPhysicalType:'text'};
        const plan=await call({id:`${sessionId}:${serial++}`,op:'compile',sessionId,requestId:request.id,runtimeBindings:request.runtimeBindings,contextFacts:request.contextFacts,operation,...(operation.kind.startsWith('sql.')?{sqlContext}:{})});
        operations.push({id:operation.id,...await execute(db,plan,operation)});
      }
      requests.push({id:request.id,operations});
    }
    return requests;
  } finally {try {if(loaded) await call({id:`${sessionId}:unload`,op:'unload',sessionId});} finally {await db.close();}}
}
try {
  for await(const line of createInterface({input:process.stdin,crlfDelay:Infinity})) {
    if(!line.trim()) continue;
    let request;
    try { request=JSON.parse(line); const response=negative?await call(request):{id:request.id,ok:true,requests:await evaluate(request.bundle)}; process.stdout.write(JSON.stringify(response)+'\n'); }
    catch(e) {process.stdout.write(JSON.stringify({id:request?.id??null,ok:false,error:{code:'EVALUATION_ERROR',message:String(e.message??e)}})+'\n');}
  }
} finally {child.stdin.end();}
