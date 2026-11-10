"""Build a local gallery from explicitly selected, already published pilot packages."""
import argparse
import base64
import hashlib
import html
import json
import os
from pathlib import Path
from urllib.parse import quote
import run
compose=run.compose


def build(root,out,packages):
    esc=html.escape
    def link(path): return quote(Path(os.path.relpath(path,out)).as_posix(),safe='/#')
    cards=[];views=declarations=0
    for package in packages:
        folder=compose.architecture.relative_file(root,package+'/case.json').parent
        case=json.loads((folder/'case.json').read_text(encoding='utf-8'))
        scenes=json.loads((folder/'composition.json').read_text(encoding='utf-8'))['scenes']
        summary=json.loads((folder/'validation-summary.json').read_text(encoding='utf-8'))
        views+=len(scenes);declarations+=summary['declarations']
        viewlinks=''.join('<li><a href="'+link(folder/'index.html')+'#'+s['id']+'">'+esc(s['title'])+'</a><small>'+esc(s['subtitle'])+'</small></li>' for s in scenes)
        cards.append('<article data-search="'+esc(case['title']+' '+case['summary'])+'"><a class="preview" href="'+link(folder/'index.html')+'"><img src="'+link(folder/'overview.svg')+'" alt="'+esc(case['title'])+' overview"></a><div class="copy"><p class="badge">'+esc(summary['status'].replace('-',' ').title())+'</p><h2>'+esc(case['title'])+'</h2><p>'+esc(case['summary'])+'</p><p class="meta">'+str(summary['declarations'])+' declarations · '+str(len(scenes))+' views · searchable configuration and evidence</p><ul>'+viewlinks+'</ul><p class="actions"><a class="button" href="'+link(folder/'index.html')+'">Open portfolio</a><a href="'+link(folder/'architecture.drawio')+'">Draw.io</a><a href="'+esc(case['reference']['original'])+'">Microsoft reference</a></p></div></article>')
    css='''*{box-sizing:border-box}body{margin:0;background:#eef3f7;color:#17324b;font:16px/1.6 "Segoe UI",Arial,sans-serif}header{background:#102c46;color:white;padding:48px max(4vw,24px)}header h1{font-size:40px;line-height:1.15;margin:8px 0 18px}header p{max-width:1050px}.eyebrow{color:#a9dfff;font-size:12px;text-transform:uppercase;letter-spacing:2px}.stats{font-size:20px;color:#d2efff}.toolbar{padding:24px 4vw;display:flex;gap:18px;align-items:center;flex-wrap:wrap}input,button{font:inherit;padding:9px 12px;border:1px solid #b1c4d4;border-radius:5px}input{width:min(380px,90vw)}button{cursor:pointer;background:white}.grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:26px;padding:0 4vw 30px;max-width:1780px;margin:auto}article{background:white;border:1px solid #d5e1eb;border-radius:12px;overflow:hidden}article[hidden]{display:none}.preview{display:block;background:#fff;border-bottom:1px solid #e1e9ef}.preview img{width:100%;height:330px;object-fit:contain;padding:10px}.copy{padding:24px}h2{font-size:25px;line-height:1.3;margin:12px 0}a{color:#006ca8;text-underline-offset:3px}.badge{display:inline-block;margin:0;font-size:12px;padding:3px 10px;background:#fff0ce;color:#725111;border-radius:5px}.meta,small{color:#526779}small{display:block;line-height:1.5;margin-top:2px}li{margin:12px 0}.actions{display:flex;align-items:center;gap:20px;flex-wrap:wrap}.button{background:#0078b8;color:white;padding:8px 14px;border-radius:6px;text-decoration:none}footer{padding:0 4vw 35px;max-width:1350px}footer p{margin:10px 0}@media(max-width:900px){.grid{grid-template-columns:1fr}header h1{font-size:32px}.preview img{height:280px}}'''
    script="""const input=document.querySelector('#search'),cards=[...document.querySelectorAll('article')];function filter(){let n=0;for(const c of cards){c.hidden=!c.dataset.search.toLowerCase().includes(input.value.toLowerCase());if(!c.hidden)n++;}document.querySelector('#count').textContent=n+' of '+cards.length+' examples';}input.addEventListener('input',filter);document.querySelector('#reset').addEventListener('click',()=>{input.value='';filter();});filter();"""
    fingerprint=base64.b64encode(hashlib.sha256(script.encode()).digest()).decode()
    csp="default-src 'none'; img-src 'self' data:; style-src 'unsafe-inline'; script-src 'sha256-"+fingerprint+"'; base-uri 'none'; form-action 'none'"
    value='<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="'+esc(csp,quote=True)+'"><title>Ten complex Azure architecture examples</title><style>'+css+'</style></head><body><header><p class="eyebrow">Azure architecture · composition pilot</p><h1>Ten more architectures to evaluate</h1><p>Start with the overview to discuss the design. Open an engineering sheet to inspect configured controls and dependencies. Use the configuration explorer and declaration ledger for exact source details.</p><p class="stats">'+str(len(packages))+' examples &nbsp; / &nbsp; '+str(views)+' views &nbsp; / &nbsp; '+str(declarations)+' declarations accounted for</p></header><div class="toolbar"><label for="search">Find an example</label><input id="search" type="search" placeholder="SAP, IoT, AKS, PostgreSQL, MLOps…"><button id="reset" type="button">Reset</button><span id="count" role="status"></span></div><main class="grid">'+''.join(cards)+'</main><footer><p><strong>Reading the evidence:</strong> nine examples have source errors and remain diagnostic drafts. The API gateway example is source-qualified by the reader. Provider validation and live Azure checks were not performed.</p><p><strong>Reference drift:</strong> original Microsoft links are preserved. Some now redirect to landing pages, and the former Synapse article now presents Fabric. These portfolios follow the Terraform source, with differences recorded in each evidence section.</p><p>Each portfolio includes local SVGs, editable Draw.io sheets, verified Azure icons, source links, findings and saved layouts. ML compute and Spark settings are grouped with their workspaces; no unapproved icon substitution is used.</p><p><a href="../../../../architecture/complex-ten-evaluation/2026-10-25/README.md">Evaluation notes and review order</a> · <a href="../../composed-portfolio/v2/index.html">Compare the earlier five examples</a></p><p>These are repeatable curated compositions. Automatic layout quality on arbitrary repositories, provider validation and live-cloud agreement remain separate evaluation goals.</p></footer><script>'+script+'</script></body></html>\n'
    return value.encode()


if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--target-root',required=True);p.add_argument('--toolkit-root',required=True)
    p.add_argument('--package',action='append',required=True);p.add_argument('--out',required=True)
    a=p.parse_args();root=Path(a.target_root).resolve();toolkit=Path(a.toolkit_root).resolve()
    if root==toolkit or root.is_relative_to(toolkit) or toolkit.is_relative_to(root): raise ValueError('Roots must be distinct siblings')
    compose.boot(toolkit);out=compose.architecture.architecture_output(root,a.out)
    payload=build(root,out,a.package)
    print('Planned output: '+str(out/'index.html'),flush=True)
    compose.engine.publish_bundle(out,{'index.html':payload})
