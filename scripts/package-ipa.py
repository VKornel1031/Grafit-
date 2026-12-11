#!/usr/bin/env python3
"""Package and verify an unsigned, device-only IPA from an actual Xcode archive."""
import hashlib,json,plistlib,struct,subprocess,zipfile
from pathlib import Path
root=Path(__file__).resolve().parents[1]
app=root/'build/Grafit.xcarchive/Products/Applications/Grafit.app'
out=root/'dist';out.mkdir(exist_ok=True)
assert app.is_dir(), 'Xcode did not produce the application archive'
info=plistlib.loads((app/'Info.plist').read_bytes())
assert info['CFBundleIdentifier']=='hu.grafit'
assert info['CFBundleShortVersionString']=='4.0.0' and info['CFBundleVersion']=='35'
assert info['GrafitBuildChannel']=='Developer version'
assert info['DTPlatformName']=='iphoneos', 'A simulator build cannot be packaged as a device IPA'
assert info.get('UILaunchStoryboardName')=='LaunchScreen', 'Modern screen sizing requires the launch screen configuration'
assert (app/'LaunchScreen.storyboardc').is_dir(), 'Compiled launch storyboard is missing from the application'
assert (app/'PlugIns/GrafitWidgets.appex').is_dir(), 'Widget extension is missing'
products=[]
for bundle in [app,app/'PlugIns/GrafitWidgets.appex']:
    metadata=plistlib.loads((bundle/'Info.plist').read_bytes())
    binary=bundle/metadata['CFBundleExecutable'];data=binary.read_bytes()
    assert struct.unpack_from('<I',data)[0]==0xfeedfacf, f'Expected a thin Mach-O device executable: {binary}'
    assert struct.unpack_from('<I',data,4)[0]==0x0100000c, 'Expected arm64 architecture'
    offset=32;platform=None
    for _ in range(struct.unpack_from('<I',data,16)[0]):
        command,size=struct.unpack_from('<II',data,offset)
        if command==0x32:platform=struct.unpack_from('<I',data,offset+8)[0]
        offset+=size
    assert platform==2, f'Expected iOS device platform, got {platform}'
    assert not (bundle/'embedded.mobileprovision').exists(), 'This workflow promises an unsigned IPA'
    products.append({'bundleIdentifier':metadata['CFBundleIdentifier'],'executable':binary.name,'architecture':'arm64','platform':'iOS','minimumOS':metadata.get('MinimumOSVersion')})
stage=root/'build/ipa-staging/Payload';stage.mkdir(parents=True,exist_ok=True)
subprocess.run(['/usr/bin/ditto',str(app),str(stage/'Grafit.app')],check=True)
ipa=out/'grafit-4.0.0-ios-developer-unsigned.ipa'
if ipa.exists():ipa.unlink()
subprocess.run(['/usr/bin/zip','-qry',str(ipa),'Payload'],cwd=stage.parent,check=True)
with zipfile.ZipFile(ipa) as archive:
    assert archive.testzip() is None
    assert any(p.startswith('Payload/Grafit.app/LaunchScreen.storyboardc/') for p in archive.namelist()), 'Launch storyboard is missing from the IPA'
    for product in products:
        bundle='Payload/Grafit.app' if product['bundleIdentifier']=='hu.grafit' else 'Payload/Grafit.app/PlugIns/GrafitWidgets.appex'
        assert bundle+'/'+product['executable'] in archive.namelist()
digest=hashlib.sha256(ipa.read_bytes()).hexdigest()
(out/'SHA256SUMS.txt').write_text(f'{digest}  {ipa.name}\n')
report={'version':'4.0.0','build':'35','badge':info['GrafitBuildChannel'],'signed':False,'requiresSigningBeforeInstallation':True,
    'bundleIdentifier':info['CFBundleIdentifier'],'products':products,'ipa':ipa.name,'bytes':ipa.stat().st_size,'sha256':digest,
    'commit':subprocess.check_output(['git','rev-parse','HEAD'],cwd=root,text=True).strip(),
    'xcode':(out/'xcode-version.txt').read_text().strip(),'simulatorUsed':False,'launchStoryboard':'LaunchScreen'}
(out/'build-report.json').write_text(json.dumps(report,indent=2)+'\n')
(out/'INSTALLATION.txt').write_text('Grafit iOS 4.0.0 · Developer version · build 35\n\nThis is an UNSIGNED arm64 iPhone/iPad IPA compiled by Xcode.\nIt cannot be installed by tapping the file. Re-sign it using your own Apple signing identity and provisioning before installation.\nThe embedded widget extension and App Group also require matching provisioning. The Android release key cannot sign iOS apps.\nNo signing credentials are included. No simulator or real-account login test was run.\n')
print(json.dumps(report,indent=2))
