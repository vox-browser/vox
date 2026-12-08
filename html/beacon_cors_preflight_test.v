module html

import dom
import fetch

__global beacon_preflight_methods []string

fn beacon_preflight_transport(request &fetch.Request) !&fetch.Response {
	beacon_preflight_methods << request.method
	// Refuse the preflight by omitting Access-Control-Allow-Origin.
	return fetch.Response.create()
}

fn beacon_preflight_fetch(request &fetch.Request) {
	params := fetch.FetchParams.create(request, fetch.FetchTimingInfo.create())
	fetch.main_fetch(params,fetch.FetchHost{perform:beacon_preflight_transport})
}

fn test_non_safelisted_cross_origin_beacons_preflight_before_sending_a_body() {
	for content_type in ['application/json','text/plain'] {
		mut context := NavigatorBeaconContext.create(dom.URL{value:'https://source.test/'},dom.Origin{value:'https://source.test'})
		context.fetch_hook = beacon_preflight_fetch
		beacon_preflight_methods = []string{}
		assert context.send_beacon('https://target.test/collect',BeaconBody{bytes:'payload'.bytes(),content_type:content_type})!
		assert beacon_preflight_methods == if content_type == 'application/json' { ['OPTIONS'] } else { ['POST'] }
	}
}
