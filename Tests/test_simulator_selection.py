from select_simulator import select
def device(name,udid):
    return {'isAvailable':True,'name':name,'udid':udid}
data={'devices':{
    'com.apple.CoreSimulator.SimRuntime.iOS-27-2': [device('iPhone 18 Pro Max','standard')],
    'com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4': [device('iPhone Duo','duo')],
    'com.apple.CoreSimulator.SimRuntime.iOS-27-1': [device('iPhone Duo','old')],
}}
assert select(data)['udid']=='duo'
assert select(data)['runtime']=='27.2'
assert not select(data)['exact_iOS_27_4']
data['devices']['com.apple.CoreSimulator.SimRuntime.iOS-27-4-iPhone19-4']=[device('iPhone Duo','exact')]
assert select(data)['udid']=='exact'
assert select(data)['exact_iOS_27_4']
print('PASS: standard, Duo-specific runtime identifier and exact iOS 27.4 selection')
