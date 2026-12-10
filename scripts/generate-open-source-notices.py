#!/usr/bin/env python3
"""Generate offline notices from the exact resolved Gradle graph and upstream texts.
Run license-inventory.init.gradle first. Output contains no local absolute paths.
"""
import argparse,collections,hashlib,html,json,os,re,subprocess,sys,urllib.request,xml.etree.ElementTree as ET,zipfile,io
from pathlib import Path
parser=argparse.ArgumentParser(); parser.add_argument('--root',type=Path,required=True); parser.add_argument('--inventory',type=Path,required=True); parser.add_argument('--inputs',type=Path,default=Path('/tmp/grafit-license-inputs'))
a=parser.parse_args(); root=a.root.resolve(); inputs=a.inputs; inputs.mkdir(parents=True,exist_ok=True)
cache=Path(os.environ.get('GRADLE_USER_HOME',str(Path.home()/'.gradle')))/'caches/modules-2/files-2.1'
assets=root/'app/src/main/assets/open_source'; texts=assets/'texts'; texts.mkdir(parents=True,exist_ok=True)
ns={'p':'http://maven.apache.org/POM/4.0.0'}; pom_cache={}; source_urls={}; pom_hashes={}; components=[]
def fetch(url,file):
 if not file.exists():
  with urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'Grafit-License-Inventory'}),timeout=45) as r:file.write_bytes(r.read())
 return file.read_text(errors='replace')
def pom(coord):
 if coord in pom_cache:return pom_cache[coord]
 g,n,v=coord.split(':'); candidates=list((cache/g/n/v).glob('*/*.pom')); file=candidates[0] if candidates else inputs/(coord.replace(':','_')+'.pom')
 base='https://dl.google.com/dl/android/maven2' if g.startswith(('androidx.','com.android.')) else 'https://repo.maven.apache.org/maven2'
 url=f'{base}/{g.replace(".","/")}/{n}/{v}/{n}-{v}.pom'
 if not file.exists():fetch(url,file)
 raw=file.read_bytes(); p=ET.fromstring(raw); pom_cache[coord]=p; source_urls[coord]=url; pom_hashes[coord]=hashlib.sha256(raw).hexdigest(); return p
def metadata(coord,seen=()):
 p=pom(coord); li=[(l.findtext('p:name','',ns),l.findtext('p:url','',ns)) for l in p.findall('p:licenses/p:license',ns)]
 if li:return li
 parent=p.find('p:parent',ns)
 if parent is not None:
  pc=':'.join(parent.findtext('p:'+k,'',ns) for k in ['groupId','artifactId','version'])
  if pc not in seen:return metadata(pc,seen+(coord,))
 return []
def document(title,text):
 text=''.join(chr(ord(c)-0xdc00) if 0xdc80 <= ord(c) <= 0xdcff else c for c in text)
 text=text.replace('\r\n','\n').strip()+'\n'; digest=hashlib.sha256(text.encode()).hexdigest()
 (texts/(digest+'.txt')).write_text(text)
 return {'title':title,'file':'texts/'+digest+'.txt'}
def plain(value):return html.unescape(re.sub('<[^>]+>','',value)).strip()
def standard(ident):
 file=inputs/(ident+'.txt'); url='https://raw.githubusercontent.com/spdx/license-list-data/main/text/'+ident+'.txt'
 return document(ident+' – teljes szöveg',fetch(url,file))
def license_ids(name):
 t=name.lower()
 if 'apache' in t:return ['Apache-2.0']
 if 'cddl' in t:return ['CDDL-1.0','GPL-2.0-only','Classpath-exception-2.0']
 if 'lgpl' in t or 'lesser general public' in t:return ['LGPL-2.1-only']
 if 'mozilla' in t:return ['MPL-1.1']
 if 'eclipse public' in t:return ['EPL-1.0']
 if any(x in t for x in ['bsd','edl','eclipse distribution']):return ['BSD-3-Clause']
 if 'mit' in t:return ['MIT']
 if 'public domain' in t:return []
 raise ValueError('Unmapped licence: '+name)
def embedded(file):
 result=[]
 def inspect(data,prefix=''):
  with zipfile.ZipFile(data) as z:
   for name in z.namelist():
    leaf=name.rsplit('/',1)[-1]
    if re.match(r'^(licen[cs]e|notice|copyright|copying|third[-_]?party|dependencies)([._-].*)?$',leaf,re.I) and not leaf.endswith(('.class','.so')) and not name.endswith('/'):
     raw=z.read(name)
     if b'\x00' not in raw and len(raw)<2_000_000:
      text=raw.decode('utf-8',errors='replace')
      if leaf.endswith('.html'):text=plain(text)
      result.append(document('Upstream '+prefix+name,text))
    elif name=='classes.jar':inspect(io.BytesIO(z.read(name)),prefix+'classes.jar/')
 if Path(file).suffix in ('.jar','.aar','.zip'):inspect(file)
 return result
inventory=json.loads(a.inventory.read_text()); normalized=[]
for item in inventory:
 coord=item['coordinate']; g,name,version=coord.split(':'); p=pom(coord); li=metadata(coord); extra=[]; note=''
 if not li:
  if g=='javax.inject':
   li=[('Apache-2.0','https://repo.maven.apache.org/maven2/javax/inject/javax.inject/1/javax.inject-1-sources.jar')]
   file=inputs/'javax.inject-sources.jar'; fetch(li[0][1],file) if not file.exists() else None
   with zipfile.ZipFile(file) as z:extra.append(document('JSR-330 szerzői jogi nyilatkozat',z.read('javax/inject/Inject.java').decode().split('*/',1)[0]+'*/'))
  elif g=='net.sf.kxml':
   li=[('MIT','https://repo.maven.apache.org/maven2/net/sf/kxml/kxml2/2.3.0/kxml2-2.3.0-sources.jar')]
   file=inputs/'kxml2-sources.jar'; fetch(li[0][1],file) if not file.exists() else None
   with zipfile.ZipFile(file) as z:extra.append(document('kXML2 teljes licenc',z.read('org/kxml2/io/KXmlParser.java').decode().split('*/',1)[0]+'*/'))
  elif g=='org.bouncycastle':
   url='https://raw.githubusercontent.com/bcgit/bc-java/r1rv79/LICENSE.html'; li=[('MIT',url)]
   extra.append(document('Bouncy Castle teljes licenc',plain(fetch(url,inputs/'BOUNCY-CASTLE.html'))))
  elif g=='org.jdom':li=[('JDOM (BSD-style)','https://github.com/hunterhacker/jdom')]
  else:raise ValueError('Missing licence: '+coord)
 docs=[]
 for name_,url in li:
  if name_.startswith('JDOM'):continue
  for ident in license_ids(name_):docs.append(standard(ident))
 if any('public domain' in x[0].lower() for x in li):docs.append(document('JSON-java: Public Domain',fetch('https://raw.githubusercontent.com/stleary/JSON-java/20240303/LICENSE',inputs/'JSON-PUBLIC-DOMAIN.txt')))
 artifacts=[]
 for file in item['artifacts']:
  docs+=embedded(file); artifacts.append({'name':Path(file).name,'sha256':hashlib.sha256(Path(file).read_bytes()).hexdigest()})
 docs+=extra
 unique={d['file']:d for d in docs}; assert unique,coord
 if not 'runtime' in item['scopes']:note='Fejlesztési, fordítási vagy tesztfüggőség; nem feltétlenül része a kiadási APK-nak.'
 comp={'id':coord,'name':(p.findtext('p:name','',ns) or coord.split(':')[1]) if '${' not in p.findtext('p:name','',ns) else coord.split(':')[1], 'version':version,'license':' / '.join(x[0] for x in li),'scopes':item['scopes'],'website':p.findtext('p:url','',ns) or source_urls[coord],'note':note,'documents':list(unique.values())}
 components.append(comp)
 normalized.append({'coordinate':coord,'scopes':item['scopes'],'licenses':[{'name':n,'url':u} for n,u in li],'pomUrl':source_urls[coord],'pomSha256':pom_hashes[coord],'artifacts':artifacts})
# Project/adaptation credits, distinct from permissively licensed libraries.
def add(id,name,version,license,website,note,docs,scope='build-tool'):
 components.append({'id':id,'name':name,'version':version,'license':license,'scopes':[scope],'website':website,'note':note,'documents':docs})
add('project:grafit','Grafit','4.0.0','CC BY-NC-SA 4.0','https://github.com/VKornel1031/Grafit-','Made By Kodi ❤️. A Grafit és adaptációi licence nem írja felül az egyes könyvtárak saját licencét.',[document('Grafit – teljes licenc',(root/'LICENSE.txt').read_text()),document('Névfeltüntetés és módosítások',(root/'ATTRIBUTION.md').read_text())],'runtime')
add('reference:firka','Firka · QwIT Development és közreműködők','8645e7d4c74c8d0dc051e04d33ca1c8dd5f2ec0b','CC BY-NC-SA 4.0','https://github.com/QwIT-Development/firka','A KRÉTA-integráció, navigáció és animációk adaptációjának forrása.',[document('CC BY-NC-SA 4.0',(root/'LICENSE.txt').read_text()),document('Firka névfeltüntetés',(root/'ATTRIBUTION.md').read_text())],'runtime')
if 'kreta.js' in (root/'ATTRIBUTION.md').read_text():
 add('reference:kreta.js','kreta.js · blazsmaster','API-referencia','MIT','https://github.com/blazsmaster/kreta.js','A szülői és tanári végpontok dokumentációjához használt referencia; JavaScript-kódja nem része az APK-nak.',[document('kreta.js – MIT',fetch('https://raw.githubusercontent.com/blazsmaster/kreta.js/master/LICENSE',inputs/'KRETA-JS.txt'))],'runtime')
sdk=Path(os.environ['ANDROID_HOME']); jdk=Path(os.environ['JAVA_HOME']); gradle=Path(os.environ['GRADLE_USER_HOME']).parent/'gradle-8.13'
add('tool:gradle','Gradle és Gradle Wrapper','8.13','Apache-2.0 + upstream notices','https://gradle.org/','Buildeszköz; a Gradle licence és saját, beépített komponenseinek nyilatkozatai.',[document('Gradle LICENSE',(gradle/'LICENSE').read_text()),document('Gradle NOTICE',(gradle/'NOTICE').read_text())])
add('tool:android-build-tools','Android SDK Build Tools · apksigner, zipalign, D8/R8, AAPT2','35.0.0 / AGP 8.9.2','Apache-2.0 + upstream notices','https://source.android.com/','Fordítási és APK-aláírási eszközök. A teljes Android Build Tools NOTICE tartalmazza az összetevők saját feltételeit.',[document('Android Build Tools teljes NOTICE',(sdk/'build-tools/35.0.0/NOTICE.txt').read_bytes().decode('utf-8',errors='surrogateescape'))])
jdkdocs=[document('OpenJDK '+str(p.relative_to(jdk)),p.read_text(errors='replace')) for p in sorted((jdk/'legal').rglob('*')) if p.is_file()]
add('tool:openjdk','OpenJDK / Temurin JDK','21','GPL-2.0-only WITH Classpath-exception-2.0 + upstream notices','https://adoptium.net/','Kizárólag fordítási eszköz; a JDK nem része az APK-nak.',jdkdocs)
# Compiler/lint artifacts used in detached Gradle configurations are recorded explicitly.
for artifact,version,desc in [('kotlin-compiler-embeddable','2.1.20','Kotlin fordító'),('kotlin-compose-compiler-plugin-embeddable','2.1.20','Compose fordítóbővítmény')]:
 files=list((cache/'org.jetbrains.kotlin'/artifact/version).glob('*/*.jar'))
 docs=[standard('Apache-2.0')]
 for file in files:docs+=embedded(file)
 add('tool:'+artifact,desc,version,'Apache-2.0 + upstream notices','https://github.com/JetBrains/kotlin','Fordítási eszköz.',list({d['file']:d for d in docs}.values()))
pylicense=Path(sys.base_prefix)/'lib'/('python'+str(sys.version_info.major)+'.'+str(sys.version_info.minor))/'LICENSE.txt'
pytext=pylicense.read_text() if pylicense.exists() else fetch('https://raw.githubusercontent.com/python/cpython/v'+'.'.join(map(str,sys.version_info[:3]))+'/LICENSE',inputs/'PYTHON-LICENSE.txt')
add('tool:python','Python',sys.version.split()[0],'PSF-2.0 + upstream notices','https://www.python.org/','APK-csomagolási és licencjegyzék-készítési eszköz.',[document('Python teljes licenc',pytext)])
git_version=subprocess.check_output(['git','--version'],text=True).strip().replace('git version ','')
add('tool:git','Git',git_version,'GPL-2.0-only','https://git-scm.com/','Verziókezelési és forrásarchiválási eszköz.',[standard('GPL-2.0-only')])
components.sort(key=lambda i:(i['id'].startswith('tool:'),i['name'].lower(),i['id']))
assert len({i['id'] for i in components})==len(components)
for i in components:
 for d in i['documents']:assert (assets/d['file']).is_file()
(assets/'catalog.json').write_text(json.dumps({'schemaVersion':1,'components':components},indent=2,ensure_ascii=False)+'\n')
(root/'licenses').mkdir(exist_ok=True)
(root/'licenses/dependencies.json').write_text(json.dumps(normalized,indent=2,ensure_ascii=False)+'\n')
md=['# Harmadik féltől származó összetevők és licencek','', 'A kiadási futtatókörnyezet, a fejlesztési és tesztfüggőségek, valamint a buildeszközök jegyzéke. A saját teljes licencszövegek és szerzői jogi nyilatkozatok az alkalmazásban offline is olvashatók a Névjegy → Licenc és közreműködők oldalon.','', 'A komponensekre a saját licencük érvényes. A Grafit és a Firka CC BY-NC-SA 4.0 feltételei nem írják felül a független könyvtárak licenceit. A fejlesztési eszközök és tesztkönyvtárak nem mind részei a kiadási APK-nak.','', '| Komponens | Verzió | Felhasználás | Licenc |','| --- | --- | --- | --- |']
for i in components:md.append('| '+ ' | '.join(str(x).replace('|','/').replace('\n',' ') for x in [i['name'],i['version'],', '.join(i['scopes']),i['license']])+' |')
md+=['','## Teljes szövegek','', 'A teljes, deduplikált upstream szövegek: [`app/src/main/assets/open_source/texts/`](app/src/main/assets/open_source/texts/). A komponensek és szövegek összerendelése: [`catalog.json`](app/src/main/assets/open_source/catalog.json). A feloldott Maven-verziók, POM-licencek és ellenőrzőösszegek: [`licenses/dependencies.json`](licenses/dependencies.json).','', 'Frissítéskor futtasd a `scripts/license-inventory.init.gradle` feladatát, majd a `scripts/generate-open-source-notices.py` generátort a friss gráffal. A generátor hiányzó vagy fel nem ismert licenc esetén leáll. A POM-okból örökölt licenceket és a JAR/AAR csomagokban talált LICENSE/NOTICE állományokat is megőrzi.','']
(root/'THIRD_PARTY_NOTICES.md').write_text('\n'.join(md))
print(json.dumps({'components':len(components),'resolvedDependencies':len(inventory),'runtimeComponents':sum('runtime' in i['scopes'] for i in components),'uniqueTexts':len(list(texts.iterdir())),'textBytes':sum(p.stat().st_size for p in texts.iterdir())}))
