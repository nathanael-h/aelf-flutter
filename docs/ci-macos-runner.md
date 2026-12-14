# Self-hosted CI on the Mac mini (GitLab + Tart)

By default, every CI job runs on a self-hosted Mac mini (Apple silicon), in a throwaway macOS virtual machine created with [Tart](https://tart.run). GitLab's shared Linux runners are a fallback, used only on demand when the Mac is down.

| Pipeline | Where the jobs run | How to start it |
| --- | --- | --- |
| `RUNNER=mac` (default) | The Mac mini: project runner `mac-tart`, tags `macos`, `aelf`, image `aelf-ios` | Every push / merge request, as usual |
| `RUNNER=gitlab` (fallback) | GitLab's shared runners: `saas-linux-small-amd64` / `saas-linux-medium-amd64`, image `ghcr.io/adrianjagielak/flutter:$FLUTTER_VERSION` | **Build → Pipelines → Run pipeline**, pick the branch, set `RUNNER` to `gitlab` |

`build-ios` and `deploy-ios` need Xcode and always run on the Mac, whatever `RUNNER` says.

---

## How it fits together

```
GitLab (project runner "mac-tart", tags: macos, aelf)
  └── gitlab-runner on the Mac (launchd agent, ~/.gitlab-runner/config.toml)
        └── custom executor: gitlab-tart-executor
              ├── prepare  → tart clone aelf-ios <tmp-vm> ; tart run ; wait for SSH
              ├── run      → job script over SSH, as user admin, inside the VM
              └── cleanup  → tart stop + delete <tmp-vm>
```

- **One VM per job.** Each job gets a fresh clone of the `aelf-ios` image, deleted at the end. Nothing persists between jobs. Clones are copy-on-write (APFS), so they start in seconds and take almost no extra disk.
- **Two jobs at a time** (`limit = 2`, `concurrent = 2`). macOS lets one host run at most two macOS VMs at once, so this is the ceiling. Other jobs wait for a free slot.
- **The runner is a project runner.** It is registered for this project only (Settings → CI/CD → Runners), and only runs jobs tagged `aelf` (and `macos`). Untagged jobs are not picked up.

### How `.gitlab-ci.yml` switches between the two

The jobs take their image and tags from variables: `JOB_IMAGE`, `TAG_SMALL`, `TAG_MEDIUM`. Their defaults point at the Mac (`aelf-ios`, `aelf`). The first `workflow:rules` entry matches when `RUNNER == "gitlab"`, and overrides them with the GitLab image and the `saas-linux-*` tags. `RUNNER` is a prefilled variable with `options`, so the **Run pipeline** form shows it as a drop-down list.

The job scripts are the same on both:

- `. scripts/ci_flutter_env.sh` puts Flutter `$FLUTTER_VERSION` on `PATH`. On the Mac it runs `fvm use`; in the Linux image Flutter is already there.
- `scripts/ci_integration_tests.sh <files>` (no CI job calls it any more; run it by hand) picks the desktop target the host can drive:
  - **macOS**: device `macos`. The VM has no signing certificate, so the script signs the app ad hoc ("Sign to Run Locally") through `FLUTTER_XCODE_*` variables, which Flutter passes to xcodebuild as build settings. The project files are not touched.
  - **Linux**: installs the GTK toolchain, then device `linux` under Xvfb.

To send every pipeline to GitLab for a while (the Mac is away for days), set `RUNNER = gitlab` as a project variable in **Settings → CI/CD → Variables**, and delete it when the Mac is back. The `saas-linux-*` tags are used only by GitLab's own runners: no runner on the Mac carries them.

### Why not Linux containers on the Mac

An earlier setup ran the Linux jobs on the Mac in arm64 Linux containers (Apple `container` + socktainer, behind the `saas-linux-*` tags). It was dropped:

- Google ships the Android build tools (`aapt2`, the NDK) for Linux only for x86_64, and Flutter ships the Android release compiler (`gen_snapshot`) for Linux only for x86_64. An APK cannot be built on arm64 Linux. `flutter build apk` blocks in Gradle until the job times out.
- Sharing the `saas-linux-*` tags with GitLab's runners meant no control over where a job ran: arm64 or x86_64, Mac or GitLab.
- socktainer needed an unreleased (HEAD) build to work with `gitlab-runner` at all.

macOS VMs avoid all three: Google and Flutter ship every tool natively for Apple silicon, and the Mac has its own tags.

## The `aelf-ios` image

`aelf-ios` is a local Tart VM derived from Cirrus Labs' `ghcr.io/cirruslabs/macos-golden-gate-xcode:latest`. That base already includes:

- Xcode, Homebrew and CocoaPods (via rbenv);
- OpenJDK 17;
- the Android SDK in `~/android-sdk`, with `ANDROID_HOME` set in `~/.zprofile` and the licences accepted;
- the Tart guest agent;
- a logged-in desktop session, which the macOS integration tests need to open the app's window.

On top of it, `aelf-ios` adds:

| What | Why |
| --- | --- |
| `fvm` (Homebrew, tap `leoafarias/fvm`) | `scripts/ci_flutter_env.sh` runs `fvm use $FLUTTER_VERSION` |
| Flutter `$FLUTTER_VERSION` in fvm's cache (`~/fvm/versions/`), with `precache --ios` | The usual version is already there: no SDK download at the start of every job |
| The Android SDK packages Gradle installs on first build (platforms 35 and 36, NDK 28.2, CMake 3.22.1) and a warm `~/.gradle` cache (~3.7 GB) | Otherwise every `build-android` job downloads them again |
| Git Credential Manager disabled (`git config --global --unset-all credential.helper`) | Otherwise git tries the macOS keychain and logs `fatal: Interaction with the Security Server is not allowed` |
| Flutter analytics disabled | Keeps CI output clean |

The VM login is `admin` / `admin`, the Cirrus Labs default. The executor uses it over SSH. The VM is only reachable from the host. The image takes about 99 GB on disk.

> fvm can download any Flutter version when it is needed. If `FLUTTER_VERSION` in `.gitlab-ci.yml` is changed and the image is not updated, the jobs still work, but each one spends a few minutes downloading the SDK. Update the image (next section) to avoid that.

## Updating the image

Do this when `FLUTTER_VERSION` changes in `.gitlab-ci.yml`, when the Android Gradle plugin is upgraded, or for a new Xcode/macOS. Run it on the Mac host, with no job running (the runner clones `aelf-ios` when a job starts). Work on a copy and swap it in, so a broken update never reaches CI:

```bash
tart clone aelf-ios aelf-ios-new
```

```bash
tart run aelf-ios-new --no-graphics &
```

### New Flutter version

```bash
tart exec aelf-ios-new zsh -lc 'fvm install 3.50.1 --setup && fvm spawn 3.50.1 precache --ios && fvm spawn 3.50.1 doctor'
```

Optionally, remove versions that are no longer used, to keep the image small (about 2.5 GB per version):

```bash
tart exec aelf-ios-new zsh -lc 'fvm list; fvm remove 3.41.6'
```

### Warm the Android build (new Flutter or Android Gradle plugin)

A real build installs the SDK packages Gradle asks for and fills `~/.gradle`. The project is public, so the VM can clone it without credentials:

```bash
tart exec aelf-ios-new zsh -lc 'git clone -q --depth 1 https://gitlab.com/nathanael2/aelf-flutter.git ~/aelf-warm && cd ~/aelf-warm && fvm use 3.50.1 -f && fvm flutter pub get && fvm flutter build apk'
```

```bash
tart exec aelf-ios-new zsh -lc 'cd ~/aelf-warm && android/gradlew -p android --stop; rm -rf ~/aelf-warm ~/.gradle/daemon'
```

### Swap it in

```bash
tart stop aelf-ios-new
```

```bash
tart rename aelf-ios aelf-ios-old && tart rename aelf-ios-new aelf-ios
```

Once a pipeline (with `build-android`) has passed:

```bash
tart delete aelf-ios-old
```

### New Xcode / macOS (rebuild from a newer base)

```bash
tart pull ghcr.io/cirruslabs/macos-golden-gate-xcode:latest
```

```bash
tart clone ghcr.io/cirruslabs/macos-golden-gate-xcode:latest aelf-ios-new
```

```bash
tart run aelf-ios-new --no-graphics &
```

```bash
tart exec aelf-ios-new zsh -lc 'git config --global --unset-all credential.helper; export HOMEBREW_NO_AUTO_UPDATE=1; brew tap leoafarias/fvm && brew install fvm && fvm install 3.50.1 --setup && fvm spawn 3.50.1 --disable-analytics && fvm spawn 3.50.1 precache --ios && fvm spawn 3.50.1 doctor'
```

Then warm the Android build and swap it in (above). Check that the new base still ships the Android SDK (`tart exec aelf-ios-new zsh -lc 'echo $ANDROID_HOME; ls $ANDROID_HOME'`). If it does not, install it with `brew install --cask android-commandlinetools` and `sdkmanager`, and set `ANDROID_HOME` in `~/.zprofile`. For a newer base image (for example a new macOS name), add it to `--allow-image` in the runner config if jobs refer to it by name.

### Trying a change in a throwaway VM

To check a CI change before pushing it, clone the image, run the job's commands in the clone, then delete it:

```bash
tart clone aelf-ios aelf-test && tart run aelf-test --no-graphics &
```

```bash
tart exec aelf-test bash -lc 'git clone -q --depth 1 https://gitlab.com/nathanael2/aelf-flutter.git p && cd p && export FLUTTER_VERSION=3.50.1 && . scripts/ci_flutter_env.sh && flutter pub get && scripts/ci_integration_tests.sh integration_test/app_launch_test.dart'
```

```bash
tart stop aelf-test; tart delete aelf-test
```

## Runner configuration on the Mac

| Path | Content |
| --- | --- |
| `~/.gitlab-runner/config.toml` | The live runner config: GitLab URL, runner token (secret, never commit it), custom executor |
| `~/.gitlab-runner/tart-template.toml` | Template used by `gitlab-runner register --template-config` to recreate the runner |
| `~/Library/LaunchAgents/gitlab-runner.plist` | launchd agent that runs `gitlab-runner run` at login and restarts it if it stops |
| `~/gitlab-runner.err.log` | Runner logs |

`config.toml` (token omitted):

```toml
concurrent = 2

[[runners]]
  name = "mac-tart"
  limit = 2
  request_concurrency = 2
  url = "https://gitlab.com"
  executor = "custom"
  builds_dir = "/Users/admin/builds"   # inside the VM
  cache_dir = "/Users/admin/cache"     # inside the VM
  [runners.custom]
    config_exec = "/opt/homebrew/bin/gitlab-tart-executor"
    config_args = ["config"]
    prepare_exec = "/opt/homebrew/bin/gitlab-tart-executor"
    prepare_args = ["prepare",
      "--default-image", "aelf-ios",
      "--allow-image", "aelf-ios",
      "--allow-image", "golden-gate-xcode",
      "--allow-image", "ghcr.io/cirruslabs/macos-*"]
    run_exec = "/opt/homebrew/bin/gitlab-tart-executor"
    run_args = ["run"]
    cleanup_exec = "/opt/homebrew/bin/gitlab-tart-executor"
    cleanup_args = ["cleanup"]
```

- Executor paths are absolute because the launchd agent's `PATH` does not include `/opt/homebrew/bin`.
- The runner reloads `config.toml` by itself when the file changes.
- A job's `image:` names the Tart VM to clone. Only the names matched by `--allow-image` are accepted; jobs without `image:` get `aelf-ios`.

### Installing from scratch (new Mac)

1. Install the tools:
   ```bash
   brew install cirruslabs/cli/tart cirruslabs/cli/gitlab-tart-executor gitlab-runner
   ```
2. Build the `aelf-ios` image (see "New Xcode / macOS" above, cloning straight to `aelf-ios`, then "Warm the Android build").
3. In GitLab, go to **Settings → CI/CD → Runners → New project runner**. Set the tags to `macos,aelf` and leave "Run untagged jobs" unchecked. Copy the `glrt-…` token.
4. Register, using the config above saved as `~/.gitlab-runner/tart-template.toml`:
   ```bash
   gitlab-runner register --non-interactive --url https://gitlab.com --token glrt-XXXX --executor custom --description mac-tart --template-config ~/.gitlab-runner/tart-template.toml --config ~/.gitlab-runner/config.toml
   ```
   Then set `concurrent = 2`, `limit = 2` and `request_concurrency = 2` in `config.toml`.
5. Install and load the launchd agent:
   ```bash
   gitlab-runner install --config ~/.gitlab-runner/config.toml --working-directory ~
   ```
   ```bash
   launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/gitlab-runner.plist
   ```

### Day-to-day commands

| Task | Command |
| --- | --- |
| Is the service running? | `launchctl print gui/$(id -u)/gitlab-runner \| grep -E 'state\|pid'` |
| Start it (not loaded) | `launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/gitlab-runner.plist` |
| Restart it | `launchctl kickstart -k gui/$(id -u)/gitlab-runner` |
| Check the runner can reach GitLab | `gitlab-runner verify --config ~/.gitlab-runner/config.toml` |
| Logs | `tail -f ~/gitlab-runner.err.log` |
| List VMs (job VMs show while a job runs) | `tart list` |
| Project runners and their state | `glab api "projects/nathanael2%2Faelf-flutter/runners?type=project_type"` |
| Free Homebrew disk space | `brew cleanup -s --prune=all` |

## Troubleshooting

- **Jobs stuck in "pending"**: the Mac is off, asleep, or the runner is not running. Check the runner is online in GitLab and the launchd agent is running. If the Mac stays down, run the pipeline with `RUNNER=gitlab`.
- **`zsh: command not found: fvm`** or **`flutter: command not found`**: the job ran on an image without fvm (`golden-gate-xcode`, or an explicit `image:`), or it skipped `. scripts/ci_flutter_env.sh`.
- **`FLUTTER_VERSION must be set`**: `scripts/ci_flutter_env.sh` was sourced outside CI. Export `FLUTTER_VERSION` first.
- **`No signing certificate "Mac Development" found`**: a macOS build ran without the ad hoc signing variables (`FLUTTER_XCODE_CODE_SIGN_IDENTITY=-`, `FLUTTER_XCODE_CODE_SIGN_STYLE=Manual`, `FLUTTER_XCODE_DEVELOPMENT_TEAM=`), which `scripts/ci_integration_tests.sh` and the pre-push hook set.
- **`fatal: Interaction with the Security Server is not allowed`**: harmless, the checkout still succeeds. It means Git Credential Manager is still enabled in the image (see the image table above).
- **"Could not find service gitlab-runner"** from `launchctl`: the agent is not loaded. Run `launchctl bootstrap …` (above).
- **Image not allowed**: the job's `image:` is not matched by any `--allow-image` pattern. On the Mac, `JOB_IMAGE` must be a Tart VM name (`aelf-ios`), not a Docker image.
