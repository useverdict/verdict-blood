#!/usr/bin/env python3
"""Minimal Python 3 stdlib (ctypes + sqlite3) binding and smoke test for libverdict."""
import ctypes as C, json, os, sqlite3, sys

LIB_PATH = (
    os.environ.get("LIB_PATH")
    or os.environ.get("VERDICT_LIB_PATH")
    or os.path.join("bin", "libverdict.dylib" if sys.platform == "darwin" else "libverdict.so")
)
lib = C.CDLL(LIB_PATH)
U8P, U64P = C.POINTER(C.c_uint8), C.POINTER(C.c_uint64)
for name, args, res in [
    ("verdict_protocol_version", [], C.c_uint32),
    ("verdict_session_load", [U8P, C.c_size_t, U64P, U8P, C.c_size_t, U64P], C.c_int32),
    ("verdict_session_describe", [C.c_uint64, U8P, C.c_size_t, U64P], C.c_int32),
    ("verdict_session_compile", [C.c_uint64, U8P, C.c_size_t, U8P, C.c_size_t, U64P], C.c_int32),
    ("verdict_decode_proof", [U8P, C.c_size_t, U8P, C.c_size_t, U64P], C.c_int32),
    ("verdict_session_free", [C.c_uint64], C.c_int32),
    ("verdict_rt_thread_enter", [], C.c_int32),
    ("verdict_rt_thread_leave", [], None),
    ("verdict_rt_last_trap_code", [], C.c_int32),
    ("verdict_rt_last_trap_msg", [], C.c_char_p),
]:
    fn = getattr(lib, name)
    fn.argtypes, fn.restype = args, res

def call_raw(fn, *args):
    assert lib.verdict_rt_thread_enter() == 0
    try:
        res = fn(*args)
        if code := lib.verdict_rt_last_trap_code():
            msg = lib.verdict_rt_last_trap_msg()
            raise RuntimeError(f"Verdict trap {code}: {msg.decode() if msg else ''}")
        return res
    finally:
        lib.verdict_rt_thread_leave()

def call_json(fn, *prefix, cap=64):
    buf, out_len = (C.c_uint8 * cap)(), C.c_uint64(0)
    status = call_raw(fn, *prefix, buf, cap, C.byref(out_len))
    if status == 1:  # output buffer too small: resize to out_len and retry
        cap, buf = out_len.value, (C.c_uint8 * out_len.value)()
        status = call_raw(fn, *prefix, buf, cap, C.byref(out_len))
    payload = bytes(buf[: out_len.value]).decode("utf-8") if out_len.value else ""
    if status != 0:
        raise RuntimeError(f"verdict FFI error {status}: {payload}")
    return json.loads(payload)

def json_arg(obj):
    raw = json.dumps(obj).encode("utf-8")
    return (C.c_uint8 * len(raw)).from_buffer_copy(raw), len(raw)

def bind_params(params, start=1):
    # Python sqlite3 binds numbered ?1..?N placeholders using string keys ("1", "2", ...).
    return {
        str(start + i): (int(p["value"]) if p["kind"] in ("int4", "int8", "bool") else p["value"])
        for i, p in enumerate(params)
    }

def introspect_sqlite(db, table_names):
    quote = lambda s: '"' + s.replace('"', '""') + '"'
    tables = []
    for t in table_names:
        cols = [{"name": r[1], "sqlType": r[2].lower(), "nullable": r[3] == 0} for r in db.execute(f"PRAGMA table_info({quote(t)})")]
        idxs = [
            {"name": idx[1], "columns": ic}
            for idx in db.execute(f"PRAGMA index_list({quote(t)})")
            if (ic := [c[2] for c in db.execute(f"PRAGMA index_info({quote(idx[1])})") if c[2] is not None])
        ]
        tables.append({"tableName": t, "columns": cols, "indexes": idxs})
    return tables

def main():
    assert call_raw(lib.verdict_protocol_version) == 1
    db = sqlite3.connect(":memory:")
    db.executescript("""
        CREATE TABLE edges (src INTEGER, dst INTEGER);
        INSERT INTO edges VALUES (1,2), (2,3), (3,1);
        CREATE TABLE memberships (user_id TEXT NOT NULL, doc_id TEXT NOT NULL, role TEXT NOT NULL);
        CREATE INDEX idx_memberships_user ON memberships (user_id, doc_id);
        CREATE TABLE documents (id TEXT PRIMARY KEY, tenant_id TEXT NOT NULL, title TEXT NOT NULL);
        INSERT INTO memberships VALUES ('alice', 'doc1', 'viewer'), ('alice', 'doc2', 'editor');
        INSERT INTO documents VALUES ('doc1', 't1', 'Alpha'), ('doc2', 't1', 'Beta'), ('doc3', 't1', 'Secret');
    """)
    policy = (
        '@database("sqlite")\n@table("memberships", user_id: "text", doc_id: "text", role: "text")\n'
        'declare membership(User, Document, string);\n'
        '@table("edges", src: "integer", dst: "integer") declare edge(int,int);\n'
        'path(x,y) if edge(x,y); path(x,z) if path(x,y) and edge(y,z);\n'
        'allow(u: User, "read", d: Document) if membership(u, d, "viewer") or membership(u, d, "editor");\n'
    )
    handle = C.c_uint64(0)
    call_json(lib.verdict_session_load, *json_arg({"dialect": "sqlite", "policyVd": policy, "tables": introspect_sqlite(db, ["memberships", "edges"])}), C.byref(handle))
    try:
        meta = call_json(lib.verdict_session_describe, handle.value)
        assert [t["tableName"] for t in meta["tables"]] == ["edges", "memberships"] and meta["actions"] == ["read"]
        compile_op = lambda body: call_json(lib.verdict_session_compile, handle.value, *json_arg(body))
        actor, doc = {"kind": "identity", "entityType": "User", "id": "alice"}, lambda i: {"kind": "identity", "entityType": "Document", "id": i}

        plan = compile_op({"operation": {"kind": "authorize", "actor": actor, "action": "read", "resource": doc("doc1")}})
        assert bool(plan["staticResult"]["value"]) if "staticResult" in plan else bool(db.execute(plan["sql"], bind_params(plan["params"])).fetchone()[0])

        plan = compile_op({"operation": {"kind": "enumerate", "actor": actor, "action": "read", "resourceType": "Document"}})
        assert sorted(r[0] for r in db.execute(plan["sql"], bind_params(plan["params"]))) == ["doc1", "doc2"]

        cands = [doc("doc2"), doc("doc1"), doc("doc3"), doc("doc1")]
        plan = compile_op({"operation": {"kind": "filter", "actor": actor, "action": "read", "candidates": cands}})
        cur = db.execute(plan["sql"], bind_params(plan["params"]))
        cols, rows = [d[0] for d in cur.description], cur.fetchall()
        kept = ([c["id"] for i, c in enumerate(cands) if i in {r[cols.index("candidate_index")] for r in rows}]
                if "candidate_index" in cols else [c["id"] for c in cands if c["id"] in {r[0] for r in rows}])
        assert kept == ["doc2", "doc1", "doc1"]

        plan = compile_op({"operation": {"kind": "prove", "predicate": "authorize", "terms": [actor, {"kind": "string", "value": "read"}, doc("doc1")]}})
        def decode_proof(plan):
            assert plan["resultKind"] == "proofEdges"
            rows = [{"vertex": v, "premises": p} for v, p in db.execute(plan["sql"], bind_params(plan["params"]))]
            return call_json(lib.verdict_decode_proof, *json_arg({"rows": rows}), cap=1)["result"]

        proof = decode_proof(plan)
        assert proof["value"] and proof["steps"]
        terms = [{"kind": "int", "value": str(i)} for i in (1, 3)]
        proof = decode_proof(compile_op({"operation": {"kind": "prove", "predicate": "path", "terms": terms}}))
        assert proof["value"] and [s["predicate"] for s in proof["steps"]] == ["edge", "path", "edge", "path"]
        assert proof["steps"][-1]["terms"] == terms
        buf, size = (C.c_uint8 * 256)(), C.c_uint64()
        for raw in (b"{", b'{"rows":[{"vertex":null,"premises":false}]}'):
            args = ((C.c_uint8 * len(raw)).from_buffer_copy(raw), len(raw))
            assert call_raw(lib.verdict_decode_proof, *args, buf, 1, C.byref(size)) == 1
            assert 1 < size.value <= len(buf)
            assert call_raw(lib.verdict_decode_proof, *args, buf, size.value, C.byref(size)) == -2
            assert json.loads(bytes(buf[:size.value]))["error"]["code"] == "INVALID_JSON"

        plan = compile_op({"operation": {"kind": "sql.isAuthorized", "actor": actor, "action": "read", "correlated": True},
                           "sqlContext": {"startParameter": 2, "outerColumn": "d.id", "outerPhysicalType": "text"}})
        titles = [r[0] for r in db.execute(f"SELECT d.title FROM documents d WHERE d.tenant_id = ?1 AND ({plan['sql']}) ORDER BY d.id", {"1": "t1", **bind_params(plan["params"], start=2)})]
        assert titles == ["Alpha", "Beta"]
    finally:
        assert call_raw(lib.verdict_session_free, handle.value) == 0
    print("Python FFI smoke test passed")

def invariant_smoke():
    db = sqlite3.connect(":memory:")
    db.executescript("CREATE TABLE edges(src INTEGER, dst INTEGER); INSERT INTO edges VALUES (1,2);")
    policy = (
        '@table("edges", src: "integer", dst: "integer") declare edge(int,int); '
        'declare linked(int,int); @data_invariant("edge coverage") via_edge: assume linked(x,y) if edge(x,y); '
        'connected(x,y) if edge(x,y) and linked(x,y);'
    )
    handle = C.c_uint64(0)
    call_json(lib.verdict_session_load, *json_arg({"dialect": "sqlite", "policyVd": policy}), C.byref(handle))
    try:
        meta = call_json(lib.verdict_session_describe, handle.value)
        terms = [{"kind": "int", "value": str(i)} for i in (1, 2)]
        op = {"kind": "prove", "predicate": "connected", "terms": terms}
        plan = call_json(lib.verdict_session_compile, handle.value, *json_arg({"operation": op}))
        rows = [{"vertex": v, "premises": p} for v, p in db.execute(plan["sql"], bind_params(plan["params"]))]
    finally:
        assert call_raw(lib.verdict_session_free, handle.value) == 0
        db.close()
    proof = call_json(lib.verdict_decode_proof, *json_arg({"rows": rows}), cap=1)["result"]
    assert proof["steps"][1]["assumedBy"] == "via_edge"
    assumption = {"id": "via_edge", "label": "via_edge", "rationale": "edge coverage",
                  "rule": "assume linked(x, y) if edge(x, y)"}
    assert proof["assumptions"] == [assumption]
    assert plan["optimizations"][0]["assumption"] == assumption
    assert {k: meta["dataInvariants"][0][k] for k in assumption} == assumption

if __name__ == "__main__":
    main()
    invariant_smoke()
