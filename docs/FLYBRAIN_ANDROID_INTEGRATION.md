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


## Live status check — 2026-11-30

The official Termux guide still displays a warning that the package is broken. An upstream issue opened 2026-10-27 reports that the stable APT suite returned 404 and that canary publication was stale because the Termux build pipeline used Node 22 while the project required Node >=26. The issue describes a proposed workflow fix, but this is not proof that a repaired package has since been published.

A separate upstream report describes runtime defects in the 0.22.0 canary package. Therefore:
- Do not configure the stable APT source based solely on the documentation while the warning remains.
- Do not switch to canary or install its old package as a workaround without checking the live signed repository metadata and package version first.
- Do not install Hermes on the user's live Termux environment until repository metadata, key fingerprint, package version, and package runtime are independently verified.
- The user's preflight reports GPG and Chromium are absent and only about 13 GB free. These are not immediate blockers for source inspection, but Chromium should not be installed until its actual package size and remaining storage have been checked.
- The user's legacy FlyBrain `core.py recover()` implementation can reset every running task without checking lease expiry. This is a known integration risk; do not expose Hermes to that command or the live database until it is replaced and tested on a disposable database.

Sources checked:
- Official Termux guide: https://hermes-agent.nousresearch.com/docs/getting-started/termux
- Upstream Termux APT publication issue #145354: https://github.com/NousResearch/hermes-agent/issues/145354
- Upstream canary package report #139415: https://github.com/NousResearch/hermes-agent/issues/139415

This status note records observed upstream documentation and issue reports, not a claim that the current package has been tested on the user's device.


## Live package and local-browser assessment — 2026-11-30

### Hermes Termux APT repository

A live read of the official repository endpoints on 2026-11-30 established the following:

- The documented `stable` InRelease endpoint returned HTTP 404.
- The official `canary` InRelease endpoint returned HTTP 200 and advertised `hermes-canary`, architecture `aarch64`, dated 2026-11-30 07:37:57 UTC.
- The canary package index advertised `hermes-agent 0.23.5~canary.20261130T065826Z-1`, package size 185,549,288 bytes, installed-size 865,748 KiB, and package SHA-256 `57e51c18cf394439d3b41eebcfda9d2e19dfb799e464ebb5cc15de1f6edd79ee`.
- The canary public key was fetched independently. GPG reported primary fingerprint `C572B5FDD1A29CCFA9A912B6840B0848E139156D`, matching the fingerprint in the official documentation. GPG also reported a good signature on the live canary InRelease metadata.

This verifies the signing key and the signed repository metadata. The .deb payload itself was not downloaded or independently hashed, and no installation or runtime test was performed on the user's phone. APT must still perform its normal signature and package-hash checks on-device. Do not disable signature verification.

The official Termux guide still displays its warning that Termux is broken. Treat the current canary as a candidate for controlled device validation, not as a stable or fully supported release.

### Relevant upstream fixes and remaining uncertainty

- PR #158670 was merged on 2026-11-28 and adds Termux-safe fallbacks where Android Python omits `os.link`. This addresses a failure that previously caused every first inbound gateway turn to fail.
- PR #161337 was merged on 2026-11-29 and changes the bundled bionic Python RUNPATH so it loads its own `libpython`, avoiding the earlier cross-version `LD_LIBRARY_PATH` collision with Termux Python.
- The current canary package metadata is dated 2026-11-30, after those merges. This makes it a better candidate than the October package, but does not prove that every Termux runtime defect is resolved.
- The upstream reports about missing `aiohttp` (#155571) and missing dashboard `web_dist` (#155572) were still open at the time of this assessment and were based on an earlier package. Their status in the 2026-11-30 payload remains unverified.

### Local Chromium/CDP backend

The user's `ramysaid721-sudo/termux-agent-browser` branch `fix/secure-termux-setup` is 19 commits ahead of its `main` branch. It contains a Tier 1 CDP-only setup that:
- binds the CDP listener explicitly to `127.0.0.1`;
- uses a dedicated automation profile rather than a personal browser profile;
- avoids LAN/public binds and public tunnels;
- includes read-only device diagnostics and a runit service with explicit loopback binding.

Security caveat: its Termux Chromium launch uses `--no-sandbox`, which reduces renderer isolation. Keep the CDP listener loopback-only, use the dedicated profile, avoid untrusted downloads, and stop Chromium when not required. The richer Rust `agent-browser` build is not required for the first CDP test and should be deferred.

The current Termux X11 package index advertises Chromium 158.0.8127.88 (164,284,184-byte package; 678,220 KiB installed-size). A deliberately conservative dependency-closure estimate from the current main/X11 package indexes gives roughly 290 MB of downloads and 1.32 GiB installed before accounting for packages already present. The estimate treats dependency alternatives conservatively and can overstate the actual APT transaction; the device-side `apt-get -s` plan is authoritative. Combined with Hermes' advertised installed-size, the phone's reported 13 GB free appears sufficient, but the exact APT transaction should be reviewed before installing Chromium.

### FlyBrain remote-control boundary

The FlyBrain production MCP endpoint remains a public, read-only research interface for search and HTTPS extraction. Its protected `browser_run_task` capability is not active because a persistent browser worker, model endpoint, and durable queue have not been provisioned.

A browser listening on the phone's `127.0.0.1` cannot be reached by ChatGPT or the Vercel serverless function. Do not solve this with `0.0.0.0`, port forwarding, or a public tunnel. A future remote-control design must use an outbound-only phone worker, per-device scoped authentication, a durable task queue, explicit action policy, and auditable results. The current Vercel ephemeral filesystem is not a durable queue.

### Controlled next stage

1. On-device, install only the missing signature-verification utility if needed; do not add the repository until the canary key fingerprint has been checked against the expected value.
2. Configure the signed canary repository, refresh APT metadata, and inspect the candidate version, download size, and transaction plan before installing Hermes.
3. Validate Hermes core/TUI and gateway on-device before attempting Chromium.
4. Install only the Tier 1 Chromium/CDP backend after reviewing the exact APT transaction and free space; do not build the Rust CLI yet.
5. Keep the FlyBrain Bridge loopback-only and do not expose browser control remotely until the outbound queue/worker design has been implemented and security-reviewed.

No action in this assessment modified the user's phone, installed a package, changed the production FlyBrain MCP service, or exposed a network port.


### Follow-up status correction — 2026-11-30

A further upstream issue check narrows the confidence level:

- PR #158670 is confirmed merged on 2026-11-28; its upstream title is "Termux: messages no longer fail because Python lacks os.link".
- PR #161337 is confirmed merged on 2026-11-29; its upstream title is "fix(termux): stage the bionic Python to load its own libpython".
- Issue #160587, titled "Hermes Termux package is still broken", was closed only as a duplicate of #149266. The duplicate target #149266 remains open and contains no device-specific reproduction or release acceptance evidence. Closure of #160587 is therefore not evidence that the package is fixed.
- Issues #155571 (missing `aiohttp` for configured API server) and #155572 (missing prebuilt dashboard `web_dist`) remain open in the upstream issue tracker. Their original reports concern the October 0.22.0 canary; whether the 2026-11-30 0.23.5 canary has these defects is not established.
- The official Termux guide still displays the "currently broken" warning.

The current canary repository metadata is cryptographically verifiable and includes post-fix code, but the available evidence does **not** justify describing Hermes Termux as generally fixed. It is a candidate for a controlled, reversible device test only. The first test should target core CLI/TUI and gateway basics, not dashboard/API-server features.

### Added verifier script

`scripts/termux-verify-hermes-canary.sh` was added to this branch. It:
- checks the documented primary signing-key fingerprint;
- verifies the canary `InRelease` signature in a temporary GPG home;
- checks the ARM64 `Packages.gz` digest against the signed `InRelease`;
- prints the authenticated `hermes-agent` package version, architecture, size, installed-size, filename, and package SHA256;
- does not add APT sources, modify the user's keyring, download the .deb, install packages, or change FlyBrain.

It requires `gpg`, `curl`, `python3`, `sha256sum`, `awk`, and `grep`. If GPG is absent, the script stops without making changes. The .deb payload is intentionally not downloaded; the package manager must enforce the hash from the authenticated index when and if installation is approved.

Run only after GPG is available, and only when ready to verify the live repository:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/ramysaid721-sudo/hermes-agent/flybrain-android-integration/scripts/termux-verify-hermes-canary.sh)
```

If the repository checkout is not at `~/hermes-agent`, adjust only that path. The script's output is evidence about repository metadata, not proof of runtime compatibility.


### Updated browser setup branch

The companion `termux-agent-browser` fork now has a separate branch, `flybrain-hermes-safe-cdp`, based on the prior `fix/secure-termux-setup` work:

https://github.com/ramysaid721-sudo/termux-agent-browser/tree/flybrain-hermes-safe-cdp

This branch changes the Tier 1 setup so its default action is a read-only package plan; installation requires an explicit `install` command and typing `INSTALL` after reviewing APT's simulated transaction. It also gives Chromium its own runsvdir root, preventing the setup from starting unrelated services under Termux's global service directory. The Hermes config example was reduced to current browser keys (`cdp_url`, `cloud_provider`, `inactivity_timeout`, `command_timeout`). A GitHub Actions workflow was added for Bash syntax, ShellCheck, and local-only CDP checks; its execution result has not yet been independently confirmed.

The branch still uses Chromium's `--no-sandbox` flag because that is the current Termux launch approach in this fork. This materially reduces renderer isolation. The browser must remain bound to `127.0.0.1`, use the dedicated profile, and not be used to open untrusted downloads or personal browsing sessions. Do not expose port 9222 or connect it to a cloud endpoint.
