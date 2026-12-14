# Password manager

This is the P0 password-manager slice from the feature-gap tracking issue:
save, fill and generate passwords, plus a settings section to review and
remove saved logins.

## What is implemented

- **Credential store keyed by origin and username.**
  `passwordmanager.CredentialStore` is the backend abstraction the browser
  talks to. Matching is exact-origin (`https://example.com` never matches
  `http://example.com`, `https://www.example.com` or a different port).
- **No plaintext passwords on disk.** The only backend in this tree is
  session memory (`CredentialBackend.session_memory`); nothing is written to
  a file. There is no platform credential-store binding (Keychain, Windows
  Credential Manager, Secret Service) yet, so `persistence_configured()` is
  false and the UI says persistence is not configured. An `unavailable`
  backend exists for callers that require persistence: it refuses saves with
  an explicit error instead of falling back to a weaker store.
- **Login form detection.** The browser adapter gathers username-like and
  password controls per form owner and the shared heuristic in
  `passwordmanager.detect_login_form` picks the password control and its
  username companion (explicit `autocomplete=username` wins, then the last
  text-like control before the password).
- **Save prompt after submit.** Form submissions through
  `submit_browser_form` match the submitted entries, and native GET
  navigations match the destination query plus the form action. The prompt
  shows the origin and username, masks the submitted password, and offers
  Save, Generate/Regenerate and Not now.
- **Fill saved credentials.** Clicking a login field on an origin with saved
  credentials opens a menu with one row per saved username and a generator
  row. Filling sets both the username and password controls.
- **Password generator.** `passwordmanager.generate_password` draws from
  `crypto.rand` (the OS cryptographic source), guarantees at least one
  lowercase, uppercase, digit and symbol, then shuffles. Minimum length is
  8, default 20.
- **Settings section.** Settings → Passwords lists saved entries and removes
  them. It also states whether persistence is configured.

## Design notes and limits

- The store is process memory. Detached tabs run in their own process and do
  not share saved passwords with each other; they are gone when the process
  exits. This is a deliberate consequence of not having a platform store.
- Origin matching is exact. Subdomain and eTLD+1 matching would need an
  explicit same-site policy and is intentionally not the default.
- Login detection is heuristic: it does not consult `autocomplete` beyond the
  username preference, does not handle multi-step logins, and only prompts for
  passwords that reach the browser through the typed submission paths.
- The generator is available from the save prompt and the fill menu. The
  generated value is shown in the prompt and saved when the user chooses Save.

## Follow-ups

- Bind a real platform credential store and add its backend. That is the
  change that turns persistence on; the UI already reads
  `persistence_configured()`.
- Fill on focus/autocomplete rather than only on click, and honor
  `autocomplete` tokens (`current-password`, `new-password`, `webauthn`).
- Breach alerts, password import/export, and address/payment autofill.
- Per-tab credential ownership if tabs keep separate processes.
