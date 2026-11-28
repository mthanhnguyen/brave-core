# Kat browser verification

The package is a QA controller only. It does not belong in the delivered browser.
Copy `package.json` and `package-lock.json` to the workspace's `.tools/qa`, then
use the private Node/npm to run `npm ci --ignore-scripts` there. This installs
`puppeteer-core` without downloading a browser.

`Start-KatStandaloneCheck.ps1` launches the packaged Kat executable with its
source and build directory temporarily unavailable. The controller uses a CDP
pipe, a stripped system PATH and disposable profile directories. It adds no
sandbox-disabling or certificate-bypass flags and waits for actual asynchronous
storage operations to complete before restarting each browser process.

Eight visits cover persistent cookies, localStorage, IndexedDB, Cache Storage
and service worker registrations: write A, read fresh B, reopen A, write B,
reopen A, reopen B, then open A and B simultaneously. The cookie has an
explicit lifetime so reopening tests persistent storage rather than restoration
of session cookies. This is a functional separation test, not a security audit.
