import argparse
import json
from pathlib import Path
import source
import layout
import render

def package(case,pack):
    facts,manifest,blocks,scenes=source.read(case)
    icons=source.compose.runtime.unpack_icons(pack)
    pages,links=layout.build(facts,scenes,pack['manifest']['iconMap'])
    needed={i['icon'] for p in pages for i in p['items'] if i['kind']=='icon'}
    if needed-icons.keys():raise ValueError('Ask the user for missing icon mappings: '+str(needed-icons.keys()))
    graph=source.compose.runtime.graph(facts,manifest,case['title'],source.compose.TIME)
    graph['provenance']['generator']='team-source-documentation/1.0.0'
    graph['limitations']=[facts['projection'],'Source references do not prove runtime traffic or effective permissions.','Configuration sheets are target-owned presentation; portable adapter coverage is unchanged.']
    assert not source.compose.engine.lint_model(graph)
    jb=source.compose.jb
    files={'case.json':jb(case),'facts.json':jb(facts),'model.json':jb(graph),'source-manifest.json':jb(manifest),'composition.json':jb({'version':'1.0.0','pages':pages}),'index.html':render.index(case,facts,pages,links),'architecture.drawio':render.drawio(pages,icons)}
    for page in pages:files[page['id']+'.svg']=render.svg(page,icons)
    mapping={k:pack['manifest']['iconMap'][k] for k in sorted(needed)}
    files['icon-manifest.json']=jb({'version':'1.0.0','iconMap':mapping})
    for value in mapping.values():files[value['path']]=pack['files'][value['path']]
    resources={r['address'] for r in facts['resources']}
    files['coverage.json']=jb({'declarations':facts['coverage'],'settingsProjected':len(facts['settings']),'fieldsUnprojected':facts['unprojectedFields'],'pages':[{'page':p['id'],'resources':p['resources'],'omittedResources':sorted(resources-set(p['resources'])),'settings':sorted(set(p['settings']))} for p in pages]})
    files['validation-summary.json']=jb({'generator':'team-source-documentation/1.0.0','status':facts['status'],'declarations':len(facts['coverage']),'resources':len(resources),'sheets':len(pages),'topologySheets':len(scenes),'settings':len(facts['settings']),'graphContract':'passed','providerValidation':'not-run','cloudValidation':'not-run','files':{k:source.compose.digest(v) for k,v in sorted(files.items())}})
    return files,pages,facts,blocks

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--case',required=True);parser.add_argument('--publish',action='store_true');parser.add_argument('--replay',action='store_true')
    args=parser.parse_args();case=next(c for c in source.cases() if c['id']==args.case)
    relative='ADLC_Docs/diagrams/architecture/'+case['id']+'/'+case['teamVersion']
    folder=source.compose.architecture.architecture_output(source.ROOT,relative)
    pack=source.compose.runtime.load_packaged_icons(source.ROOT,relative) if args.replay else source.icons()
    files,pages,facts,_=package(case,pack)
    if args.replay:
        saved={p.relative_to(folder).as_posix():p.read_bytes() for p in folder.rglob('*') if p.is_file()}
        if files!=saved:raise ValueError('Source, runtime, authoring, icon or output bytes changed')
        print(json.dumps({'case':case['id'],'byteIdentical':True,'files':len(files)}));return
    if args.publish:
        for name in sorted(files):print('Planned output: '+str(folder/name),flush=True)
        source.compose.engine.publish_bundle(folder,files)
    print(json.dumps({'case':case['id'],'sheets':len(pages),'settings':len(facts['settings']),'files':len(files),'published':args.publish}))

if __name__=='__main__':main()
