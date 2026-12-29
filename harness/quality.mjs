import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';
import { randomUUID } from 'node:crypto';
import pg from 'pg';

export function depthAndBytes(samples) {
  const bytes = samples.map(s => Buffer.byteLength(s.sql)).sort((a,b) => a-b);
  const mean = values => values.reduce((sum,n) => sum+n, 0) / values.length;
  const meanSubqueryDepth = mean(samples.map(s => s.maxSubqueryDepth));
  const lookup = id => samples.find(s => s.scenario === 'indexed-memberships' && s.id === id)?.maxSubqueryDepth;
  const query_0 = lookup('query_0');
  const query_1 = lookup('query_1');
  return {
    meanSqlBytes: mean(bytes), p95SqlBytes: bytes[Math.ceil(bytes.length * .95)-1],
    meanSubqueryDepth, query_0, query_1,
    pass: meanSubqueryDepth <= 2.2 && query_0 <= 1 && query_1 <= 1
  };
}

// Keep quoted tokens intact and isolate SELECT scopes before inspecting predicates.
function groups(sql) {
  const stack = [[]];
  const tokens = /--[^\n]*|\/\*[\s\S]*?\*\/|(?:[eE])?'(?:''|\\.|[^'])*'|"(?:[^"]|"")*"|[$?]\d+|::|[\w]+|[^\s]/g;
  for (const token of sql.match(tokens) ?? []) {
    if (token.startsWith('--') || token.startsWith('/*')) continue;
    if (token === '(') {
      const nested = [];
      stack.at(-1).push(nested);
      stack.push(nested);
    } else if (token === ')') stack.pop();
    else stack.at(-1).push(/^\w/.test(token) && !token.includes("'") ? token.toLowerCase() : token);
  }
  return stack[0];
}

const name = token => typeof token === 'string' ? token.replace(/^"|"$/g,'') : '';
const column = token => /^[a-z_][\w.]*$/i.test(name(token));
const bind = token => typeof token === 'string' && /^[$?]\d+$/.test(token);
const literal = token => typeof token === 'string' && /^e?'/i.test(token)
  ? token.replace(/^e?'/i,'').slice(0,-1).replaceAll("''","'") : undefined;

function operands(tokens) {
  const result = [];
  for (let i=0; i<tokens.length; i++) {
    const token = tokens[i];
    if (token === 'collate' || token === '::') {
      i++;
    } else if (token === '.') {
      result[result.length-1] += '.' + name(tokens[++i]);
    } else if (Array.isArray(token) && !token.includes('select') && !token.includes('with')) {
      result.push(...operands(token));
    } else {
      result.push(token);
    }
  }
  return result;
}

function filters(query, sources, action, counts) {
  const start = query.indexOf('where');
  const end = query.findIndex((t,i) => i>start && ['limit','offset','order','group','having'].includes(t));
  const where = start < 0 ? [] : operands(query.slice(start+1,end<0 ? undefined : end));
  const equalities = new Map();
  const nonNull = new Set();
  for (let i=1; i<where.length; i++) {
    const left = where[i-1], right = where[i+1];
    if (where[i] === 'is' && right === 'not' && where[i+2] === 'null') nonNull.add(name(left));
    if (where[i] !== '=') continue;
    const a = literal(left), b = literal(right);
    if ((a !== undefined && a === b) ||
        (a !== undefined && bind(right) && (action === undefined || a === action)) ||
        (b !== undefined && bind(left) && (action === undefined || b === action))) {
      counts.redundantPredicates++;
    }
    if (bind(right) && column(left)) equalities.set(name(left),right);
    if (bind(left) && column(right)) equalities.set(name(right),left);
  }
  const inherited = new Map();
  for (const [alias,slots] of sources) {
    for (const [column,param] of slots) {
      inherited.set(alias+'.'+column,param);
      if (sources.size === 1) inherited.set(column,param);
    }
  }
  for (const [column,param] of equalities) {
    if (nonNull.has(column)) counts.redundantPredicates++;
    if (inherited.get(column) === param) counts.redundantPredicates++;
    inherited.set(column,param);
  }
  // Only propagate filters on projected slots, never across unrelated subqueries.
  const projected = new Map();
  const from = query.indexOf('from');
  const fields = operands(query.slice(1,from<0 ? undefined : from));
  if (fields.includes('*') && sources.size === 1) {
    for (const [column,param] of inherited) projected.set(column.split('.').at(-1),param);
  }
  for (let i=0; i<fields.length; i++) {
    const field = fields[i];
    const param = bind(field) && [...inherited.values()].includes(field) ? field : inherited.get(name(field));
    if (param) projected.set(fields[i+1] === 'as' ? name(fields[i+2]) : name(field).split('.').at(-1),param);
  }
  return projected;
}

export function analyzeSql(sql, {dialect, kind, ground, action, mode} = {}) {
  const counts = {
    leafFences:0, redundantPredicates:0, wrapperSelects:0, nonRecursiveLaterals:0,
    unprunedBooleans:0, opaqueAliases:0, unformatted:Number(sql.length>80 && !sql.includes('\n'))
  };
  const semiJoin = kind === 'sql.exists' && mode === 'semi-join';
  function visit(tokens, recursive, top=false, semiWrapper=false, recursiveStatement=false) {
    const withRecursive = tokens[0] === 'with' && tokens[1] === 'recursive';
    const ctes = new Set();
    const sources = new Map();
    let branch = [];
    let slots;
    for (let i=0; i<tokens.length; i++) {
      const token = tokens[i], next = tokens[i+1];
      if (token === 'union' || token === 'intersect' || token === 'except') {
        slots = filters(branch,sources,action,counts);
        sources.clear();
        branch = [];
        continue;
      }
      if (token === 'select') {
        if (next === '*' && tokens[i+2] === 'from' && Array.isArray(tokens[i+3])) counts.wrapperSelects++;
        if (top && (kind === 'authorize' || ground) && next === 'distinct' &&
            tokens[i+2] === '1' && tokens[i+3] === 'from' && Array.isArray(tokens[i+4])) counts.unprunedBooleans++;
      }
      if (token === 'as') {
        const alias = name(next);
        if (/^(?:a|preva)\d+$/.test(alias)) counts.opaqueAliases++;
        if (alias === 'q' && ['from','join'].includes(tokens[i-2]) && name(tokens[i-1]) && !ctes.has(name(tokens[i-1]))) counts.opaqueAliases++;
      }
      if (!recursive && !semiWrapper && ((dialect === 'pg' && token === 'offset' && next === '0') ||
          (dialect === 'sqlite' && token === 'limit' && next === '-' && tokens[i+2] === '1'))) counts.leafFences++;
      if (!recursive && !recursiveStatement && !withRecursive && token === 'lateral' && Array.isArray(next)) counts.nonRecursiveLaterals++;
      if (Array.isArray(token)) {
        const cte = tokens[i-1] === 'as' && !branch.includes('select');
        if (cte) ctes.add(name(tokens[i-2]));
        const wrapper = semiJoin && (tokens[i-1] === 'in' ||
          (tokens[i-1] === 'from' && tokens[0] === 'select' && tokens[1] === '1'));
        const child = visit(token,recursive || (cte && withRecursive),false,wrapper,recursiveStatement || withRecursive);
        if (['from','join','lateral'].includes(tokens[i-1])) {
          sources.set(name(tokens[i+(next === 'as' ? 2 : 1)]), child);
        }
      }
      branch.push(token);
    }
    const projected = filters(branch,sources,action,counts);
    if (slots) {
      for (const [column,param] of projected) if (slots.get(column) !== param) projected.delete(column);
    }
    return projected;
  }
  visit(groups(sql),false,true);
  return counts;
}

export function analyzeQuality(samples, dialect) {
  const depth = depthAndBytes(samples);
  const totals = {};
  let nonTrivial = 0;
  for (const sample of samples) {
    if (sample.sql.length > 80) nonTrivial++;
    for (const [key,count] of Object.entries(analyzeSql(sample.sql,{...sample,dialect}))) {
      totals[key] = (totals[key] ?? 0) + count;
    }
  }
  const {leafFences,redundantPredicates,wrapperSelects,nonRecursiveLaterals,unprunedBooleans,opaqueAliases,unformatted} = totals;
  const gates = {
    depthAndBytes:depth,
    leafFences:{leafFences,pass:leafFences===0},
    redundantPredicates:{redundantPredicates,pass:redundantPredicates===0},
    flatJoinsAndPruning:{wrapperSelects,nonRecursiveLaterals,unprunedBooleans,
      pass:wrapperSelects+nonRecursiveLaterals+unprunedBooleans===0},
    readability:{opaqueAliases,nonTrivial,formattedPercent:nonTrivial ? 100*(nonTrivial-unformatted)/nonTrivial : 100,
      pass:opaqueAliases===0 && unformatted===0}
  };
  return {statements:samples.length,...gates,pass:Object.values(gates).every(g => g.pass)};
}

const folderPolicy = `@database("postgres")
@table("grants", actor: "text", folder: "text")
declare grant(User, Folder);
@table("parents", child: "text", parent: "text")
declare parent(Folder, Folder);
readable(u, f) if grant(u, f);
readable(u, f) if parent(f, p) and readable(u, p);
allow(u, "read", f) if readable(u, f);`;

const groupPolicy = `@database("postgres")
@table("group_members", member: "text", grp: "text")
declare member(User, Group);
@table("group_members", member: "text", grp: "text")
declare subgroup(Group, Group);
@table("doc_shares", grp: "text", doc: "text")
declare share(Group, Document);
belongs(u, g) if member(u, g);
belongs(u, g) if belongs(u, inner) and subgroup(inner, g);
allow(u, "read", d) if belongs(u, g) and share(g, d);`;

const fixture = `
CREATE TABLE parents(child text PRIMARY KEY, parent text);
CREATE INDEX ON parents(parent);
INSERT INTO parents SELECT 'sub_' || n, 'root' FROM generate_series(1,500) n;
INSERT INTO parents
SELECT 'leaf_' || n, 'sub_' || CASE WHEN n <= 2 THEN 1 ELSE 2 + (n-3)%499 END
FROM generate_series(1,4500) n;
CREATE TABLE grants(actor text, folder text);
CREATE INDEX ON grants(actor,folder);
INSERT INTO grants VALUES ('alice','root'), ('bob','sub_1');
CREATE TABLE group_members(member text, grp text);
CREATE INDEX ON group_members(member,grp);
CREATE INDEX ON group_members(grp,member);
INSERT INTO group_members SELECT 'user_' || n, 'all_hands' FROM generate_series(1,4999) n;
INSERT INTO group_members VALUES ('alice','eng'), ('eng','all_hands');
CREATE TABLE doc_shares(grp text, doc text);
CREATE INDEX ON doc_shares(grp,doc);
CREATE INDEX ON doc_shares(doc,grp);
INSERT INTO doc_shares VALUES ('all_hands','handbook');
ANALYZE parents, grants, group_members, doc_shares;`;

export function actualRows(node) {
  return node['Actual Rows'] + (node.Plans ?? []).reduce((sum,child) => sum+actualRows(child),0);
}

const identity = (entityType,id) => ({kind:'identity',entityType,id});
const authorize = (type,id) => ({
  kind:'authorize',actor:identity('User','alice'),action:'read',resource:identity(type,id)
});

export async function runFanoutBenchmark({compilerPath, postgresUrl}) {
  const client = new pg.Client({connectionString:postgresUrl});
  await client.connect();
  let child;
  try {
    const version = (await client.query('SHOW server_version_num')).rows[0].server_version_num;
    if (Math.floor(Number(version)/10000) !== 18) throw Error('Fanout requires PostgreSQL 18');
    // Transactional DDL ensures the scratch schema disappears even on failure.
    await client.query('BEGIN');
    const schema = 'fanout_'+randomUUID().replaceAll('-','');
    await client.query('CREATE SCHEMA '+schema);
    await client.query('SET LOCAL search_path TO '+schema);
    await client.query(fixture);
    child = spawn(compilerPath,['--compile-stdio'],{stdio:['pipe','pipe','inherit']});
    const lines = createInterface({input:child.stdout})[Symbol.asyncIterator]();
    let serial = 0;
    async function call(request) {
      const id = String(++serial);
      child.stdin.write(JSON.stringify({id,...request})+'\n');
      const {value} = await lines.next();
      if (!value) throw Error('Compiler exited unexpectedly');
      const result = JSON.parse(value);
      if (result.id !== id || !result.ok || result.unsupported) throw Error(JSON.stringify(result));
      return result;
    }
    const checks = [];
    async function measure(sessionId, workload, operation, expected) {
      const plan = await call({op:'compile',sessionId,requestId:workload,
        runtimeBindings:{},contextFacts:[],operation:{id:String(serial),...operation}});
      if (!plan.sql) throw Error('Fanout requires SQL for '+workload);
      const params = plan.params.map(param => param.value);
      const {rows} = await client.query(plan.sql,params);
      const explain = await client.query('EXPLAIN (ANALYZE, FORMAT JSON) '+plan.sql,params);
      const total = actualRows(explain.rows[0]['QUERY PLAN'][0].Plan);
      const value = rows.length && Object.values(rows[0])[0];
      const actual = operation.kind === 'authorize'
        ? Boolean(value) && value !== 'false' && value !== 'f'
        : [...new Set(rows.map(row => row[plan.resultColumn ?? 'v0'] ?? Object.values(row)[0]))].sort();
      const semantic = JSON.stringify(actual) === JSON.stringify(expected) &&
        (operation.kind === 'authorize' ? plan.resultKind === 'boolean' :
          plan.resultKind === 'values' && plan.resultTypes?.[0] === 'Folder');
      checks.push({workload,resource:operation.resource?.id ?? 'Folder',expected,actual,semantic,
        actualRows:total,pass:semantic && total <= 50});
    }
    const load = (sessionId,policyVd) => call({op:'load',sessionId,policyVd,dialect:'postgres',profile:'authorization'});
    await load('folders',folderPolicy);
    await measure('folders','folder-admin-point-check',authorize('Folder','leaf_1'),true);
    await measure('folders','folder-admin-point-check',authorize('Folder','orphan'),false);
    await measure('folders','folder-small-enumerate',{
      kind:'enumerate',actor:identity('User','bob'),action:'read',resourceType:'Folder'
    },['leaf_1','leaf_2','sub_1']);
    await load('groups',groupPolicy);
    await measure('groups','group-popular-doc-point-check',authorize('Document','handbook'),true);
    await measure('groups','group-popular-doc-point-check',authorize('Document','secret'),false);
    return {checks,pass:checks.every(check => check.pass)};
  } finally {
    child?.stdin.end();
    try { await client.query('ROLLBACK'); } finally { await client.end(); }
  }
}
