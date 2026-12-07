# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

_(no unreleased changes yet)_

## [1.5.1] - 2026-12-07

### Fixed

- **The image carries `libisal2`.** ModernUO's packet compression loads Intel ISA-L; without it 0.15.6.292 prints "This exception is fatal, press return to exit" and waits for a key. The runtime layer now installs `libisal2`, which upstream lists for Debian and Ubuntu and which needs no symlink (the binding probes `libisal.so.2`).
- **The health check asks whether the game port listens.** It was "dotnet is running and the world was saved recently", and a server stopped at that fatal exception passed both: the process up, the last save fresh from the run before, port 2593 never opened. It now also needs 2593 in LISTEN (`MODERNUO_LISTEN_PORT` to change it), read from `/proc/net/tcp` and `/proc/net/tcp6` and never connected to, so no account is auto-created and nothing is written to the log. `tests/e2e-start.sh`, whose stand-in shard opens no socket (as a real one without the UO client files never does), now expects unhealthy until a listener on 2593 appears. `tests/e2e-save-layout.sh` runs a live stand-in process that never listens, with a fresh save: the previous check (kept as `tests/fixtures/healthcheck-save-only.sh`, the control) says healthy, the new one unhealthy.
- **The Dockerfile no longer builds `main` by default.** `ARG MODERNUO_REF=main` meant a plain `docker build` took whatever upstream had that minute. There is no default now and a build without a ref fails by name; `docker-compose.yml` and `.env.example` already pin a release tag.

### Changed

- **The README says `config/` must stay writable.** ModernUO appends new keys to its configuration at startup, so a read-only mount fails the start.

### Changed

- **uowatch no longer sends an e-mail address with every request.** Its User-Agent carried the project's contact address, so everyone running the template sent it to GitHub's API and to their own webhook on every poll. It now names the repository instead, the way crawlers name theirs. Nothing else in uowatch changed.

### Fixed

- **ShellCheck 0.12.0 no longer fails this repository's CI.** The test scripts had `grep -q` at the end of a pipe under `pipefail`. `grep -q` quits at the first match, the producer can then die of SIGPIPE, and the pipeline's exit code becomes a race. They now read the whole stream (`grep PATTERN >/dev/null`), which keeps the same meaning without the race (ShellCheck SC2337). The lint job runs ShellCheck 0.12.0 pinned by digest instead of `:stable`, so a new ShellCheck arrives as a refresh on a branch and not as a red main.

- **The secret probe no longer counts a place of blank lines as read.** `collect()` checked that each place (compose logs, command lines, the host's `ps`) was not empty with `-s`, which a file of nothing but line ends passes: a process with an empty command line still ends its line. It now needs one line with something in it, or the probe fails, naming the place. CI only; nothing a deployment runs changes.
- **The secret probe no longer fails when a process ends while it reads the container.** `tests/secret-probe.sh` read each process's command line in a loop that ended on the status of its last test, so a short-lived process last in glob order and gone by the read failed the whole container as unreadable, while an unreadable process anywhere else passed. Now a process gone by the read is not counted, every process still there must be read, and a container that cannot be entered or has nothing to read still fails. Found on the HumanitZ template, where it turned a digest refresh red; against a container starting processes in a loop the old loop failed 170 of 200 reads there and the new one none ([heyvaldemar/humanitz-server-docker-compose#3](https://github.com/heyvaldemar/humanitz-server-docker-compose/pull/3)). CI only; nothing a deployment runs changes.

## [1.5.0] - 2026-11-14

### Fixed

- **A stop saves the world first.** ModernUO does not save on SIGTERM, so every stop, restart and update discarded everything since the last autosave (measured: 639 saves before a stop, 639 after). `tools/start.sh` is now the entrypoint: it runs the server on a terminal, the only place ModernUO reads its console from, and on Docker's SIGTERM types `save` there, waits up to `MODERNUO_STOP_SAVE_WAIT` seconds (30) for `Items.bin` to be written, then hands the server SIGTERM, inside the 60-second grace period. Save on SIGTERM measured on a live shard: a 1.2-second stop, the world written a second after it began, exit 143. CI cannot start a shard without the client files, so CI proves the signal path only (`tests/e2e-start.sh`, with a stand-in server, and the image's own entrypoint as the control: headless, no save).

### Changed

- **The health check asks for the server by name, `pgrep -x dotnet`.** Under `tools/start.sh` the server's command line is also in that of script(1), which runs it, so `pgrep -f '[M]odernUO'` is green on the wrapper alone. `tests/e2e-healthcheck.sh` measures all three ways a process check here goes wrong, and `tests/e2e-start.sh` that the check finds the server under start.sh.
- **No colour codes in the logs, with a terminal.** A terminal turns ModernUO's colour on; start.sh takes the codes and the carriage returns out before the lines reach `docker compose logs`, so log readers keep matching.
- **The secret probe** names the selftest's container from the workflow, reaches the log through any process sharing process 1's output, and prints a leaked line with Steam IDs and addresses replaced.

## [1.4.8] - 2026-11-14

### Added

- **CI looks for the webhook address everywhere it could leak to.** The one secret this template handles is the incoming webhook `uowatch` posts to, whose address is its key. `tests/secret-probe.sh` puts a random one in `uowatch/.env`, the way an operator sets it, lets `uowatch` run its first poll (the post fails, on purpose: the address answers nothing), and fails on the address in `docker compose logs`, any command line in the container or the host's `ps`, after the first poll and after a restart; it names the place, never the value. It found nothing ([run 43620931248](https://github.com/heyvaldemar/modernuo-docker/actions/runs/43620931248)). The shard itself cannot run in CI without the client files, so no stop is measured there; the compose file's note on what a stop loses stands as measured on a real shard.

## [1.4.7] - 2026-11-14

### Changed

- **`MODERNUO_REF` moves from `0.15.6.264` to `0.15.6.269`, and the image moves to .NET 11 with it.** ModernUO
  0.15.6.269 builds for `net11.0` (upstream #2763), so the SDK and runtime images move from `10.0` to `11.0`. .NET
  11.0.0 came out on 2026-11-10 as a standard-term release, supported to 2028-11-14, the same day as .NET 10. The
  runtime image is now Ubuntu 26.04 rather than 24.04, and `libdeflate` and `libargon2` still come from its archive.
  The other four upstream changes are fixes to threading and saving: game, timer and network state stays on the event
  loop through a shutdown, a crash, a save and a search (#2753); every `[CommandProperty]` write goes through one guard
  (#2754); advanced search workers only read (#2755); and a save whose preparation fails no longer wedges later saves
  or the shutdown (#2757). No save-format change: no serialization version moved and no migration was added. The save
  writer now leaves skipped entities out of its buffer instead of writing around them, and the index layout
  `tools/world-census.py` reads is untouched. Custom C# has to build for `net11.0` with C# 15. MailKit moves to 5.0.0,
  whose `SendAsync` takes a `SendRequest`, and the .NET packages move to 11.0.0.

### Fixed

- **An index pushed again over the same build is no longer reported as drift.** The daily pin check compared each pin with the digest the tag's index has now and failed on any difference, so a publisher re-pushing the index over the very same images (a platform added, an attestation rewritten) turned it red for an image nobody rebuilt, and no pin would ever move to turn it green. It now also compares the linux/amd64 build under both digests, the one CI runs and proves: the same build passes with a notice naming both digests, a new build fails as drift exactly as before, and a build that cannot be read still fails.

## [1.4.6] - 2026-11-08

### Security

- **`tools/set-password.sh` hands the new password to its helper containers by name.** It started both helpers with `-e ACCT="$ACCT" -e NEW="$NEW"`: the password it had just generated sat in the docker CLI's arguments, readable by every user on the host with `ps`, while each helper ran. Both values are now exported and passed as `-e ACCT -e NEW`. If other people can log in to the host where you ran it with an earlier release, set the password again. The save-layout test passes its health check's age the same way.

## [1.4.5] - 2026-11-08

### Changed

- **The README says why the health check does not speak the game protocol.** A client's login is the only question the shard answers before a session, ModernUO creates an account on the first login it does not know, and without the UO client files no CI can start a shard to prove such a check against. The check stays the process plus a world saved within `MODERNUO_SAVE_MAX_AGE` minutes, and the README now also says it asks from inside the container.
## [1.4.4] - 2026-11-07

### Changed

- **`MODERNUO_REF` moves from `0.15.6.240` to `0.15.6.264`.** Twenty-four upstream changes, nearly all of them fixes:
  T2A crafting and cooking, login detection for older classic clients, a TownCrier timer that outlived its crier, and
  IPv6 listeners, peers and address ranges. No save-format change: no serialization version moved, and both changes to
  saved times say so. They change how a save is read: a deadline that had already passed when the server saved stays
  passed, and downtime now counts toward windows measured from a past stamp (Honor's 5 minutes, virtue atrophy's 7
  days). This template listens on IPv4 only, which behaves as before, and the new `accountHandler.maxLoginsPerIP` cap
  is off by default. Custom C# that reads `Core.IsLinux` and the other OS flags, or implements `IBanReporter`, needs
  the changes upstream's pull requests #2747 and #2751 name. MailKit moves to 4.18.2 and the .NET packages to 10.0.14.

## [1.4.3] - 2026-11-06

### Security

- **`alpine:3.22` was rebuilt upstream**; the pin moved from `sha256:2e0b81d60597…` to `sha256:bfe7ceb9f09e…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.4.2] - 2026-10-23

### Security

- **`alpine:3.22` was rebuilt upstream**; the pin moved from `sha256:d406446bc05b…` to `sha256:2e0b81d60597…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.4.1] - 2026-10-22

### Security

- **`alpine:3.22` was rebuilt upstream**; the pin moved from `sha256:5291449c3df7…` to `sha256:d406446bc05b…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.4.0] - 2026-10-20

### Added

- **`tools/world-census.py`: every entity in a save counted by type, and two saves compared**, for exactly the kind of upgrade below. It reads index versions 4 and 5 in the layout ModernUO writes at the pinned revision, and refuses, exit 2, an index it cannot read exactly: an unknown version, one that ends before its entries, an entry naming a type outside the table. `tests/e2e-census.sh` (10 checks) writes indexes in that layout, models this release's migration (1,469 Backpack becoming VendorBuybackPack, 53 items decayed) and every refusal. Against a copy that reads a version 5 index at the version 4 offset, the bug `world-stats.sh` once had, 8 of the 10 fail.

### Removed

- A compiled `uowatch/__pycache__/watch.cpython-314.pyc` that had been committed.

### Changed

- **`MODERNUO_REF` moves from `0.15.6.218` to `0.15.6.240`.** Twenty-two upstream changes, nearly all of them gameplay
  fixes. One is a security fix: an archive entry that would extract outside its output directory is refused. It carries
  one save-format change: `ChampionSpawn` goes to serialization version 12 and migrates from 11 on load, and vendors
  keep their buyback stock in a new `VendorBuybackPack`. A world saved by 0.15.6.240 does not load on 0.15.6.218, so
  take a backup before the first start and keep it until the shard has run on the new release.
- **The direct reference to `System.Security.Cryptography.Pkcs` 10.0.13 is gone.** ModernUO 0.15.6.240 references
  `[10.0.13, )` itself and moves MailKit to 4.18.1, which is the condition 1.3.7 named for removing it.

## [1.3.7] - 2026-10-14

### Fixed

- **The image builds again.** Two .NET advisories published on 2026-10-13 cover `System.Security.Cryptography.Pkcs`
  10.0.0, which ModernUO 0.15.6.218 gets through MailKit 4.18.0: CVE-2026-84008 (high) and CVE-2026-70162 (moderate),
  both denial of service, both fixed in 10.0.13. ModernUO treats NuGet audit warnings as errors, so from that day its
  package restore stopped and the build failed for anyone building this template, CI included. The Dockerfile now adds a
  direct reference to 10.0.13 after checking out ModernUO, which wins over the transitive one; both projects that carried
  10.0.0 now resolve 10.0.13, and that is the DLL the image ships. Nothing in a shard's data or configuration changes. The
  reference comes out once a ModernUO release carries 10.0.13 itself.

## [1.3.6] - 2026-10-10

### Changed

- **`MODERNUO_REF` moves from `0.15.6.198` to `0.15.6.218`.** One upstream release of twenty changes, most of them
  fixes and two of them crashes: digging up a treasure-map chest that spawns guardians, and enumerators that ended early
  or never ended. It carries one save-format change. `BaseCreature` goes to serialization version 24, where the
  `ControlMaster` and `SummonMaster` references become a single `Master`; ModernUO converts a version 23 world when it
  loads it, and the first save after that is version 24, which 0.15.6.198 was not written to read. Back up `Saves` before
  upgrading: going back means restoring that backup. This template's CI builds the new server and checks the save layout,
  the health check and the save-index reader. It cannot boot a shard without game data, so it does not observe the
  conversion itself; the 1.3.5 entry below said it observed a world save, which it never did, and that line is corrected.

### Fixed

- **`update.sh` no longer stops without a word when a release adds a variable and no compose file requires one.** The search for `${VAR:?}` came back empty, and under `pipefail` that empty result ended the script with status 1 right after it listed the new variables.
- **`update.sh` stops on a `.env` it cannot read, before the checkout.** It used to fall through: every new required variable read as "not set", or, with none, the tree moved to the new tag and `docker compose up` failed on the permission. Now it names the file, its owner and mode, and changes nothing.

## [1.3.5] - 2026-09-24

### Changed

- **`MODERNUO_REF` moves from `0.15.6.178` to `0.15.6.198`.** The one upstream
  release in between; its notes name spawner and network changes and nothing
  about saves, persistence or configuration. The deployment verification
  builds the new server; it cannot boot a shard without game data, so a
  world save on the new build is not observed there. The save layout this
  template documents for 0.15.6.178 is unchanged.

- **The freshness check has its own workflow, Pin Freshness.** It ran inside Deployment Verification, whose badge is the one at the top of this README. Across the fleet, nine red runs in ten were a pin one version behind - which the fleet's triage moves within the day - and a reader cannot tell that from a stack that does not boot. The badge now says whether the stack boots. The job itself is unchanged.

## [1.3.4] - 2026-09-19

### Security

- **`alpine:3.22` was rebuilt upstream**; the pin moved from `sha256:365499d9dccb…` to `sha256:5291449c3df7…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.3.3] - 2026-09-18

### Security

- **`alpine:3.22` was rebuilt upstream**; the pin moved from `sha256:14358309a308…` to `sha256:365499d9dccb…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.3.2] - 2026-09-13

### Fixed

- **On 1.3.1, every world save failed.** ModernUO 0.15.6.178 publishes a save
  by renaming: it writes `Saves.next`, sets `Saves` aside, then renames the
  staged directory into place. This template mounted `./data` at `/app/Saves`,
  and a mount point cannot be renamed. Measured on a live shard forty seconds
  after the upgrade: the set-aside fell back to moving the contents out file by
  file, which emptied the host directory, and the rename into place failed
  because the mount point still existed. Every save failed from then on, once
  a minute, with the only complete copy of the world inside the container's
  writable layer, which the next recreate discards. The container stayed
  healthy, the port stayed open, the player count stayed normal.

  The mount is now the parent, `./data:/app/World`, and `world.savePath` is
  `World/Saves`. A new `init` service runs before the shard on every start: it
  moves a world found at the root of `./data` into `Saves/`, rewrites
  `world.savePath` in `config/modernuo.json`, writes a minimal configuration on
  a fresh deployment, refuses if both layouts hold a world, and changes nothing
  on a second run. `update.sh` copies a save stranded in the running container
  out to `data/Saves/` before recreating anything.

  The mechanism is proven in CI without a shard: a mount point cannot be
  renamed and a directory inside one can. So are the init step on every
  layout it may meet, the health check against fake state, and the index
  reader below. Nineteen assertions, negative cases included.

- **The health check could not see a shard that had stopped saving.** It
  checked for the process, and a server that cannot write its world down looks
  exactly like one that can. `tools/healthcheck.sh` now also requires the save
  on disk to be newer than `MODERNUO_SAVE_MAX_AGE` minutes, twenty by default,
  which is four missed saves at the shipped interval. The same file is what the
  test suite runs, so what CI proves is what production checks.

- **`tools/world-stats.sh` misread the save index and hardcoded its path.** The
  index gained an 8-byte field at version 5; reading the type count at the old
  offset produced 148836781 items and no types for a world of 174 thousand.
  Unknown versions are refused rather than guessed, and the path comes from
  `world.savePath` in the configuration, the same place the server reads it.

- The freshness check compared `MODERNUO_REF` with `!=` and would have called
  a newer pin behind. It orders the two versions now, as the rest of the fleet
  does. The init image's digest is re-resolved daily and scanned with Trivy
  like every other pinned image.

## [1.3.1] - 2026-09-13

### Changed

- **`MODERNUO_REF` moves from `0.15.6.145` to `0.15.6.178`.** The freshness
  check reported the lag daily and triage could not apply it: this repository
  pins a git ref and builds from source rather than pulling a published image,
  so there is no digest to swap and nothing for the automatic path to rewrite.

  The proof that the new ref is good is the same proof as for any other release
  here, the build and boot in CI, and it ran before this went out.

## [1.3.0] - 2026-09-07

### Added

- **`update.sh`: move between release tags on purpose.** It updates to the latest release (a combination this repository's CI has booted and smoke-tested), refuses to cross a major version unattended, refuses to run over local changes, and names any new required variable before anything has moved. `--dry-run` says what would happen.
- **A Trivy scan of the image this repository builds.** There is no upstream
  image to pin a digest to — the shard is compiled here — so the scan builds
  what the repository actually ships and looks at that, rather than at somebody
  else's work.

ner, bracketed
  it is red. `[M]odernUO` is the same pattern and does not match itself.
- **And the obvious alternative could never go green.** ModernUO is a .NET
  application, so the only `comm` in the container is `dotnet`: a check for
  `ModernUO` in `/proc/*/comm` returns 1 every time, including on a perfectly
  healthy shard.

### Added

- **A pinned default revision.** `MODERNUO_REF` defaulted to `main`, immediately
  under a comment warning that `main` quietly changes what you get between two
  builds of the same file. It now defaults to the 0.15.6.145 release, and the
  image tag follows it, so a running container says which shard code it is.
- **Resource limits.** The number matters more here than in most places: .NET's
  garbage collector expands to fill whatever it is offered, so the ceiling is
  what tells it when to stop. A shard measured over months peaked at 8.7 GB with
  4.4 GB resident under a 12 GB limit; 4 GB is the shipped starting point.
- **A stop grace period, and a warning next to it.** ModernUO does not save on
  shutdown — measured, 639 saves before a stop and 639 after — so a restart
  discards everything newer than the last autosave. The grace period does not
  fix that; only a short autosave interval does. It is there so an in-flight
  save is not cut in half.
- **`tty: false`, deliberately.** A TTY switches ModernUO to coloured output and
  the escape codes land between the fields of every log line, so anything
  reading those logs — a fail2ban filter, a login-attempt watcher, a grep —
  silently matches nothing.
- **Four end-to-end assertions** proving the health check both can and cannot
  fire, run in CI.

## [1.1.0] - 2026-09-02

### Added

- A verified build-and-boot pipeline in CI.

## [1.0.0] - 2026-09-02

### Added

- ModernUO built from a pinned upstream revision, with world saves, accounts and
  configuration on host paths, and UO client data supplied by the operator
  because those files belong to Electronic Arts.

[Unreleased]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.5.1...HEAD
[1.5.1]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.5.0...v1.5.1
[1.5.0]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.4.8...v1.5.0
[1.4.8]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.4.7...v1.4.8
[1.4.7]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.4.6...v1.4.7
[1.4.6]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.4.5...v1.4.6
[1.4.5]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.4.4...v1.4.5
[1.4.4]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.4.3...v1.4.4
[1.4.3]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.4.2...v1.4.3
[1.4.2]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.4.1...v1.4.2
[1.4.1]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.4.0...v1.4.1
[1.4.0]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.3.7...v1.4.0
[1.3.7]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.3.6...v1.3.7
[1.3.6]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.3.5...v1.3.6
[1.3.5]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.3.4...v1.3.5
[1.3.4]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.3.3...v1.3.4
[1.3.3]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.3.2...v1.3.3
[1.3.2]: https://github.com/heyvaldemar/modernuo-docker/releases/tag/v1.3.2
[1.3.1]: https://github.com/heyvaldemar/modernuo-docker/releases/tag/v1.3.1
[1.3.0]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.2.0...v1.3.0
[1.2.0]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/heyvaldemar/modernuo-docker/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/heyvaldemar/modernuo-docker/releases/tag/v1.0.0
