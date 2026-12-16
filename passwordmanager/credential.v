module passwordmanager

// A saved login. Credentials are keyed by origin and username: the origin is
// the URL origin (scheme, host and port) without a path, so
// `http://example.com` never fills a password saved for
// `https://example.com`, and ports stay distinct.
pub struct Credential {
pub:
	origin   string
	username string
	password string
}

// normalize_origin canonicalizes the origin form used as the credential key.
// The browser passes a serialized origin such as `https://example.com`; a
// trailing slash and case differences in the scheme or host are ignored.
pub fn normalize_origin(origin string) string {
	return origin.trim_space().trim_right('/').to_lower()
}

// origin_matches reports whether a saved origin applies to the current one.
// Only an exact origin matches. Subdomain and eTLD+1 matching would weaken
// the boundary between sites and is a follow-up, not a default.
pub fn origin_matches(saved string, current string) bool {
	normalized := normalize_origin(saved)
	return normalized != '' && normalized == normalize_origin(current)
}

pub fn (credential Credential) matches(origin string, username string) bool {
	return credential.matches_origin(origin) && credential.username == username
}

pub fn (credential Credential) matches_origin(origin string) bool {
	return origin_matches(credential.origin, origin)
}

// mask_password renders a saved secret for display. The output is fixed so
// the length of the password is not revealed.
pub fn mask_password(password string) string {
	_ = password
	return '********'
}
