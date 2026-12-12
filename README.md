<a id="readme-top"></a>

[![Contributors][contributors-shield]][contributors-url]
[![Forks][forks-shield]][forks-url]
[![Stargazers][stars-shield]][stars-url]
[![Issues][issues-shield]][issues-url]
[![AGPL-3.0 License][license-shield]][license-url]



<br />
<div align="center">
  <a href="https://github.com/skfallin/riffado-ios">
    <img src="Riffado/Assets.xcassets/AppIcon.appiconset/icon.png" alt="Logo" width="80" height="80">
  </a>

<h3 align="center">Riffado for iOS</h3>

  <p align="center">
    Native read-only iPhone and iPad client for a self-hosted Riffado server.
    <br />
    <br />
    <a href="https://github.com/skfallin/riffado-ios/issues/new?labels=bug">Report Bug</a>
    &middot;
    <a href="https://github.com/skfallin/riffado-ios/issues/new?labels=enhancement">Request Feature</a>
  </p>
</div>



<details>
  <summary>Table of Contents</summary>
  <ol>
    <li>
      <a href="#about-the-project">About The Project</a>
      <ul>
        <li><a href="#built-with">Built With</a></li>
      </ul>
    </li>
    <li>
      <a href="#getting-started">Getting Started</a>
      <ul>
        <li><a href="#prerequisites">Prerequisites</a></li>
        <li><a href="#installation">Installation</a></li>
      </ul>
    </li>
    <li><a href="#usage">Usage</a></li>
    <li><a href="#roadmap">Roadmap</a></li>
    <li><a href="#contributing">Contributing</a></li>
    <li><a href="#license">License</a></li>
    <li><a href="#contact">Contact</a></li>
    <li><a href="#acknowledgments">Acknowledgments</a></li>
  </ol>
</details>



## About The Project

<p align="center">
  <img src="docs/screenshots/sign-in.png" alt="Sign in" width="250">
  <img src="docs/screenshots/list.png" alt="Recordings list" width="250">
  <img src="docs/screenshots/detail.png" alt="Recording detail" width="250">
</p>

[Riffado](https://github.com/riffado/riffado) is an open-source companion app for AI voice recorders: it syncs recordings, transcribes them and writes summaries. This app gives you the same recordings on iPhone and iPad, natively, without opening the web UI.

It is read-only and talks to the server's public API (`/api/v1`) with an API key:

* Recordings list grouped by day, with infinite scroll, pull to refresh and search
* Recording detail with summary, key points, action items and the full transcript
* Audio player with 15-second skips, playback speed, background audio and lock screen controls
* Liquid Glass on the navigation and player controls, content stays plain
* API key stored in the Keychain; the last list page is cached on disk for an instant cold start
* No third-party dependencies

<p align="right">(<a href="#readme-top">back to top</a>)</p>



### Built With

* [![Swift][Swift]][Swift-url]
* [![SwiftUI][SwiftUI]][SwiftUI-url]
* [![iOS][iOS]][iOS-url]
* [![Xcode][Xcode]][Xcode-url]

<p align="right">(<a href="#readme-top">back to top</a>)</p>



## Getting Started

The Xcode project is generated from `project.yml` with XcodeGen, so the project file always matches the sources.

### Prerequisites

* A Mac with Xcode and the iOS 26 SDK or later
* XcodeGen
  ```sh
  brew install xcodegen
  ```
* A running Riffado server reachable from your device. The `/api/v1` endpoints ship with Riffado v0.7.1 and later.

### Installation

1. Clone the repo
   ```sh
   git clone https://github.com/skfallin/riffado-ios.git
   cd riffado-ios
   ```
2. Generate the Xcode project
   ```sh
   xcodegen generate
   ```
3. Build and run the tests on a simulator
   ```sh
   xcodebuild -scheme Riffado -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build test
   ```
4. To run on a physical iPhone, set your Apple Developer team in `project.yml`, regenerate and open the project
   ```yaml
   DEVELOPMENT_TEAM: "YOURTEAMID"
   ```
   ```sh
   xcodegen generate
   open Riffado.xcodeproj
   ```
   You can also set the team in Xcode under Signing & Capabilities.

<p align="right">(<a href="#readme-top">back to top</a>)</p>



## Usage

1. In the Riffado web app, open Settings, API keys and create a key with read access. It starts with `op_`.
2. Open the app and enter your server address (for example `http://192.168.1.20:3000`) and the API key.
3. Browse recordings, open one to read the summary or transcript, and play the audio.

Notes:

* Plain `http` works for servers on your local network. iOS asks for local network access on first connect.
* To use the app away from home, the phone must reach the server: a VPN such as Tailscale, or a reverse proxy with HTTPS. Avoid plain `http` over the internet, the API key would travel unencrypted.
* Sign out (Settings tab) removes the API key and the server address from the device.
* In Debug builds, launch with the argument `-demo` to browse built-in sample data without a server. Audio playback is off in demo mode.

<p align="right">(<a href="#readme-top">back to top</a>)</p>



## Roadmap

- [x] Read-only client: sign-in, recordings list, detail, audio player, settings
- [ ] Test on a physical iPhone against a live server
- [ ] Server-side search across all recordings (needs API support)

See the [open issues](https://github.com/skfallin/riffado-ios/issues) for a full list of proposed features and known issues.

<p align="right">(<a href="#readme-top">back to top</a>)</p>



## Contributing

Contributions are welcome. If you have a suggestion, fork the repo and open a pull request, or open an issue with the label "enhancement".

1. Fork the Project
2. Create your Feature Branch (`git checkout -b feature/AmazingFeature`)
3. Run `xcodegen generate` after adding or removing files, and make sure `xcodebuild ... build test` passes
4. Commit your Changes (`git commit -m 'Add some AmazingFeature'`)
5. Push to the Branch (`git push origin feature/AmazingFeature`)
6. Open a Pull Request

<p align="right">(<a href="#readme-top">back to top</a>)</p>

### Top contributors:

<a href="https://github.com/skfallin/riffado-ios/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=skfallin/riffado-ios" alt="contrib.rocks image" />
</a>



## License

Distributed under the GNU Affero General Public License v3.0. See `LICENSE` for more information.

<p align="right">(<a href="#readme-top">back to top</a>)</p>



## Contact

Project Link: [https://github.com/skfallin/riffado-ios](https://github.com/skfallin/riffado-ios)

<p align="right">(<a href="#readme-top">back to top</a>)</p>



## Acknowledgments

* [Riffado](https://github.com/riffado/riffado), the server this app connects to, and its logo
* [XcodeGen](https://github.com/yonaskolb/XcodeGen)
* [Best-README-Template](https://github.com/othneildrew/Best-README-Template)

<p align="right">(<a href="#readme-top">back to top</a>)</p>



[contributors-shield]: https://img.shields.io/github/contributors/skfallin/riffado-ios.svg?style=for-the-badge
[contributors-url]: https://github.com/skfallin/riffado-ios/graphs/contributors
[forks-shield]: https://img.shields.io/github/forks/skfallin/riffado-ios.svg?style=for-the-badge
[forks-url]: https://github.com/skfallin/riffado-ios/network/members
[stars-shield]: https://img.shields.io/github/stars/skfallin/riffado-ios.svg?style=for-the-badge
[stars-url]: https://github.com/skfallin/riffado-ios/stargazers
[issues-shield]: https://img.shields.io/github/issues/skfallin/riffado-ios.svg?style=for-the-badge
[issues-url]: https://github.com/skfallin/riffado-ios/issues
[license-shield]: https://img.shields.io/github/license/skfallin/riffado-ios.svg?style=for-the-badge
[license-url]: https://github.com/skfallin/riffado-ios/blob/main/LICENSE
[Swift]: https://img.shields.io/badge/Swift-F54A2A?style=for-the-badge&logo=swift&logoColor=white
[Swift-url]: https://www.swift.org/
[SwiftUI]: https://img.shields.io/badge/SwiftUI-0D96F6?style=for-the-badge&logo=swift&logoColor=white
[SwiftUI-url]: https://developer.apple.com/xcode/swiftui/
[iOS]: https://img.shields.io/badge/iOS_26-000000?style=for-the-badge&logo=ios&logoColor=white
[iOS-url]: https://developer.apple.com/ios/
[Xcode]: https://img.shields.io/badge/Xcode-007ACC?style=for-the-badge&logo=xcode&logoColor=white
[Xcode-url]: https://developer.apple.com/xcode/
