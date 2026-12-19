# Captain Cast 0.1.0

A native personal iPhone and CarPlay video player, developed from the existing Cast Probe diagnostic project. It is not a copy of another app's interface or code.

## Functions

- Adaptive native iPhone/iPad interface. The player and scrolling library resize to the safe area, including non-standard screen dimensions.
- Direct HTTPS media URLs, HLS streams, and imported MP4/MOV/M4V movies. Saved items persist locally.
- Native AVPlayer playback, AirPlay route selection, transport controls, and connection diagnostics.
- Phone WebKit browser with a YouTube shortcut, back/forward navigation, native web video and AirPlay where the provider offers it, and a direct-media-link save function.
- Native CarPlay touch selection of saved media on a supported video session. The system controls video presentation and transport. There is no mouse pointer, navigation-entitlement workaround, custom parking switch or bypass of vehicle restrictions.
- Webpages and protected/provider-specific video are not extracted as AVPlayer streams. The phone browser is not projected as a free-form CarPlay browser.

## Build

This existing public repository contains generic source only. No personal media, accounts, signing certificates, provisioning profiles, or device identifiers are committed or uploaded.

Use GitHub Actions, run **Captain Cast macOS build and test**, and select the current branch. The job uses the standard xcode-27 macOS runner. It compiles both original bundle IDs, compiles and tests the media library, chooses iOS 27.4 + iPhone Duo if present, runs UI tests including a real YouTube gesture, and uploads an evidence bundle. Read simulator-selection.json and test logs rather than assuming hardware or runtime matches. Browser playback is verified only if a real video element advances after a normal user gesture.

Two builds:
- CastProbePhone: iPhone/iPad, iOS 18 or later, no CarPlay capability.
- CastProbeCar: iPhone/iPad and native CarPlay video, iOS 27 or later, requires the approved video entitlement `com.apple.developer.carplay-video`.

Both IPAs are explicitly UNSIGNED and not installable as delivered. A compatible Apple Developer signature and provisioning profile are necessary for device delivery. CarPlay testing also needs a profile which includes the approved video entitlement; a generic personal signing profile does not grant it. Do not upload signing profiles to this public repository.

## Device acceptance

1. Install the correctly signed app on the actual iPhone Duo running iOS 27.4. Verify outer/inner displays, orientation changes, input and touch targets.
2. Play a direct HTTPS video, an imported file and a public YouTube video on the phone. Verify start, pause, resume, seeking and route selection.
3. Connect CarPlay. Check the Status tab for the actual receiver capability. Verify scene connection, touch list selection, native controls and reconnect.
4. Where video is not supported by the active session, do not use a different entitlement or emulate a video-capable receiver. The platform and receiver control the available presentation.
5. Repeat on each actual receiver. Record logs and results. A successful simulator build does not verify these device operations.

Linux static checks: `python3 Tests/check.py`. Swift tests and actual Xcode compilation run in the macOS job. The workflow reports the available runtime and hardware instead of claiming unavailable Duo hardware was tested.
