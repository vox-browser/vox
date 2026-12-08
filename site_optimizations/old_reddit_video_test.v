module main

import browserjs

const dash_test_source = r'!function e(t,n,r){
    function load(id){
        if (id !== 5) throw new Error("wrong entry");
        ++globalThis.dashInitializations;
        globalThis.dashjs = globalThis.dashjs || {};
        globalThis.dashjs.MediaPlayer = function(){ return "player"; };
    }
    for (var id of r) load(id);
    return load;
}({},{},[5]),function(e){e.videoLifecycleManager={ready:true}}(globalThis.r);
function RedditVideoPlayer(){ return dashjs.MediaPlayer(); }'

fn test_old_reddit_dash_waits_for_the_first_player_and_initializes_once() {
	mut runtime := browserjs.Runtime.create_with_engine(.libjs)
	defer { runtime.close() }
	runtime.evaluate_host('globalThis.r = {}; globalThis.dashInitializations = 0;')!
	runtime.run_document_scripts([browserjs.ScriptSource{code: defer_old_reddit_dash_entry(dash_test_source)?}])!
	assert runtime.evaluate_host('String(r.videoLifecycleManager.ready) + ":" + dashInitializations')! == 'true:0'
	assert runtime.evaluate_host('RedditVideoPlayer() + ":" + RedditVideoPlayer() + ":" + dashInitializations')! == 'player:player:1'
	assert runtime.evaluate_host(r'String(Object.getOwnPropertyDescriptor(globalThis, "dashjs").get === undefined)')! == 'true'
}

fn test_old_reddit_dash_keeps_an_existing_global_and_observes_an_early_assignment() {
	mut runtime := browserjs.Runtime.create_with_engine(.libjs)
	defer { runtime.close() }
	runtime.evaluate_host('globalThis.r = {}; globalThis.dashInitializations = 0; globalThis.dashjs = { keep: true };')!
	runtime.run_document_scripts([browserjs.ScriptSource{code: defer_old_reddit_dash_entry(dash_test_source)?}])!
	assert runtime.evaluate_host('String(dashjs.keep) + ":" + RedditVideoPlayer() + ":" + dashInitializations')! == 'true:player:1'
	runtime.evaluate_host('delete globalThis.dashjs; globalThis.dashInitializations = 0;')!
	runtime.run_document_scripts([browserjs.ScriptSource{code: defer_old_reddit_dash_entry(dash_test_source)?}])!
	assert runtime.evaluate_host(r'globalThis.dashjs = "replacement"; dashjs + ":" + dashInitializations')! == 'replacement:1'
}

fn test_old_reddit_dash_rewrite_rejects_an_unreviewed_bundle_shape() {
	assert defer_old_reddit_dash_entry('!function e(){}()') == none
	assert !old_reddit_video_bundle_matches('https://old.reddit.com/r/test/', old_reddit_video_bundle,
		dash_test_source)
}
