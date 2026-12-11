#!/usr/bin/env python3
"""Publish public unsigned build outputs to a dedicated per-run download branch."""
import base64,hashlib,json,os,re,shutil,subprocess,tempfile
from pathlib import Path
root=Path(__file__).resolve().parents[1]
collected=root/'collected';run=os.environ['GITHUB_RUN_ID'];repository=os.environ['GITHUB_REPOSITORY']
assert repository=='VKornel1031/Grafit-'
with tempfile.TemporaryDirectory() as temporary:
    output=Path(temporary)
    files=[]
    for path in collected.rglob('*'):
        if path.is_file() and (path.suffix=='.ipa' or path.name in {'build-report.json','SHA256SUMS.txt','INSTALLATION.txt','xcode-version.txt'}):
            target=output/path.name;shutil.copy2(path,target);files.append(target.name)
    log=next(iter(collected.rglob('xcodebuild.log')),None)
    if log:
        lines=log.read_text(errors='replace').splitlines()
        selected=set()
        for i,line in enumerate(lines):
            if 'error:' in line or '** ARCHIVE FAILED **' in line:
                selected.update(range(max(0,i-3),min(len(lines),i+5)))
        if not selected:selected.update(range(max(0,len(lines)-100),len(lines)))
        (output/'compiler-errors.txt').write_text('\n'.join(lines[i] for i in sorted(selected))+'\n')
        files.append('compiler-errors.txt')
    (output/'README.md').write_text('# Grafit iOS build '+run+'\n\nSource commit: `'+os.environ['SOURCE_COMMIT']+'`\n\n'+
        '\n'.join('- ['+name+']('+name+')' for name in sorted(files))+'\n\nAny IPA here is UNSIGNED and needs Apple signing before installation.\n')
    env=os.environ.copy()
    auth=base64.b64encode(('x-access-token:'+os.environ['GH_TOKEN']).encode()).decode()
    env.update(GIT_CONFIG_COUNT='1',GIT_CONFIG_KEY_0='http.https://github.com/.extraheader',GIT_CONFIG_VALUE_0='AUTHORIZATION: basic '+auth)
    def git(*args):subprocess.run(['git',*args],cwd=output,env=env,check=True,stdout=subprocess.DEVNULL)
    git('init','-q','-b','ci/ios-results-'+run)
    git('config','user.name','github-actions[bot]');git('config','user.email','41898282+github-actions[bot]@users.noreply.github.com')
    git('add','.');git('commit','-qm','Publish unsigned Grafit iOS build results [skip ci]')
    git('remote','add','origin','https://github.com/'+repository+'.git')
    git('push','origin','HEAD:refs/heads/ci/ios-results-'+run)
    print('Public build output branch: ci/ios-results-'+run)
