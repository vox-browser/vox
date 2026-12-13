#ifndef VOX_BROWSERJS_RUNTIME_AGENT_CONTEXT_H
#define VOX_BROWSERJS_RUNTIME_AGENT_CONTEXT_H

#include <JavaScriptCore/JavaScript.h>
#include <pthread.h>
#include "../platform/native_state.h"

// A context group owns the VM, including reusable parsed code. Keep one per
// agent thread, while every Runtime still gets a new global object and realm.
// JSC binds deferred VM work to the creating thread's run loop; never share
// this cache across threads. Release it when a worker thread exits.
VOX_NATIVE_STATE pthread_once_t vox_browserjs_agent_key_once VOX_NATIVE_STATE_INIT(PTHREAD_ONCE_INIT);
VOX_NATIVE_STATE pthread_key_t vox_browserjs_agent_key;
VOX_NATIVE_STATE int vox_browserjs_agent_key_ready;

static void vox_browserjs_release_agent_group(void *group)
{
    JSContextGroupRelease((JSContextGroupRef)group);
}

static void vox_browserjs_make_agent_key(void)
{
    vox_browserjs_agent_key_ready =
        pthread_key_create(&vox_browserjs_agent_key,
            vox_browserjs_release_agent_group) == 0;
}

// Creates the calling thread's agent group now, as its first context would,
// and returns it retained for another thread. The group still belongs to the
// calling thread's run loop. NULL when agent groups are unavailable.
static JSContextGroupRef vox_browserjs_retain_agent_group(void)
{
    pthread_once(&vox_browserjs_agent_key_once, vox_browserjs_make_agent_key);
    if (!vox_browserjs_agent_key_ready)
        return NULL;
    JSContextGroupRef group = pthread_getspecific(vox_browserjs_agent_key);
    if (!group) {
        group = JSContextGroupCreate();
        if (!group)
            return NULL;
        if (pthread_setspecific(vox_browserjs_agent_key, group) != 0) {
            JSContextGroupRelease(group);
            return NULL;
        }
    }
    return JSContextGroupRetain(group);
}

// Evaluates `script` as a program in a scratch realm of `group` and calls the
// value it produces, if a function, with null, which a host factory rejects
// before doing work. The group's code cache then holds the program and that
// function's body for the agent thread's later evaluation of the same text
// with no URL at line 1. JavaScriptCore's API lock serializes this with the
// agent thread. The scratch realm has no host functions, and exceptions stay
// in it. Returns 1 when the function was called.
static int vox_browserjs_warm_agent_group(JSContextGroupRef group, JSStringRef script)
{
    if (!group || !script)
        return 0;
    JSGlobalContextRef context = JSGlobalContextCreateInGroup(group, NULL);
    if (!context)
        return 0;
    int called = 0;
    JSValueRef exception = NULL;
    JSValueRef value = JSEvaluateScript(context, script, NULL, NULL, 1, &exception);
    if (value && !exception && JSValueIsObject(context, value)) {
        JSObjectRef function = JSValueToObject(context, value, NULL);
        if (function && JSObjectIsFunction(context, function)) {
            JSValueRef argument = JSValueMakeNull(context);
            JSValueRef call_exception = NULL;
            JSObjectCallAsFunction(context, function, NULL, 1, &argument, &call_exception);
            called = 1;
        }
    }
    JSGlobalContextRelease(context);
    return called;
}

static JSGlobalContextRef vox_browserjs_create_agent_context(int worker_global)
{
    // JSC makes a global object's direct prototype immutable. A host class
    // supplies a per-realm prototype which Worker bindings can initialize
    // without replacing that immutable link or modifying Object.prototype.
    JSClassRef global_class = NULL;
    if (worker_global) {
        JSClassDefinition definition = kJSClassDefinitionEmpty;
        definition.className = worker_global == 2 ? "SharedWorkerGlobalScope" : "DedicatedWorkerGlobalScope";
        global_class = JSClassCreate(&definition);
    }
    pthread_once(&vox_browserjs_agent_key_once, vox_browserjs_make_agent_key);
    if (!vox_browserjs_agent_key_ready) {
        JSGlobalContextRef context = JSGlobalContextCreate(global_class);
        if (global_class) JSClassRelease(global_class);
        return context;
    }
    JSContextGroupRef group = pthread_getspecific(vox_browserjs_agent_key);
    if (!group) {
        group = JSContextGroupCreate();
        if (!group) {
            if (global_class) JSClassRelease(global_class);
            return NULL;
        }
        if (pthread_setspecific(vox_browserjs_agent_key, group) != 0) {
            JSContextGroupRelease(group);
            JSGlobalContextRef context = JSGlobalContextCreate(global_class);
            if (global_class) JSClassRelease(global_class);
            return context;
        }
    }
    JSGlobalContextRef context = JSGlobalContextCreateInGroup(group, global_class);
    if (global_class) JSClassRelease(global_class);
    return context;
}

#endif
