#include "verdict.h"

#include <assert.h>
#include <pthread.h>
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

int main(void) {
    assert(verdict_rt_thread_enter() == 0);
    assert(verdict_protocol_version() == 1);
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
    compile(handle, authorize, 0, "\"sql\":");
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
