# Riffado for iOS

Read-only native client for a self-hosted [Riffado](https://github.com/riffado/riffado) server. Browse recordings, play audio, read summaries and transcripts. SwiftUI, iOS 26+, no third-party dependencies.

## Run

```sh
xcodegen generate
open Riffado.xcodeproj
```

Or from the command line:

```sh
xcodebuild -scheme Riffado -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build test
```

Sign in with your server address (for example `http://192.168.1.20:3000`) and an API key (`op_...`) created in the web app under Settings, API keys. Read access is enough.

## Physical iPhone

Set your team in `project.yml` (`DEVELOPMENT_TEAM`) or in Xcode under Signing & Capabilities, then run `xcodegen generate` again. Plain http servers on the local network are allowed; iOS asks for local network access on first connect.

## Demo mode

In Debug builds, launch with the argument `-demo` to browse built-in sample data without a server. Audio playback is disabled in demo mode.

## Notes

- API key lives in the Keychain, server address in UserDefaults. Sign out clears both.
- The last list page is cached on disk for a fast cold start.
- Search covers loaded recordings only; use "Search older recordings" to page further.
- The bottom mini-player needs iOS 26.1 or later.
