module passwordmanager

pub const persistence_unavailable_message = 'Password persistence is not configured on this platform. Saved passwords last for this session only.'

// CredentialBackend names where the store keeps credentials. No platform
// credential store binding (Keychain, Credential Manager, Secret Service)
// exists in this tree yet, so the default is session memory and nothing is
// ever written to disk. `unavailable` represents a request for persistent
// storage that this build cannot provide: it refuses saves instead of
// falling back to a plaintext file.
pub enum CredentialBackend {
	session_memory
	unavailable
}

pub fn (backend CredentialBackend) label() string {
	return match backend {
		.session_memory { 'This session only' }
		.unavailable { 'Not configured' }
	}
}

// A future OS credential-store backend adds an enum value together with its
// platform binding. Callers use CredentialStore only, never the backend
// directly, so the storage policy stays in one place.
pub fn (backend CredentialBackend) persists_to_disk() bool {
	_ = backend
	return false
}

// CredentialStore is the backend abstraction the browser talks to. Entries
// live in process memory; `backend_` decides whether a save is accepted.
pub struct CredentialStore {
mut:
	backend_ CredentialBackend = .session_memory
	entries_ []Credential
}

pub fn new_credential_store(backend CredentialBackend) CredentialStore {
	return CredentialStore{ backend_: backend }
}

pub fn (store &CredentialStore) backend() CredentialBackend {
	return store.backend_
}

pub fn (store &CredentialStore) persistence_configured() bool {
	return store.backend_.persists_to_disk()
}

pub fn (store &CredentialStore) list() []Credential {
	return store.entries_.clone()
}

pub fn (store &CredentialStore) count() int {
	return store.entries_.len
}

pub fn (store &CredentialStore) matching(origin string) []Credential {
	return store.entries_.filter(it.matches_origin(origin))
}

pub fn (store &CredentialStore) find(origin string, username string) ?Credential {
	for credential in store.entries_ {
		if credential.matches(origin, username) {
			return credential
		}
	}
	return none
}

// save replaces the entry with the same origin and username. A backend that
// cannot persist refuses the save with an explicit error rather than writing
// the password somewhere weaker.
pub fn (mut store CredentialStore) save(credential Credential) ! {
	origin := normalize_origin(credential.origin)
	if origin == '' {
		return error('Refusing to save a password without an origin.')
	}
	if credential.password == '' {
		return error('Refusing to save an empty password.')
	}
	match store.backend_ {
		.unavailable { return error(persistence_unavailable_message) }
		.session_memory {}
	}
	saved := Credential{
		origin:   origin
		username: credential.username
		password: credential.password
	}
	for index in 0 .. store.entries_.len {
		if store.entries_[index].matches(origin, saved.username) {
			store.entries_[index] = saved
			return
		}
	}
	store.entries_ << saved
}

pub fn (mut store CredentialStore) remove(origin string, username string) bool {
	before := store.entries_.len
	store.entries_ = store.entries_.filter(!it.matches(origin, username))
	return store.entries_.len != before
}

pub fn (mut store CredentialStore) clear() {
	store.entries_.clear()
}
