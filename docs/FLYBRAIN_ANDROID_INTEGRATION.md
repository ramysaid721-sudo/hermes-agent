# FlyBrain Android / Termux integration plan

Status: preparation only. This branch does not change upstream Hermes runtime code or the `main` branch.

## Target environment

- Android 15, ARM64 / aarch64.
- Standard Termux prefix: `/data/data/com.termux/files/usr`.
- Existing FlyBrain workspace: `~/flybrain`.
- No paid service, payment card, public tunnel, or inbound Internet listener.
- Keep the existing FlyBrain SQLite database and pre-v0.4 backup unchanged during initial validation.

## Verified upstream Termux constraints

The upstream Termux guide currently carries a prominent warning that the Termux package is broken and a fix is in progress. A signed APT repository is documented, but repository availability does not establish that the package currently installs and runs correctly.

The upstream guide specifies:
- aarch64 only and the standard Termux prefix;
- Android API 24 ARM64 wheels and a packaged Python 3.14 runtime;
- signed APT metadata and a public-key fingerprint that must be verified;
- no desktop/server installer script and no glibc Linux archive;
- no bundled Chromium, Electron, Docker daemon, or desktop computer-use tools;
- Android may suspend or terminate background processes.

Never disable APT signature verification or install an unsigned package. Do not run the Linux installer script on Android.

## Staged validation plan

1. Run the read-only preflight script in this branch on the phone.
2. Separately verify the upstream APT key fingerprint and package metadata before considering installation. Stop if the fingerprint differs or the package is unavailable.
3. Do not install or upgrade Hermes until the upstream Termux package is confirmed repaired and a backup of relevant Termux/Hermes state exists.
4. Validate Hermes CLI/TUI in isolation, without connecting it to FlyBrain or granting broad filesystem access.
5. Validate a local browser backend independently. Hermes browser automation requires a compatible system Chromium on PATH; the Android package does not bundle it. Do not assume the existing forked Termux Agent Browser is operational until its own tests pass.
6. Connect only narrowly scoped tools to FlyBrain. Keep SQLite writes behind the existing task API; do not expose arbitrary shell execution over HTTP.
7. Use loopback-only local services. No public tunnel, LAN bind, or remote unauthenticated endpoint.
8. Test backup/restore, task claiming, lease recovery, and Bridge compatibility on a disposable database before touching the live database.
9. Treat Telegram/MCP/remote ChatGPT connectivity as a separate optional phase. A local `127.0.0.1` service is not directly reachable by ChatGPT. Any relay must use outbound authenticated connections and be reviewed for cost, privacy, and data retention.

## Architecture decision (provisional)

- Hermes Agent: candidate orchestrator, subject to Termux package repair and device validation.
- Termux: local execution environment.
- Browser: separate backend selected after device-side compatibility tests (system Chromium/CDP or an Android WebView bridge).
- FlyBrain: retained as the local task ledger and controlled execution API; do not rebuild features already supplied reliably by Hermes.
- GitHub Actions: optional CI for repository tests, not a direct Android device-control channel.

## Acceptance criteria

- Installation and runtime work on the actual Android device using supported Termux packaging.
- No payment, subscription, card, or paid model/API is required for the agreed baseline.
- Package signatures are verified; no security checks are bypassed.
- Browser automation can complete a harmless local test and a harmless public-page test.
- All privileged or external side-effect actions require explicit approval.
- FlyBrain live database remains unchanged until disposable-database integration tests pass.
- Logs redact tokens, cookies, authorization headers, and personal data.

## Rollback

Do not remove existing Termux packages or FlyBrain files during initial evaluation. Preserve the existing backup. If Hermes validation fails, uninstall only the separately installed Hermes package using its package manager and retain the diagnostic output; do not delete `~/.hermes` or FlyBrain data without a separate backup and explicit decision.
