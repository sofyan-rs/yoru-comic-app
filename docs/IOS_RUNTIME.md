# Mihon extensions on iOS: plan

Status: **planned, nothing built yet** (written 2026-12-28). Work happens on a Mac. How Mihon works on the other platforms: [ARCHITECTURE.md](ARCHITECTURE.md) §8.9.

## 1. Goal and scope

Run Mihon extensions on the device in the **sideloaded IPA** (AltStore, SideStore).

- **Not in store builds.** With `STORE_BUILD=true` neither the JVM nor its bridge may be in the binary. App Review Guideline 2.5.2 forbids downloading code that adds or changes features; having no JIT does not change that.
- JS extensions keep working as they do now.
- Ids, slugs, chapter numbers and filters stay identical to Android and the desktops, so synced bookmarks and history keep matching.

## 2. Decision

**The JVM comes from [oneechan-runtime](https://github.com/leros1337/oneechan-runtime); the extension host is Yoru's own.**

| Part | Source |
|---|---|
| OpenJ9 for iOS (static, interpreter only), patches, build scripts | oneechan-runtime `jvm-ios/` |
| Extension host (`MihonHost`, `Contract`, `Filters`, `Slugs`, …) | Yoru: `android/mihon` + `desktop/mihon-host` |
| JNI shim (C / Swift) | New: Oneechan's shim (`OneechanJVM`) is in its app, not in the public repo |
| Kotlin / Java side of bitmaps, WebView, JavaScriptCore, app networking | Adapt from oneechan-runtime `extension-host/` |

Oneechan's host speaks another protocol (`source.popular`, `source.mangaUpdate`, …). Using it would mean translating every id, slug, filter, preference and error in Dart, and maintaining two hosts. It is used as is in phase 0 only, and is the fallback if Yoru's host cannot run on OpenJ9.

Pin commit `fdcc5bda19817787727caaf45ad318e3d62724b7`. `arutkayb/mihon-runtime` is a fork of the same code; use the original.

```
MihonSource / image caches / MihonInstaller ─► MihonHost.platform
   iOS: EmbeddedMihonHost ─► channel yoru/mihon ─► MihonBridge.swift ─► yoru_jvm.c
                                                                          │ JNI
                                    MihonHost (Kotlin) ◄─ EmbeddedMain ◄──┘ OpenJ9, in the app's process
```

## 3. What is known, and what is not

From oneechan-runtime's README (their app and host, M4 Pro, iOS 27 simulator; not measured by us):

| | |
|---|---|
| Executable size | +9.4 MB |
| `jre/` / host jar | 92 MB / 71 MB, unpacked |
| JVM and host ready | 0.53 s |
| JVM + host footprint after start | 35 MB |
| Whole app, peak resident | **660 MB** |
| Full JVM build | about 40 min |

Not known, and what phase 0 answers:
- Behaviour on a real device: the README says it had not been run on one.
- Whether it builds for iOS 16, Yoru's minimum. `IOS_MIN` is a variable of `build-openj9-ios.sh`; the default is 26.0.
- Memory together with Flutter and page translation (ONNX Runtime).

## 4. Before starting

- [ ] Apple silicon Mac, Xcode with the iOS SDK. Their build used Xcode 27.1; another version may need patch changes.
- [ ] CMake (Homebrew). JDK 21 for their Gradle build, JDK 17 for `desktop/mihon-host`.
- [ ] An iPhone, ideally the oldest supported one, and an Apple ID to sign with. **Phase 0 cannot pass on a simulator alone.**
- [ ] Flutter 3.50.x, and `flutter build ios --release --no-codesign` works before any change.
- [ ] Branch `feat/ios-mihon-runtime`.

## 5. Phase 0: does it work at all?

Throwaway code. No changes to Yoru's app yet.

### 0.1 Build the JVM

```bash
git clone --recurse-submodules https://github.com/leros1337/oneechan-runtime.git
cd oneechan-runtime
git checkout fdcc5bda19817787727caaf45ad318e3d62724b7
git submodule update --init --recursive

cd jvm-ios
./fetch-openj9.sh
./build-openj9-macos.sh                          # also the JDK that jlinks the iOS image
IOS_MIN=16.0 ./build-openj9-ios.sh iphonesimulator
IOS_MIN=16.0 ./build-openj9-ios.sh iphoneos

export JAVA_HOME=$(/usr/libexec/java_home -v 21)
EMBEDDED_DIR="$PWD/work/openj9-embedded" ./package.sh
```

If 16.0 fails, try 17.0, then 26.0, and write down why. `configure` runs only once per platform: before changing `IOS_MIN`, move `work/openj9-jdk21/build/ios*-aarch64-openj9-release` and `work/openj9-ios` away.

Output in `work/openj9-embedded`: `jre/`, `host/oneechan-host.jar`, `jvm.xcconfig`, `licenses/`.

### 0.2 Boot the VM in the simulator

```bash
xcrun simctl list devicetypes          # pick one
xcrun simctl create OpenJ9-iPhone17 "iPhone 17"
./smoke-openj9-ios.sh iphonesimulator vm
```

This also fails if the VM maps executable memory. The script's `host` mode needs Oneechan's private shim, so it does not work for us.

### 0.3 Minimal shim and test app

A small Xcode app that boots their host and reads from one extension. `jvm-ios/smoke/host_smoke.c` shows the whole start sequence.

1. Bundle `jre/` and the host jar as folder resources; link with `jvm.xcconfig` (`OTHER_LDFLAGS = $(inherited) $(JVM_LDFLAGS)`, `DEAD_CODE_STRIPPING = NO`).
2. On a dedicated thread with a large stack, call `JNI_CreateJavaVM` with `-Djava.home`, `-Djava.class.path`, `-Djava.io.tmpdir`, `-Duser.home`, `-Xmx512m`, `-Djava.awt.headless=true`, `-Dfile.encoding=UTF-8`, then each line of `jre/lib/oneechan-jvm.options` with `${cacheDir}` and the like filled in.
3. Find `oneechan/host/embedded/EmbeddedBridge` and register its natives:

   | Java to app | Signature |
   |---|---|
   | `complete(requestId, response)` | `(J[B)V` |
   | `emit(event)` | `([B)V` |
   | `fetch(id, meta, body)` | `(J[B[B)V` |
   | `fetchCancel(id)` | `(J)V` |

   | App to Java | Signature |
   |---|---|
   | `start(config)`: null, or an error message | `([B)Ljava/lang/String;` |
   | `call(requestId, request)` | `(J[B)V` |
   | `fetchResult(id, meta, body)` | `(J[B[B)V` |

4. `fetch` must work: their embedded host sends all extension HTTP through the app. Answer it with `URLSession`; `contract/fixtures/net_fetch_*.json` show the metadata (the body is passed beside it, not as `bodyBase64`).
5. Call `host.hello`, `host.init` (`{"nativeNet":true}`), `repo.add`, `ext.listAvailable`, `ext.install`, `source.list`, `source.popular`, `source.mangaUpdate`, `source.pages`, `source.fetchImage`. Parameters: `contract/fixtures/` and `Protocol.kt`.

Leave the CoreGraphics and JavaScriptCore natives out: the host then reports them as unavailable.

### 0.4 Gate

Measure a **Release** build on the iPhone, not attached to the debugger. The limits are our starting proposal; change them here if the measurements give a reason to.

| Check | Pass | Result |
|---|---|---|
| Boots on the device, 10 cold starts | no crash | |
| Host ready | under 3 s | |
| Popular list, on Wi-Fi | under 5 s | |
| Pages of a chapter | under 5 s | |
| `phys_footprint` after 10 chapters | under 400 MB, not growing | |
| 5 min in the background, then a call | answers | |
| Lowest iOS version that links and runs | 16.0 | |

- **All pass:** phase 1.
- **Only the iOS version fails:** ship a second IPA for newer iOS rather than raising the minimum for everyone.
- **Memory or speed fails:** try a lower `-Xmx` and stop. Do not start phase 1 on hope.

## 6. Phase 1: Yoru's host as a library

In `desktop/mihon-host`, testable on any desktop without an iPhone.

- [ ] New Gradle module `:embedded`, compiling the same shared `android/mihon` sources as `:host`, plus `ApkLoader`, `BytecodeEditor`, `InlinedConstructors` and `CompatSettings`.
- [ ] Move the setup in `Main.kt` (`setUp`, `startMainThread`) somewhere both can use.
- [ ] `EmbeddedMain`: `start(config)`, `call(id, request)`, `image(id, url)`. Same methods and error fields as `LineServer` (`message`, `status`, `verifyUrl`, `verifyAgent`), and `setDns`.
- [ ] Keep out of it:
  - `exitProcess`: it would end the whole app. Failures are returned.
  - `StdoutGuard`: needs Java 17's `jdk.incubator.foreign`, which Java 21 does not have.
  - `CefRuntime` and JCEF. A WebView fails with a clear message until phase 4.
  - `LineServer`; `AppBrowserCheck` gets a version that returns null, so a check becomes `Challenge`.
- [ ] Keep the Java 17 toolchain: OpenJ9 21 runs its bytecode.
- [ ] Recompute the jlink modules from our jar with `jdeps`; start from `runtimeModules` in `host/build.gradle.kts` without `jdk.incubator.foreign`, and keep `jdk.crypto.ec` for TLS.
- [ ] Run it on desktop OpenJ9 (`jvm-ios/work/semeru21`) with the options from `openj9.options`.
- [ ] **Parity test:** the same calls to `:host` and `:embedded` give the same JSON for `browse`, `series`, `chapters`, `chapter`, `features`.

## 7. Phase 2: bridge and Dart

**iOS** (`ios/Runner/Mihon/`)
- [ ] `yoru_jvm.c/.h`: start, call, image, callbacks. Attach and detach threads, free local references, clear Java exceptions.
- [ ] `MihonBridge.swift`: channel `yoru/mihon` with the calls Android has (`supported`, `start`, `handle`, `image`, `setDns`). Reply on the main thread; send images as `FlutterStandardTypedData`, not base64.
- [ ] Start the JVM on the first Mihon call, never at launch. A process gets one JVM: after a failed start, ask the user to restart the app.
- [ ] On a memory warning, drop caches and unload idle extensions.

**Linking**
- [ ] Optional include in `ios/Flutter/Debug.xcconfig` and `Release.xcconfig`: `#include? "../Embedded/yoru-jvm.xcconfig"`, which adds `JVM_LDFLAGS` and defines `YORU_JVM`. Bridge code is inside `#if YORU_JVM`; without the file, `supported` answers false.
- [ ] Check that the CocoaPods linker flags survive, and that `jvm.xcconfig` holds no absolute paths from the build machine.
- [ ] Check that stripping keeps the symbols the JVM looks up at run time (`JNI_CreateJavaVM`, `JNI_OnLoad_*`, `Java_*`). A Debug build does not show this problem.
- [ ] `ios/Embedded/` goes into `.gitignore`.

**Dart**

| File | Change |
|---|---|
| `core/source/mihon_host.dart` | `MihonHost.platform` returns the new `EmbeddedMihonHost` on iOS; false in store builds |
| `core/source/mihon_process_host.dart` | `MihonRuntime` gets an iOS entry. It has no `bin/java` and needs no `chmod`; keep `ProcessMihonHost` off iOS |
| `core/network/dns_setting.dart` | iOS sends `setDns` over the channel. Today `MihonRuntime.platform` decides between process and channel, so an iOS entry there would pick the wrong one |
| `core/source/extension_manager.dart` | `mihonRepoUnsupportedIos` only when the host is not available |
| `core/presentation/widgets/mihon_download_pill.dart` | Shows the iOS runtime download too |

`MihonRepo.preferJar` is already true on iOS: signed jars avoid dex2jar. "Verify in WebView" with `setCookies` should work as on the desktops; make sure the User-Agent is the same on both sides.

## 8. Phase 3: ship it

- [ ] **The VM is linked into the app; the JRE and host jars are downloaded** on the first Mihon install, like the desktop runtime: release asset, pinned SHA-256, progress pill. They are data and Java bytecode; no native library may be in the zip, since iOS will not load one.
- [ ] Exclude the runtime folder from iCloud backup.
- [ ] The linked VM and the downloaded JRE must come from the same build: one version number for both, checked before starting.
- [ ] Workflow `mihon-ios-runtime.yml` (macOS): builds the JVM and publishes the static library, the JRE + host zip and checksums under a tag of its own. `release.yml` downloads the pinned library instead of building it each time.
- [ ] Store guard: a `STORE_BUILD=true` build **fails** if `ios/Embedded/` is present or the binary contains JVM symbols or strings. Test it on a build that does contain them.
- [ ] Licences: OpenJ9 and OMR (Apache-2.0), OpenJDK class library (GPL-2.0 with Classpath Exception: offer the source with our patches), Suwayomi and Oneechan files (MPL-2.0: keep headers, publish changes). Update `desktop/mihon-host/NOTICE.md` and the in-app licences.
- [ ] Update ARCHITECTURE §1, §8.2 and §8.9, CONTRIBUTION, the README and the iOS text in `release.yml` ("Mihon extensions don't run on iOS").

The first release is marked **experimental**.

## 9. Phase 4: native replacements

Phase 3 can ship without these, as long as unsupported extensions fail with a clear message.

| Part | Today | On iOS | Priority |
|---|---|---|---|
| Bitmaps (`android.graphics`) | AWT, ImageIO | CoreGraphics / ImageIO; Java side from their `NativeGraphics`. Needed to unscramble pages | 1 |
| Zstd | `okhttp-zstd`, native code | A pure Java decoder; until then do not advertise zstd. Check extensions that decompress it themselves | 1 |
| Networking | OkHttp with Java TLS | Keep it if fast enough and not blocked by Cloudflare; else `URLSession` as in their `BinaryNativeNet`. `SessionProxy` then covers DoH on iOS 17+ | 2 |
| WebView | JCEF | WKWebView; see their `AppWebView`, `RpcWebViewHost` | 2 |
| QuickJs | Rhino (Java, works) | JavaScriptCore if Rhino is too slow | 3 |
| SQLite | `sqlite-jdbc`, native code | Only if an extension turns out to need it | 3 |

## 10. Test before release

- [ ] At least 10 extensions: plain HTML, JSON API, Cloudflare, scrambled pages, WebView, login, multi-language, preferences, jar and APK-only.
- [ ] Install, update, uninstall; an app update keeps extensions and their settings.
- [ ] A library synced from Android opens the same comics and chapters.
- [ ] Reader and page translation with a Mihon source, watching memory.
- [ ] Background and resume, no network, DoH on and off.
- [ ] Fresh install from the release IPA through AltStore and SideStore.
- [ ] Store build: no JVM in it, Mihon repos refused.

## 11. Risks

| Risk | Answer |
|---|---|
| iOS kills the **whole app** for memory, not just the host | Lazy start, small heap, unload idle extensions; gate in phase 0 |
| A native JVM crash takes the app down | Keep `-Xrs:sync`, so iOS writes the crash report |
| No iOS 16 build | Separate IPA for newer iOS |
| OpenJ9 patches break with a new Xcode | Pin Xcode in CI, reuse the published library |
| Upstream disappears or changes | Mirror the pinned commit |
| Repos with APKs only: dex2jar output may be rejected | `-Xverify:none` may help; test, else say so in the app |

Known limits: downloads pause when iOS suspends the app (`httpUrl` stays null), and there is no JIT, so heavy extensions are slower than on Android.

## 12. Log

Decisions and measurements, newest first.

| Date | Device, iOS, Xcode | What | Result |
|---|---|---|---|
| | | | |
