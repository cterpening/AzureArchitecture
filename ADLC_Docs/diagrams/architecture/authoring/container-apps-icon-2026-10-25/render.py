import base64
import hashlib
import html
import json
import xml.etree.ElementTree as ET
from urllib.parse import quote
import source

def source_link(record):return '../../../../../'+quote(record['path'],safe='/')+'#L'+str(record['line'])

def svg(page,icons):
    root=ET.Element('svg',xmlns='http://www.w3.org/2000/svg',viewBox=f"0 0 {page['width']} {page['height']}",width=str(page['width']),height=str(page['height']),role='img')
    ET.SubElement(root,'title').text=page['title']
    ET.SubElement(root,'desc').text='Declared Terraform configuration. Defaults remain labeled; no observed cloud state.'
    ET.SubElement(root,'rect',width='100%',height='100%',fill='white')
    for item in page['items']:
        parent=root;link=source_link(item['source']) if item.get('source') else item.get('href')
        if link:parent=ET.SubElement(root,'a',href=link)
        attrs={'data-id':item['id']}
        if item.get('setting'):attrs['data-setting']=item['setting']
        if item.get('ref'):attrs['data-refs']=json.dumps(item['ref'])
        kind=item['kind']
        if kind=='rect':ET.SubElement(parent,'rect',x=str(item['x']),y=str(item['y']),width=str(item['w']),height=str(item['h']),fill=item['fill'],stroke=item['stroke'],rx='5',attrib=attrs)
        elif kind=='text':
            ET.SubElement(parent,'text',x=str(item['x']),y=str(item['y']),fill=item['color'],attrib={**attrs,'font-family':'Segoe UI,Arial,sans-serif','font-size':str(item['size']),'font-weight':'600' if item['bold'] else '400'}).text=item['text']
        elif kind=='icon':ET.SubElement(parent,'image',x=str(item['x']),y=str(item['y']),width=str(item['w']),height=str(item['h']),href=icons[item['icon']],attrib=attrs)
        elif kind=='edge':
            points=item['points'];ET.SubElement(parent,'polyline',points=' '.join(str(x)+','+str(y) for x,y in points),fill='none',stroke=item['color'],attrib={**attrs,'stroke-width':'2.5','stroke-dasharray':'10 6' if item['dashed'] else 'none'})
            (x0,y0),(x,y)=points[-2:];dx=x-x0;dy=y-y0;length=max(abs(dx)+abs(dy),1);ux=dx/length;uy=dy/length
            ET.SubElement(parent,'polygon',points=f'{x},{y} {x-13*ux+6*uy},{y-13*uy-6*ux} {x-13*ux-6*uy},{y-13*uy+6*ux}',fill=item['color'])
    return ET.tostring(root,encoding='utf-8',xml_declaration=True)

def drawio(pages,icons):
    file=ET.Element('mxfile',host='local-team-source-docs')
    for page in pages:
        diagram=ET.SubElement(file,'diagram',id=page['id'],name=page['title'])
        model=ET.SubElement(diagram,'mxGraphModel',page='1',pageScale='1',pageWidth=str(page['width']),pageHeight=str(page['height']),grid='1',gridSize='10')
        root=ET.SubElement(model,'root');ET.SubElement(root,'mxCell',id='0');ET.SubElement(root,'mxCell',id='1',parent='0')
        scene_ids={i['sceneId']:i['id'] for i in page['items'] if i.get('sceneId')}
        for item in page['items']:
            kind=item['kind'];attrs={'id':item['id'],'parent':'1','adlcRefs':json.dumps(item.get('ref',[]))}
            if item.get('setting'):attrs['adlcSetting']=item['setting']
            if item.get('source'):attrs['link']=source_link(item['source']);attrs['adlcSource']=json.dumps(item['source'])
            elif item.get('href'):attrs['link']=item['href']
            if kind=='edge':
                attrs.update(edge='1',source=scene_ids[item['fromKey']],target=scene_ids[item['toKey']],adlcEvidence=json.dumps(item['proofs']),adlcRelationship=item['label'],style='edgeStyle=none;noEdgeStyle=1;endArrow=block;strokeColor='+item['color']+';strokeWidth=2;dashed='+str(int(item['dashed']))+';')
                cell=ET.SubElement(root,'mxCell',attrs);geo=ET.SubElement(cell,'mxGeometry',relative='1',attrib={'as':'geometry'})
                points=item['points']
                ET.SubElement(geo,'mxPoint',x=str(points[0][0]),y=str(points[0][1]),attrib={'as':'sourcePoint'})
                ET.SubElement(geo,'mxPoint',x=str(points[-1][0]),y=str(points[-1][1]),attrib={'as':'targetPoint'})
                array=ET.SubElement(geo,'Array',attrib={'as':'points'})
                for x,y in points[1:-1]:ET.SubElement(array,'mxPoint',x=str(x),y=str(y))
                continue
            attrs['vertex']='1';x=item['x'];y=item['y'];w=item.get('w',page['width']-x);h=item.get('h',item.get('size',16)*1.4)
            if kind=='rect':style='rounded=1;arcSize=3;fillColor='+item['fill']+';strokeColor='+item['stroke']+';'
            elif kind=='icon':style='shape=image;imageAspect=0;image='+icons[item['icon']].replace(';base64,',',')+';'
            else:
                attrs['value']=item['text'];y-=item['size']
                style='text;html=0;whiteSpace=nowrap;overflow=visible;align=left;verticalAlign=top;spacing=0;fontFamily=Segoe UI;fontSize='+str(item['size'])+';fontColor='+item['color']+';fontStyle='+str(int(item['bold']))+';'
            attrs['style']=style;cell=ET.SubElement(root,'mxCell',attrs)
            ET.SubElement(cell,'mxGeometry',x=str(x),y=str(y),width=str(w),height=str(h),attrib={'as':'geometry'})
    return ET.tostring(file,encoding='utf-8',xml_declaration=True)

CSS='''*{box-sizing:border-box}body{margin:0;background:#edf3f7;color:#17324b;font:15px/1.5 "Segoe UI",Arial,sans-serif}header{padding:28px 3vw;background:#102c46;color:white}header p{max-width:1200px}header a{color:#bce7ff}h1{margin:6px 0;font-size:30px}h2{margin:10px 0;font-size:22px}a{color:#006da5}button,input,select{font:inherit;padding:8px;border:1px solid #b9ccd9;border-radius:4px}button{cursor:pointer;background:white;color:#17324b}.toolbar{display:flex;gap:12px;flex-wrap:wrap;align-items:center;padding:14px 3vw;background:white;border-bottom:1px solid #cbdce8}.workbench{display:grid;grid-template-columns:290px minmax(0,1fr);gap:18px;padding:18px 3vw}aside{max-height:85vh;overflow:auto;position:sticky;top:12px;background:#fff;padding:12px;border-radius:8px;align-self:start}aside a{display:block;padding:9px;margin:4px 0;font-size:13px;border-left:3px solid transparent;text-decoration:none;overflow-wrap:anywhere}aside a.active{background:#e7f4ff;border-color:#0078b8}aside small{display:block;color:#657a8c}#canvas{background:white;overflow:auto;border:1px solid #ccdae5;border-radius:8px;max-height:85vh}#diagram{display:block;width:100%;height:auto;max-width:none}.viewer{min-width:0}.viewer h2{margin-top:0}.actions{display:flex;flex-wrap:wrap;gap:16px;margin:12px 0}.sheet-meta{color:#52697d;font-size:13px}.lower{padding:0 3vw 32px}section{background:#fff;padding:20px;border:1px solid #ccdae5;border-radius:8px;margin:20px 0}details{padding:10px 0;border-bottom:1px solid #dbe5ed}summary{cursor:pointer;overflow-wrap:anywhere}table{border-collapse:collapse;width:100%;font-size:13px}td,th{padding:8px;text-align:left;vertical-align:top;border-bottom:1px solid #dbe5ed;overflow-wrap:anywhere}th{background:#edf5fb}.table{overflow:auto}code{font-size:12px;overflow-wrap:anywhere}.notice{border-left:3px solid #ba7e22;padding:10px;background:#fff7e9}#empty{padding:12px}.badge{display:inline-block;background:#fff0ce;color:#6d5017;padding:3px 8px;border-radius:4px}.gallery{padding:24px 3vw;display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:20px}.gallery article{background:white;padding:18px;border-radius:8px;border:1px solid #cbdce8}.gallery img{width:100%;height:210px;object-fit:contain}.gallery h2{font-size:20px}[hidden]{display:none!important}@media(max-width:850px){.workbench{grid-template-columns:1fr}aside{position:static;max-height:250px}.gallery{grid-template-columns:1fr}header h1{font-size:25px}#canvas{max-height:75vh}}'''

def document(title,body,script=''):
    sha=base64.b64encode(hashlib.sha256(script.encode()).digest()).decode()
    csp="default-src 'none'; img-src 'self' data:; style-src 'unsafe-inline'; script-src 'sha256-"+sha+"'; base-uri 'none'; form-action 'none'"
    return ('<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="'+html.escape(csp,quote=True)+'"><title>'+html.escape(title)+'</title><style>'+CSS+'</style></head><body>'+body+'<script>'+script+'</script></body></html>\n').encode()

def index(case,facts,pages,links):
    esc=html.escape
    def anchor(s):return '<a href="'+source_link(s)+'">'+esc(s['path'].split('/')[-1])+':'+str(s['line'])+'</a>'
    body='<header><p>AZURE / ENGINEERING TEAM REVIEW</p><h1>'+esc(case['title'])+'</h1><p>'+str(len(pages))+' sheets · '+str(len(facts['resources']))+' catalog resources · '+str(len(facts['settings']))+' safe settings · <span class="badge">'+esc(facts['status'].replace('-',' '))+'</span></p><p><a href="architecture.drawio">Editable Draw.io — all sheets</a> · <a href="'+esc(case['reference']['original'])+'">Original Microsoft reference</a> · <a href="../../team-next-ten-portfolio/v2/index.html">This batch of 10</a> · <a href="#catalog">Source catalog</a> · <a href="#findings">Source findings</a></p><p>Read the configured topology, then inspect rules, pools, entities and settings on the companion sheets. Input defaults are labeled; source expressions remain expressions.</p></header>'
    body+='<div class="toolbar"><label for="sheetSearch">Find a sheet or setting</label><input id="sheetSearch" type="search" placeholder="NSG, TTL, node_count, firewall…"><select id="domain"><option value="">All chapters</option>'+''.join('<option value="'+d+'">'+esc(d.title())+'</option>' for d in dict.fromkeys(p['domain'] for p in pages))+'</select><button id="reset">Reset</button><span id="sheetCount" role="status"></span></div><div class="workbench"><aside aria-label="Document sheets">'
    for p in pages:
        keys=set(p['settings']);settings=[s for s in facts['settings'] if s['resource']+'|'+s['block']+'|'+s['field']+'|'+str(s['source']['line']) in keys]
        search=' '.join([p['title'],*p['resources'],*[s['field']+' '+s['text'] for s in settings]])
        body+='<a id="'+p['id']+'" class="sheet" href="#'+p['id']+'" data-domain="'+p['domain']+'" data-search="'+esc(search,quote=True)+'" data-title="'+esc(p['title'],quote=True)+'" data-width="'+str(p['width'])+'" data-resources="'+str(len(p['resources']))+'">'+esc(p['title'])+'<small>'+str(len(p['resources']))+' resources · '+str(len(set(p['settings'])))+' settings on sheet</small></a>'
    body+='<p id="empty" hidden>No matching sheets.</p></aside><main class="viewer"><h2 id="sheetTitle"></h2><p class="sheet-meta" id="sheetMeta"></p><div class="actions"><a id="openSvg" href="">Open full-size SVG</a><button id="fit">Fit width</button><button id="actual">Readable size</button><a href="architecture.drawio">Edit in Draw.io</a></div><div id="canvas"><img id="diagram" alt=""></div></main></div><div class="lower"><section id="catalog"><h2>Complete source catalog</h2><p>Every declaration has a ledger entry. Safe settings and exact references are searchable. Unprojected fields are listed separately.</p><input id="resourceSearch" type="search" placeholder="Find a declaration or setting"><span id="resourceCount"></span>'
    for row in facts['resources']:
        settings=source.settings_for(facts,row['address'])
        search=row['address']+' '+' '.join(s['field']+' '+s['text'] for s in settings)
        body+='<details class="resource" data-search="'+esc(search,quote=True)+'"><summary>'+esc(row['address'])+'</summary><p>'+anchor(row['source'])+' · <a href="#'+links[row['address']]+'">Open configuration sheet</a></p><div class="table"><table><thead><tr><th>Block / field</th><th>Declared value / expression</th><th>Source</th></tr></thead><tbody>'
        for s in settings:body+='<tr><td>'+esc(s['block']+' / '+s['field'])+'</td><td>'+esc(s['text'])+'</td><td>'+anchor(s['source'])+'</td></tr>'
        body+='</tbody></table></div></details>'
    body+='</section><section id="findings"><h2>Source findings and coverage</h2>'+''.join('<p class="notice">'+esc(n)+'</p>' for n in case['notes'])
    body+='<p>'+str(len(facts['coverage']))+' declarations accounted for. '+str(len(facts['unprojectedFields']))+' fields omitted from the safe projection; this includes credentials, tags and unsupported bodies. No provider or live-cloud validation was run.</p><p><a href="facts.json">Facts, diagnostics and unprojected fields</a> · <a href="coverage.json">Per-sheet coverage</a> · <a href="source-manifest.json">Source fingerprints</a> · <a href="validation-summary.json">Build validation</a></p><div class="table"><table><tr><th>Declaration</th><th>Status</th><th>Evidence</th></tr>'
    for r in facts['coverage']:body+='<tr><td>'+esc(r['address'])+'</td><td>'+esc(r['status'])+'</td><td>'+anchor(r['source'])+'</td></tr>'
    body+='</table></div></section></div>'
    script='''const sheets=[...document.querySelectorAll('.sheet')],search=document.querySelector('#sheetSearch'),domain=document.querySelector('#domain'),img=document.querySelector('#diagram');let current=sheets[0];function show(s){current=s;for(const a of sheets)a.classList.toggle('active',a===s);img.src=s.hash.slice(1)+'.svg';img.alt=s.dataset.title;document.querySelector('#sheetTitle').textContent=s.dataset.title;document.querySelector('#sheetMeta').textContent=s.dataset.resources+' source resources selected. Open the full-size SVG to follow links inside the diagram; use the sheet list to navigate here.';document.querySelector('#openSvg').href=img.src;img.style.width='100%';document.querySelector('#canvas').scrollTo(0,0);}function filter(){let n=0;for(const s of sheets){s.hidden=!!((domain.value&&s.dataset.domain!==domain.value)||!s.dataset.search.toLowerCase().includes(search.value.toLowerCase()));if(!s.hidden)n++;}document.querySelector('#sheetCount').textContent=n+' of '+sheets.length+' sheets';document.querySelector('#empty').hidden=n!==0;}function navigate(){const s=sheets.find(s=>s.hash===location.hash);if(s){show(s);document.querySelector('.workbench').scrollIntoView({block:'start'});}}search.addEventListener('input',filter);domain.addEventListener('change',filter);document.querySelector('#reset').onclick=()=>{search.value='';domain.value='';filter();};document.querySelector('#fit').onclick=()=>img.style.width='100%';document.querySelector('#actual').onclick=()=>img.style.width=current.dataset.width+'px';window.addEventListener('hashchange',navigate);show(sheets[0]);filter();navigate();const rs=document.querySelector('#resourceSearch'),resources=[...document.querySelectorAll('.resource')];function rf(){let n=0;for(const r of resources){r.hidden=!r.dataset.search.toLowerCase().includes(rs.value.toLowerCase());if(!r.hidden)n++;}document.querySelector('#resourceCount').textContent=' '+n+' resources';}rs.addEventListener('input',rf);rf();'''
    return document(case['title'],body,script)

def gallery(records):
    body='<header><p>AZURE / TEAM REVIEW</p><h1>10 additional architectures, documented from their IaC</h1><p>Detailed topology maps and configuration sheets for engineering review. Inspect network rules, routes, pools, data entities, identities and source settings.</p><p>'+str(sum(r['sheets'] for r in records))+' sheets · '+str(sum(r['settings'] for r in records))+' safe settings · HTML / SVG / editable Draw.io</p></header><div class="toolbar"><a href="../../team-review-portfolio/v1/index.html">Previous 15 architectures</a><label for="search">Find an architecture</label><input id="search" type="search"><button id="reset">Reset</button><span id="count"></span></div><main class="gallery">'
    for r in records:
        c=r['case'];url='../../'+c['id']+'/'+c['teamVersion']+'/'
        body+='<article data-search="'+html.escape(c['title']+' '+c['summary'],quote=True)+'"><a href="'+url+'index.html"><img src="'+url+'map-overview.svg" alt="'+html.escape(c['title'])+'"></a><h2><a href="'+url+'index.html">'+html.escape(c['title'])+'</a></h2><p>'+str(r['sheets'])+' sheets · '+str(r['resources'])+' resources · '+str(r['settings'])+' safe settings</p><p><a href="'+url+'index.html">Open team document</a> · <a href="'+url+'architecture.drawio">Draw.io</a></p></article>'
    body+='</main><section><p>Declared Terraform only. Conflicts and source errors remain visible. Defaults are not deployment values; configured references do not establish traffic or effective permissions.</p><p><a href="../../../../architecture/container-apps-icon/2026-10-25/README.md">Evaluation and coverage</a></p></section>'
    script="const q=document.querySelector('#search'),cards=[...document.querySelectorAll('article')];function filter(){let n=0;for(const c of cards){c.hidden=!c.dataset.search.toLowerCase().includes(q.value.toLowerCase());if(!c.hidden)n++;}document.querySelector('#count').textContent=n+' of '+cards.length+' architectures';}q.addEventListener('input',filter);document.querySelector('#reset').onclick=()=>{q.value='';filter();};filter();"
    return document('Azure team architecture documents',body,script)
