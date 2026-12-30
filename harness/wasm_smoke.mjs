import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";

const bytes = readFileSync(process.env.WASM_PATH ?? "bin/verdict.wasm");
const { module, instance } = await WebAssembly.instantiate(bytes, {});
assert.deepEqual(WebAssembly.Module.imports(module), []);
const e = instance.exports;
e.__wasm_call_ctors();
assert.equal(e.verdict_protocol_version(), 1);

function alloc(size) {
  const ptr = e.blood_alloc(size, 16) >>> 0;
  assert.notEqual(ptr, 0);
  return ptr;
}

function read64(ptr) {
  return new DataView(e.memory.buffer).getBigUint64(ptr, true);
}

function call(fn, args, request, expected = 0) {
  const input = request && new TextEncoder().encode(JSON.stringify(request));
  const ptr = input ? alloc(input.length) : 0;
  try {
    if (input) {
      new Uint8Array(e.memory.buffer).set(input, ptr);
      args.push(ptr, input.length);
    }
    if (fn === e.verdict_session_load) args.push(handleSlot);

    let capacity = 1;
    for (;;) {
      const output = alloc(capacity);
      try {
        const status = fn(...args, output, capacity, lengthSlot);
        const size = Number(read64(lengthSlot));
        if (status === 1) {
          assert.ok(size > capacity);
          if (fn === e.verdict_session_load) assert.equal(read64(handleSlot), 0n);
          capacity = size;
          continue;
        }
        assert.equal(status, expected);
        assert.ok(size <= capacity);
        return JSON.parse(new TextDecoder().decode(new Uint8Array(e.memory.buffer, output, size)));
      } finally {
        e.blood_free(output, capacity);
      }
    }
  } finally {
    if (input) e.blood_free(ptr, input.length);
  }
}

const policyVd =
  '@table("docs", id: "text") declare doc(Document); allow(User:a, "read", d) if doc(d);';
const operation = {
  kind: "authorize",
  actor: { kind: "identity", entityType: "User", id: "a" },
  resource: { kind: "identity", entityType: "Document", id: "d" },
  action: "read",
};
const handleSlot = alloc(16);
const lengthSlot = handleSlot + 8;
try {
  for (const dialect of ["postgres", "sqlite"]) {
    const loaded = call(e.verdict_session_load, [], { dialect, policyVd });
    const handle = read64(handleSlot);
    assert.notEqual(handle, 0n);
    try {
      assert.equal(loaded.ok, true);
      const old = e.memory.buffer;
      e.memory.grow(1);
      assert.equal(old.byteLength, 0);
      const meta = call(e.verdict_session_describe, [handle]);
      assert.deepEqual(meta.actions, ["read"]);
      assert.equal(meta.tables[0].tableName, "docs");
      const compile = (op, status) =>
        call(e.verdict_session_compile, [handle], { operation: op }, status);
      const plan = compile(operation);
      assert.equal(plan.ok, true);
      assert.equal(plan.resultKind, "boolean");
      assert.deepEqual(
        plan.params.map((p) => p.value),
        ["a", "d"],
      );
      const cached = compile(operation);
      assert.equal(cached.cacheHit, true);
      assert.equal(cached.sql, plan.sql);
      assert.deepEqual(compile({ ...operation, action: "missing" }).staticResult, {
        kind: "boolean",
        value: false,
      });
      const invalid = compile({ ...operation, action: 42 }, -2);
      assert.equal(invalid.error.code, "INVALID_JSON");
      assert.match(invalid.error.message, /action.*expected str/);

      if (dialect === "postgres") {
        assert.match(plan.sql, /\$2::text/);
      } else {
        const db = new DatabaseSync(":memory:");
        try {
          db.exec("CREATE TABLE docs(id TEXT)");
          const query = db.prepare(plan.sql);
          const params = Object.fromEntries(plan.params.map((p, i) => ["?" + (i + 1), p.value]));
          assert.equal(query.get(params).allowed, 0);
          db.exec("INSERT INTO docs VALUES ('d')");
          assert.equal(query.get(params).allowed, 1);
        } finally {
          db.close();
        }
      }
    } finally {
      assert.equal(e.verdict_session_free(handle), 0);
    }
    assert.equal(e.verdict_session_free(handle), -1);
  }
} finally {
  e.blood_free(handleSlot, 16);
}
console.log("Wasm smoke test passed");
