# Tanchiki — notes for agents

Godot 4.8 game «Танчики — Янтарная долина» / «Tanchiki — Amber Valley». Repo github.com/msveshnikov/tanchiki (branch master).
How to build, test and play is in README.md; design decisions are in decisions.md.

## Where it lives

- Site: https://maxims.top/tanks/ (web build, Tanchiki.apk, Tanchiki.exe, privacy.html). Server ubuntu@severance.lol,
  folder /var/www/maxims/tanks/. Upload with `scp -o BatchMode=yes … ubuntu@severance.lol:/var/www/maxims/tanks/`, then
  compare SHA-256 with the local files.
- The portal card is in /var/www/maxims/index.html (local copy C:\My-progs\Godot\maxims\index.html, not in Git):
  the line `v1.2.x · ≈ 41 MB + engine · EN / RU`.
- Quick match waits 4–6 s for a real player (duel.gd bot_wait). If none pairs, or the relay is unreachable,
  duel.gd substitute() leaves the relay and the match runs locally as a host: the rival seat (unit 5) is an AI bot
  that still shows as «СОПЕРНИК», so the player sees an ordinary online match. Intentional (owner's request).
  `--net-test` never substitutes.
- Online relay: wss://maxims.top/village-ws, rooms tanks-v1-quick and tanks-v1-<token>. It logs sessions to
  ~/village-relay/logs/sessions.jsonl on the server.

## Release

1. Raise the version in project.godot (config/version), in the Windows preset (file/product version), and in BOTH
   Android presets (version code + name). Version code = 1MMmp (1.2.1 → 10201).
2. `& .\blender\release.ps1 -Tests` builds Windows, Web and the signed APK.
3. Google Play AAB: export preset «Android Play» to build/play/Tanchiki.aab with the same key. The key is
   C:/My-progs/Android/keys/tanchiki.p12 (alias tanchiki); its password is DPAPI-protected in C:/My-progs/Android/keys/tanchiki.credential.xml.
   Pass it through GODOT_ANDROID_KEYSTORE_RELEASE_PATH/_USER/_PASSWORD and clear them afterwards. The Gradle daemon
   keeps the export command waiting after the AAB is written: run `android/build/gradlew --stop` (JAVA_HOME = JDK 17).
   The Gradle template android/ is gitignored and comes from export_templates/4.8.stable/android_source.zip.
4. MSAA is off on Android only (project.godot msaa_3d.android=0 and the runtime guard in world.gd quality()).

## Google Play

- App «Tanchiki — Amber Valley», package com.maxsoft.tanchiki, app id 4973812125092385620, developer 5957945224586801272.
- Listing texts: store/listing.md. Graphics: store/play/ (icon512.png is AI art and is labelled so in the Console,
  feature.png, en_*/ru_* screenshots from `--autotest`/`--tour` with `--touch --high`, `--ru` for Russian).
- Declarations: no ads, no accounts, audience 13+, IARC PEGI 7 / ESRB 10+. Data safety: approximate location (country),
  app interactions and a device ID (IP hash). All are optional, encrypted in transit and not shared.
- 1.2.1 (10201) was sent as the first production release on 2026-12-13, for 178 countries.
- 1.2.2 (10202, destruction rework) and 1.2.3 (10203, bot seat in quick match, new title screen) are on the site
  first; 1.2.3 (10203) was sent to Google Play for review on 2026-12-30 (production, 100 %, notes in store/listing.md).
  Updates: a new AAB with a higher version code, then a production release with en-US/ru-RU notes.
