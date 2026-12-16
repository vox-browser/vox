module passwordmanager

fn test_session_store_saves_replaces_and_removes() {
	mut store := new_credential_store(.session_memory)
	assert store.count() == 0
	assert !store.persistence_configured()
	store.save(Credential{
		origin:   'https://example.com/'
		username: 'alice'
		password: 'first'
	}) or { panic(err) }
	assert store.count() == 1
	first := store.find('https://example.com', 'alice') or { panic('missing first') }
	assert first.password == 'first'
	store.save(Credential{
		origin:   'https://example.com'
		username: 'alice'
		password: 'second'
	}) or { panic(err) }
	assert store.count() == 1
	second := store.find('https://example.com', 'alice') or { panic('missing second') }
	assert second.password == 'second'
	store.save(Credential{
		origin:   'https://example.com'
		username: 'bob'
		password: 'third'
	}) or { panic(err) }
	store.save(Credential{
		origin:   'https://other.example'
		username: 'alice'
		password: 'fourth'
	}) or { panic(err) }
	assert store.matching('https://example.com').len == 2
	assert store.remove('https://example.com', 'alice')
	assert !store.remove('https://example.com', 'alice')
	assert store.count() == 2
	store.clear()
	assert store.count() == 0
}

fn test_store_rejects_incomplete_credentials() {
	mut store := new_credential_store(.session_memory)
	if _ := store.save(Credential{ username: 'alice', password: 'secret' }) {
		assert false, 'an origin is required'
	}
	if _ := store.save(Credential{ origin: 'https://example.com', username: 'alice' }) {
		assert false, 'a password is required'
	}
	assert store.count() == 0
}

fn test_unavailable_backend_refuses_to_persist() {
	mut store := new_credential_store(.unavailable)
	assert !store.persistence_configured()
	assert store.backend().label() == 'Not configured'
	if _ := store.save(Credential{
		origin:   'https://example.com'
		username: 'alice'
		password: 'secret'
	}) {
		assert false, 'the unavailable backend must refuse saves'
	}
	assert store.count() == 0
}
