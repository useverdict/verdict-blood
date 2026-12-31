#include "verdict.h"

#include <assert.h>
#include <pthread.h>
#include <sqlite3.h>
#include <stdio.h>
#include <string.h>

static const char policy[] =
    "{\"policyVd\":\"@table(\\\"docs\\\", id: \\\"text\\\") declare doc(Document); "
    "allow(User:a, \\\"read\\\", d) if doc(d);\"}";

static void check(int32_t status, int32_t expected) {
    assert(verdict_rt_last_trap_code() == 0);
    assert(status == expected);
}

static void *describe_on_thread(void *arg) {
    assert(verdict_rt_thread_enter() == 0);
    uint64_t handle = *(uint64_t *)arg;
    uint8_t buf[1024] = {0};
    uint64_t len;
    check(verdict_session_describe(handle, NULL, 0, &len), 1);
    assert(len < sizeof buf);
    check(verdict_session_describe(handle, buf, len, &len), 0);
    assert(strstr((char *)buf, "\"protocolVersion\":1"));
    assert(strstr((char *)buf, "\"tableName\":\"docs\""));
    assert(strstr((char *)buf, "\"actions\":[\"read\"]"));
    assert(strstr((char *)buf, "\"predicateSignatures\":"));
    assert(strstr((char *)buf, "\"authorizations\":[{\"actorType\":\"User\""));
    verdict_rt_thread_leave();
    return NULL;
}

static void *registration_on_thread(void *arg) {
    uint64_t handle = *(uint64_t *)arg;
    uint64_t len;
    for (int i = 0; i < 100; ++i) {
        assert(verdict_rt_thread_enter() == 0);
        check(verdict_session_describe(handle, NULL, 0, &len), 1);
        verdict_rt_thread_leave();
    }
    assert(verdict_rt_thread_enter() == 0);
    assert(verdict_rt_thread_enter() == 0);
    check(verdict_session_describe(handle, NULL, 0, &len), 1);
    verdict_rt_thread_leave();
    check(verdict_session_describe(handle, NULL, 0, &len), 1);
    verdict_rt_thread_leave();
    return NULL;
}

static void compile(uint64_t handle, const char *request, int expected, const char *field) {
    uint8_t buf[8192];
    uint64_t len;
    check(verdict_session_compile(handle, (const uint8_t *)request, strlen(request),
                                  buf, sizeof buf - 1, &len), expected);
    assert(len < sizeof buf);
    buf[len] = 0;
    assert(strstr((char *)buf, field));
}

static void decode(const char *request, int expected, const char *field) {
    uint8_t buf[4096];
    uint64_t len;
    const uint8_t *bytes = (const uint8_t *)request;
    check(verdict_decode_proof(bytes, strlen(request), NULL, 0, &len), 1);
    assert(len > 0 && len < sizeof buf);
    const uint64_t required = len;
    check(verdict_decode_proof(bytes, strlen(request), buf, required, &len), expected);
    assert(len == required);
    buf[len] = 0;
    assert(strstr((char *)buf, field));
}

static void prove_path(void) {
    const char *load =
        "{\"dialect\":\"sqlite\",\"policyVd\":\"@table(\\\"edges\\\", src: \\\"integer\\\", dst: \\\"integer\\\") "
        "declare edge(int,int); path(x,y) if edge(x,y); path(x,z) if path(x,y) and edge(y,z);\"}";
    const char *prove =
        "{\"operation\":{\"kind\":\"prove\",\"predicate\":\"path\",\"terms\":["
        "{\"kind\":\"int\",\"value\":\"1\"},{\"kind\":\"int\",\"value\":\"3\"}]}}";
    uint64_t handle, len;
    uint8_t buf[8192];
    check(verdict_session_load((const uint8_t *)load, strlen(load), &handle, buf, sizeof buf, &len), 0);
    check(verdict_session_compile(handle, (const uint8_t *)prove, strlen(prove), buf, sizeof buf, &len), 0);
    check(verdict_session_free(handle), 0);
    sqlite3 *db;
    assert(sqlite3_open(":memory:", &db) == SQLITE_OK);
    assert(sqlite3_exec(db, "CREATE TABLE edges(src INTEGER, dst INTEGER);"
                           "INSERT INTO edges VALUES (1,2),(2,3),(3,1)", NULL, NULL, NULL) == SQLITE_OK);
    sqlite3_stmt *plan;
    assert(sqlite3_prepare_v2(db, "SELECT json_extract(?1,'$.sql'), json_extract(?1,'$.params[0].value'),"
                                  "json_extract(?1,'$.params[1].value') WHERE json_extract(?1,'$.resultKind')='proofEdges'",
                              -1, &plan, NULL) == SQLITE_OK);
    assert(sqlite3_bind_text(plan, 1, (const char *)buf, (int)len, SQLITE_STATIC) == SQLITE_OK);
    assert(sqlite3_step(plan) == SQLITE_ROW);
    char *sql = sqlite3_mprintf("SELECT json_object('rows',json_group_array(json_object("
                               "'vertex',vertex,'premises',premises))) FROM (%s)", sqlite3_column_text(plan, 0));
    sqlite3_stmt *query;
    assert(sqlite3_prepare_v2(db, sql, -1, &query, NULL) == SQLITE_OK);
    sqlite3_free(sql);
    for (int i = 1; i <= 2; ++i)
        assert(sqlite3_bind_int64(query, i, sqlite3_column_int64(plan, i)) == SQLITE_OK);
    assert(sqlite3_finalize(plan) == SQLITE_OK);
    assert(sqlite3_step(query) == SQLITE_ROW);
    decode((const char *)sqlite3_column_text(query, 0),
           0, "\"value\":true,\"steps\":[{\"predicate\":\"edge\"");
    assert(sqlite3_finalize(query) == SQLITE_OK);
    assert(sqlite3_close(db) == SQLITE_OK);
}

int main(void) {
    assert(verdict_rt_thread_enter() == 0);
    assert(verdict_protocol_version() == 1);
    decode("{", -2, "INVALID_JSON");
    decode("{\"rows\":[{\"vertex\":null,\"premises\":42}]}", -2, "INVALID_JSON");
    prove_path();
    uint64_t handle = 0, len;
    uint8_t buf[256];
    for (int i = 0; i < 100; ++i) {
        check(verdict_session_load((const uint8_t *)policy, strlen(policy), &handle,
                                   NULL, 0, &len), 1);
        assert(handle == 0 && len > 0 && len <= sizeof buf);
    }
    check(verdict_session_load((const uint8_t *)policy, strlen(policy), &handle,
                               buf, len, &len), 0);
    assert(handle != 0);
    pthread_t thread;
    assert(pthread_create(&thread, NULL, describe_on_thread, &handle) == 0);
    assert(pthread_join(thread, NULL) == 0);
    assert(pthread_create(&thread, NULL, registration_on_thread, &handle) == 0);
    assert(pthread_join(thread, NULL) == 0);

    const char *authorize = "{\"operation\":{\"kind\":\"authorize\","
        "\"actor\":{\"kind\":\"identity\",\"entityType\":\"User\",\"id\":\"a\"},"
        "\"resource\":{\"kind\":\"identity\",\"entityType\":\"Document\",\"id\":\"d\"},"
        "\"action\":\"read\"}}";
    compile(handle, "{\"templateOnly\":true,\"operation\":{\"kind\":\"authorize\","
                    "\"actor\":{\"kind\":\"identity\",\"entityType\":\"User\"},"
                    "\"resource\":{\"kind\":\"identity\",\"entityType\":\"Document\"},"
                    "\"action\":\"read\"}}", 0, "\"origin\":{\"source\":\"actor\"}");
    compile(handle, authorize, 0, "\"origin\":{\"source\":\"resource\"},\"value\":\"d\"");
    compile(handle, authorize, 0, "\"cacheHit\":true");
    compile(handle, "{\"operation\":{\"kind\":\"prove\",\"predicate\":\"missing\","
                    "\"terms\":[{\"kind\":\"int\",\"value\":\"1\"}]}}", 0, "\"staticResult\":");
    compile(handle, "{", -2, "INVALID_JSON");
    compile(handle, "{}", -2, "COMPILE_ERROR");
    check(verdict_session_free(handle), 0);
    check(verdict_session_free(handle), -1);
    compile(handle, authorize, -1, "UNKNOWN_SESSION");
    check(verdict_session_describe(handle, buf, sizeof buf, &len), -1);
    verdict_rt_thread_leave();
    puts("C FFI smoke test passed");
}
