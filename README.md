# Cast Probe 0.1

Original diagnostic player for personal parked use. This is not a clone of either comparison app. No data from the diagnostic archive is included.

- Phone target: HTTPS AVPlayer playback, native AirPlay route picker, local status log and manual share.
- Car target: video-only entitlement, supported non-window scene and system-managed video presentation. Disables the test row if the session reports no native video support. Does not push CPNowPlayingTemplate, use a navigation entitlement, or override vehicle restrictions.
- Source is prepared on Linux. No compilation/signing or actual iPhone install is claimed.
- On an authorized GitHub repository, manually run the compile workflow with the standard xcode-27 runner. The resulting unsigned IPA cannot be installed without a valid signature and provisioning profile. Private runner usage may cost money; verify quota or approve publication of the generic source first.
- The phone-only target does not need a CarPlay entitlement. The Car target requires Apple-approved video capability in its own App ID and profile. Paying membership does not guarantee approval.
- Test the phone player and native output first. In a parked vehicle, if the signed Car target reports supportsVideoPlayback=false, record that and stop the native video test. No alternative entitlement is used.

Static checks on Linux: `python3 Tests/check.py`. Xcode build and device behavior remain unverified.
