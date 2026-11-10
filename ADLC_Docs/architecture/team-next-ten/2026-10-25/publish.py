from pathlib import Path
import json,sys
BASE=Path(__file__).resolve().parent
AUTHOR=Path('C:/src-IBM/AzureArchitecture/ADLC_Docs/diagrams/architecture/authoring/team-next-ten-2026-10-25')
sys.path.insert(0,str(AUTHOR))
import source,build,render

checks=json.loads((BASE/'validation.json').read_text(encoding='utf-8'))
assert len(checks)==10 and all(not r['failures'] for r in checks)
pack=source.icons();bundles=[];records=[]
for case in source.cases():
    folder=source.compose.architecture.architecture_output(source.ROOT,'ADLC_Docs/diagrams/architecture/'+case['id']+'/'+case['teamVersion'])
    if folder.exists():raise ValueError('Published folder already exists: '+str(folder))
    files,pages,facts,_=build.package(case,pack)
    bundles.append((folder,files))
    records.append({'case':case,'sheets':len(pages),'settings':len(facts['settings']),'resources':len(facts['resources']),'declarations':len(facts['coverage']),'status':facts['status']})
gallery=source.compose.architecture.architecture_output(source.ROOT,'ADLC_Docs/diagrams/architecture/team-next-ten-portfolio/v1')
if gallery.exists():raise ValueError('Published gallery already exists')
html=render.gallery(records)
gallery_files={'index.html':html,'validation-summary.json':source.compose.jb({'cases':10,'files':{'index.html':source.compose.digest(html)}})}
bundles.append((gallery,gallery_files))
for folder,files in bundles:
    for name in sorted(files):print('Planned output: '+str(folder/name),flush=True)
    source.compose.engine.publish_bundle(folder,files)
out=BASE/'publication.json';print('Planned output: '+str(out),flush=True)
out.write_text(json.dumps(records,indent=2)+'\n',encoding='utf-8')
print(json.dumps({'publishedCases':len(records),'gallery':str(gallery/'index.html')}),flush=True)
