from pathlib import Path
import sys,json
BASE=Path(__file__).resolve().parent
AUTHOR=Path('C:/src-IBM/AzureArchitecture/ADLC_Docs/diagrams/architecture/authoring/container-apps-icon-2026-10-25')
sys.path.insert(0,str(AUTHOR))
import source,build,verify
pack=source.icons();records=[]
for case in source.cases():
    result=verify.verify(case,pack);records.append(result)
    print(json.dumps(result),flush=True)
    if result['failures']:raise ValueError(result)
    files,pages,facts,_=build.package(case,pack)
    folder=BASE/'preview'/case['id'];folder.mkdir(parents=True,exist_ok=True)
    for name in ['index.html','composition.json',*[p['id']+'.svg' for p in pages]]:
        out=folder/name;print('Planned output: '+str(out),flush=True);out.write_bytes(files[name])
out=BASE/'validation.json';print('Planned output: '+str(out),flush=True)
out.write_text(json.dumps(records,indent=2)+'\n',encoding='utf-8')
print(json.dumps({'totals':{k:sum(r[k] for r in records) for k in ['declarations','resources','settings','sheets','topologySheets']}}),flush=True)
