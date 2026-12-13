module fetch

import dom
import fileapi
import http

fn suffix_blob_host(_ &Request) !&Response { return Response.create() }

fn test_blob_suffix_ranges_clamp_to_available_bytes_and_reject_empty_blobs() {
	for payload in ['', 'abc'] {
		origin := dom.Origin{value: 'https://blob-range.test'}
		blob := fileapi.Blob.create(payload.bytes(), 'text/plain')
		blob_url := fileapi.add_legacy_entry_to_blob_url_store(fileapi.BlobURLObject.from_blob(blob), fileapi.LegacyBlobURLEnvironment{
			id: 'blob-suffix-test'
			origin: origin.serialize()
			storage_key: origin.serialize_for_ipc()
		})!
		mut request := Request.create()
		request.url_list = [dom.URL{value: blob_url}]
		request.destination = .document
		request.header_list.append(http.Header{name: 'Range', value: 'bytes=-10'})
		response := scheme_fetch(FetchParams.create(request, FetchTimingInfo.create()), FetchHost{perform: suffix_blob_host}).response()?
		fileapi.remove_legacy_entry_from_blob_url_store(blob_url)
		if payload == '' {
			assert response.is_network_error()
		} else {
			assert response.status == 206
			assert response.body?.bytes() == payload.bytes()
			assert response.header_list.get('Content-Range')? == 'bytes 0-2/3'
		}
	}
}
