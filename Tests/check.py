import pathlib, plistlib, yaml
root=pathlib.Path(__file__).resolve().parents[1]
phone=plistlib.loads((root/'Config/Phone.plist').read_bytes());car=plistlib.loads((root/'Config/Car.plist').read_bytes()); entitlement=plistlib.loads((root/'Config/Car.entitlements').read_bytes())
assert entitlement=={'com.apple.developer.carplay-video':True}
role='CPTemplateApplicationSceneSessionRoleApplication'
assert role not in phone['UIApplicationSceneManifest']['UISceneConfigurations']
assert role in car['UIApplicationSceneManifest']['UISceneConfigurations']
project=yaml.safe_load((root/'project.yml').read_text())
assert 'CODE_SIGN_ENTITLEMENTS' not in project['targets']['CastProbePhone']['settings']['base']
assert project['targets']['CastProbeCar']['settings']['base']['CODE_SIGN_ENTITLEMENTS']=='Config/Car.entitlements'
source=(root/'Sources/CarScene.swift').read_text()
assert 'supportsVideoPlayback' in source and 'item.isEnabled = supported' in source
assert 'if supported {' in source and 'guard self?.configuration?.supportsVideoPlayback == true' in source
assert 'pushTemplate' not in source and 'CPNowPlayingTemplate' not in source and 'CPWindow' not in source
assert 'defer { completion() }' in source
assert '#if CARPLAY_VIDEO' in source
workflow=yaml.safe_load((root/'.github/workflows/build.yml').read_text())
assert set(workflow[True])=={'workflow_dispatch'}
assert workflow['jobs']['build']['runs-on']=='xcode-27'
assert 'CODE_SIGNING_ALLOWED=NO' in (root/'.github/workflows/build.yml').read_text()
assert 'UNSIGNED' in (root/'.github/workflows/build.yml').read_text()
print('PASS: 12 configuration and source-policy checks; not a Swift compile test')
