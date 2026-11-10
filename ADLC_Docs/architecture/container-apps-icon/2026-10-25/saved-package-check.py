from pathlib import Path
from html.parser import HTMLParser
from urllib.parse import urlsplit,unquote
from concurrent.futures import ThreadPoolExecutor
import hashlib,json,subprocess,sys,xml.etree.ElementTree as ET

ROOT=Path('C:/src-IBM/AzureArchitecture')
TOOLKIT=Path('C:/src-IBM/AgenticDevelopment')
BASE=Path(__file__).resolve().parent
AUTHOR=ROOT/'ADLC_Docs/diagrams/architecture/authoring'
CURRENT=AUTHOR/'container-apps-icon-2026-10-25'
sys.path.insert(0,str(CURRENT))
import source,build
records=[]
for case in source.cases():
 relative='ADLC_Docs/diagrams/architecture/'+case['id']+'/'+case['teamVersion']
 folder=ROOT/relative
 files,pages,_,_=build.package(case,source.compose.runtime.load_packaged_icons(ROOT,relative))
 saved={p.relative_to(folder).as_posix():p.read_bytes() for p in folder.rglob('*') if p.is_file()}
 record={'case':case['id'],'version':case['teamVersion'],'byteIdentical':files==saved,'files':len(files)}
 if not record['byteIdentical']:record['differentFiles']=sorted(k for k in files.keys()|saved.keys() if files.get(k)!=saved.get(k))
 records.append(record);print(json.dumps(record),flush=True)

def prior(case):
 # The frozen CLI invokes its new-output guard before reaching --replay. Call
 # its unchanged package builder directly in an isolated interpreter instead.
 code='''import sys,json
from pathlib import Path
sys.path.insert(0,sys.argv[1])
import source,build
case=next(c for c in source.cases() if c['id']==sys.argv[2])
relative='ADLC_Docs/diagrams/architecture/'+case['id']+'/'+case['teamVersion']
folder=source.ROOT/relative
files,_,_,_=build.package(case,source.compose.runtime.load_packaged_icons(source.ROOT,relative))
saved={p.relative_to(folder).as_posix():p.read_bytes() for p in folder.rglob('*') if p.is_file()}
equal=files==saved
print(json.dumps({'case':case['id'],'byteIdentical':equal,'files':len(files)}))
raise SystemExit(0 if equal else 1)
'''
 command=[str(TOOLKIT/'.venv/Scripts/python.exe'),'-c',code,str(AUTHOR/'team-next-ten-2026-10-25'),case['id']]
 proc=subprocess.run(command,capture_output=True,text=True,encoding='utf-8')
 return {'case':case['id'],'version':case['teamVersion'],'exitCode':proc.returncode,'stdout':proc.stdout.strip(),'stderr':proc.stderr.strip()}

prior_cases=json.loads((AUTHOR/'team-next-ten-2026-10-25/cases.json').read_text(encoding='utf-8'))
with ThreadPoolExecutor(max_workers=3) as pool:
 previous=list(pool.map(prior,prior_cases))
for r in previous:print(json.dumps(r),flush=True)
out=BASE/'replay.json';print('Planned output: '+str(out),flush=True)
out.write_text(json.dumps({'current':records,'preservedPrevious':previous},indent=2)+'\n',encoding='utf-8')

class Parser(HTMLParser):
 def __init__(self):super().__init__();self.links=[];self.ids=set()
 def handle_starttag(self,tag,attrs):
  values=dict(attrs)
  if 'id' in values:self.ids.add(values['id'])
  for field in ('href','src'):
   if values.get(field):self.links.append(values[field])

folders=[ROOT/'ADLC_Docs/diagrams/architecture'/c['id']/c['teamVersion'] for c in source.cases()]
folders.append(ROOT/'ADLC_Docs/diagrams/architecture/team-next-ten-portfolio/v2')
checked=0;failed=[];cache={}
for folder in folders:
 for file in folder.iterdir():
  if file.suffix not in {'.html','.svg','.drawio'}:continue
  if file.suffix=='.html':
   parser=Parser();parser.feed(file.read_text(encoding='utf-8'));links=parser.links
  else:
   xml=ET.parse(file);links=[value for el in xml.iter() for key,value in el.attrib.items() if key in {'href','link'}]
  for link in set(links):
   parsed=urlsplit(link)
   if parsed.scheme or parsed.netloc:continue
   checked+=1
   target=(file.parent/unquote(parsed.path)).resolve() if parsed.path else file
   if not target.is_relative_to(ROOT) or not target.exists():failed.append({'file':str(file.relative_to(ROOT)),'link':link,'problem':'missing/outside target'});continue
   if parsed.fragment and target.suffix=='.html':
    if target not in cache:
     parser=Parser();parser.feed(target.read_text(encoding='utf-8'));cache[target]=parser.ids
    if unquote(parsed.fragment) not in cache[target]:failed.append({'file':str(file.relative_to(ROOT)),'link':link,'problem':'missing HTML anchor'})
   if parsed.fragment.startswith('L') and target.suffix=='.tf':
    if not parsed.fragment[1:].isdigit() or not 0<int(parsed.fragment[1:])<=len(target.read_text(encoding='utf-8-sig').splitlines()):failed.append({'file':str(file.relative_to(ROOT)),'link':link,'problem':'invalid source line'})
out=BASE/'link-check.json';print('Planned output: '+str(out),flush=True)
out.write_text(json.dumps({'checkedLocalLinks':checked,'failures':failed},indent=2)+'\n',encoding='utf-8')
print(json.dumps({'checkedLocalLinks':checked,'failures':failed[:10]}),flush=True)
if failed or any(not r['byteIdentical'] for r in records) or any(r['exitCode'] for r in previous):raise SystemExit(1)
