#!/usr/bin/env python3
"""Buzz Mod SDK. All installation commands target a user-selected runtime."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
from zipfile import ZipFile, ZipInfo

ID = re.compile(r"[a-z][a-z0-9_-]*(?:[.][a-z0-9_-]+)*")
ENTRY = 'scripts/main.lua'


EDITIONS = {
    'BCES00647': 'CRO CZE GRC POL RUS'.split(),
    'BCES00644': 'DEU FRA INE ITA NLD'.split(),
    'BCES00645': 'ESP INE PRT'.split(),
    'BCES00440': 'AUS GBR INE'.split(),
    'BCES00646': 'DNK FIN INE NOR SWE'.split(),
    'BCUS98209': ['USA'],
}


def resource_archive(key):
    if re.fullmatch(r'(?:GLOBAL(?:SCRIPTS)?|CHRSND[0-9]{2})[.]PAK', key):
        return True
    for title, languages in EDITIONS.items():
        if key == title + '_GLOBALSCRIPTS.SDAT':
            return True
        for lang in languages:
            if key in (lang + '.PAK', lang + 'SCRIPTS.PAK', title + '_' + lang + '.EDAT',
                       title + '_' + lang + 'SCRIPTS.SDAT'):
                return True
    return False


def roster_archives(pack):
    target = json.loads(pack.read('resources.json'))['contract'].split()[2]
    title = target.removesuffix('-disc')
    updated = title == target
    scripts = ['GLOBALSCRIPTS.PAK']
    if updated:
        scripts.append(title + '_GLOBALSCRIPTS.SDAT')
    speech = [(lang, title + '_' + lang + '.EDAT', title + '_' + lang + 'SCRIPTS.SDAT')
              if updated else (lang, lang + '.PAK', lang + 'SCRIPTS.PAK')
              for lang in EDITIONS[title]]
    return scripts, speech


def check(ok, message):
    if not ok:
        raise ValueError(message)


def init(root, kind):
    check(ID.fullmatch(root.name) and len(root.name) <= 60, 'use a lowercase mod ID for the directory')
    root.mkdir(parents=True)
    data = dict(id=root.name, name=root.name, version='1.0.0', apiVersion=5, type=kind)
    if kind == 'assets':
        data['resources'] = dict(id='local', schema=1, required=['GLOBAL.PAK'])
        data['studio'] = dict(entry='studio/main.lua')
        (root / 'studio').mkdir()
        (root / 'studio/main.lua').write_text("""return Studio.tools.register {
    sources = {{id='input', label='Local text file', kind='file'}},
    build = function(form)
        local text = Studio.file((assert(form.input, 'Select a file')))
        Studio.write('GLOBAL.PAK','Global/Example/readme.txt',text)
        return 'Added one local file'
    end
}
""", encoding='utf-8')
    else:
        data['entry'] = ENTRY
        (root / 'scripts').mkdir()
        code = ("Buzz.on('frontend.boot', function() Buzz.log('Ready') end)\n"
                if kind == 'frontend' else
                "Buzz.hook.after('CalculatePositions', function() Buzz.log('Score updated') end)\n")
        (root / ENTRY).write_text(code, encoding='utf-8')
    (root / 'manifest.json').write_text(json.dumps(data, indent=2)+'\n', encoding='utf-8')


def validate(root):
    data = json.loads((root / 'manifest.json').read_text(encoding='utf-8'))
    check(data['id']!='packs' and ID.fullmatch(data['id']) and len(data['id']) <= 60, 'invalid ID')
    check(re.fullmatch(r'\d+\.\d+\.\d+', data['version']), 'use major.minor.patch')
    check(type(data['apiVersion']) is int and data['apiVersion'] in range(1,7), 'unsupported API')
    check(data['name'].strip(), 'empty name')
    for locale, labels in data.get('translations', {}).items():
        for key, value in labels.items():
            # Match QString::size() in Studio's menu publisher.
            check(isinstance(value, str) and len(value.encode('utf-16-le')) <= 240
                  and not any(c in value for c in '\r\n\t'), f'invalid menu text {locale}.{key}')
    if data['apiVersion'] >= 4:
        check(not {'hooks','event','events'}.intersection(data), 'register events and hooks in Lua')
    if data['apiVersion'] >= 5:
        check(data['type'] in ('assets','gameplay','frontend','roundLibrary','studio'), 'unknown type')
        check(data.get('language','all')=='all','API 5 packages must be global')
        if 'studio' in data:
            entry=data['studio']['entry']
            check(entry.startswith('studio/') and entry.endswith('.lua'), 'invalid Studio entry')
        if data['type']=='studio':
            check('resources' not in data and data['studio']['output'] in ('text','questions'),'invalid tool output')
        elif data['type']!='assets':
            check(data.get('entry'), 'missing entry')
        if data['type']=='assets' or 'resources' in data or ('studio' in data and data['type']!='studio'):
            spec=data.get('resources')
            check(isinstance(spec,dict) and type(spec.get('schema')) is int and spec['schema']>0
                  and ID.fullmatch(spec.get('id','')) and len(spec['id'])<=60 and spec['id']!='packs',
                  'invalid resource contract')
            check(re.fullmatch(r'any|quizworld|[A-Z]{4}[0-9]{5}',spec.get('target','any')), 'invalid target')
            required=spec.get('required',[])
            check(isinstance(required,list) and all(resource_archive(key) for key in required), 'invalid required archives')
    names, files = set(), []
    for path in sorted(root.rglob('*')):
        key = path.relative_to(root).as_posix()
        check(not path.is_symlink() and not any(x.startswith('.') for x in path.relative_to(root).parts),
              'remove links or hidden files: '+key)
        if path.is_dir() or key=='README.md':
            continue
        check(path.is_file() and key.lower() not in names and not re.search(r'[:\\]|\.\.',key),key)
        check(path.suffix.lower() not in ('.pak','.iso','.bmm','.buzzmod','.buzzresources','.exe','.dll'),key)
        names.add(key.lower())
        files.append((key,path))
    keys = {k for k,_ in files}
    for owner in [data,data.get('studio',{})]:
        if 'entry' in owner:
            check(owner['entry'] in keys,'missing '+owner['entry'])
    generated={'studio/'+path.stem+'.wasm' for key,path in files if key.startswith('wasm/') and path.suffix=='.cpp'}
    for key,path in files:
        if key.endswith('.lua'):
            content=path.read_text(encoding='utf-8')
            for module in re.findall(r"""Studio\.wasm\(\s*['"]([^'"]+)['"]""",content):
                check(data['apiVersion']==6 and 'studio' in data, 'WASM requires API 6 Studio')
                check(module in generated or module in keys,'missing WASM module '+module)
            for ref in re.findall(r"""(?:Buzz|Studio)\.include\(\s*['"]([^'"]+)['"]""",content):
                check(ref in keys,'missing include '+ref)
    if any(k.startswith('wasm/') or k.endswith('.wasm') for k in keys):
        check(data['apiVersion']==6 and 'studio' in data, 'WASM requires API 6 Studio')
    return data,files


def compile_wasm(root, files):
    """Compile the SDK convention wasm/name.cpp into studio/name.wasm."""
    for key,path in files:
        if not key.startswith('wasm/') or path.suffix!='.cpp':
            continue
        check(re.fullmatch(r'wasm/[A-Za-z0-9_-]+[.]cpp',key), 'invalid WASM source')
        dest='studio/'+path.stem+'.wasm'
        check(not any(k.lower()==dest.lower() for k,_ in files), 'remove prebuilt '+dest)
        with tempfile.TemporaryDirectory() as tmp:
            out=Path(tmp)/'module.wasm'
            zig=[os.environ['BUZZ_ZIG']] if os.getenv('BUZZ_ZIG') else [sys.executable,'-m','ziglang']
            subprocess.run(zig+['cc','-target','wasm32-freestanding','-mno-bulk-memory','-std=c++17',
                '-nostdlib','-fno-exceptions','-fno-rtti','-fno-stack-protector','-O2','-g0',
                '-I',str(Path(__file__).resolve().parent/'wasm'),'-Wl,--no-entry',
                '-Wl,--initial-memory=67108864','-Wl,--max-memory=67108864',
                '-Wl,-z,stack-size=524288','-Wl,--export-memory','-Wl,--strip-all',
                str(path.resolve()),'-o',str(out)],check=True)
            blob=out.read_bytes()
            check(len(blob)<=4194304 and blob.startswith(b'\0asm\1\0\0\0'), 'invalid WASM binary')
            yield dest,blob


def build(root,output):
    data,files=validate(root)
    check(root.resolve() not in output.resolve().parents and output.suffix=='.buzzmod','write .buzzmod outside source')
    output.parent.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as tmp:
        staged=Path(tmp)/'build'
        with ZipFile(staged,'w') as archive:
            for key,path in files:
                if not key.startswith('wasm/'):
                    archive.writestr(ZipInfo(key),path.read_bytes())
            for key,blob in compile_wasm(root,files):
                archive.writestr(ZipInfo(key),blob)
        with ZipFile(staged) as archive:
            check(archive.testzip() is None,'bad package')
        os.replace(staged, output)
    return data


def invoke(args,rt,cmd,*extra):
    result=subprocess.run([args.studio,'--mods',cmd,'--runtime',str(rt),*extra],
                          capture_output=True, timeout=180)
    try:
        response=json.loads(result.stdout)
    except (ValueError, UnicodeError) as exc:
        detail=result.stderr.decode('utf-8',errors='replace')[-1000:]
        raise ValueError(f'Studio {cmd} exited with {result.returncode} without JSON. {detail}') from exc
    check(result.returncode==0 and response.get('ok'),response.get('error',cmd))
    return response


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command',choices=['init','validate','build','install','test','watch','resources','simulate','debug','edit'])
    parser.add_argument('source',type=Path)
    parser.add_argument('--type',choices=['assets','frontend','gameplay'],default='frontend')
    parser.add_argument('--studio',default=os.getenv('BUZZ_STUDIO','BuzzQuestionStudio'))
    parser.add_argument('--runtime',type=Path)
    parser.add_argument('--out',type=Path)
    parser.add_argument('--input',action='append',default=[],metavar='NAME=VALUE')
    parser.add_argument('--event')
    parser.add_argument('--players',type=int,choices=range(1,9),default=4)
    parser.add_argument('--context',default='{}')
    parser.add_argument('--expect',default='{}')
    parser.add_argument('--list',action='store_true')
    parser.add_argument('--line',type=int)
    parser.add_argument('--trace',action='store_true')
    a=parser.parse_args()
    if a.command=='edit':
        from editor import edit
        edit(a)
        return
    if a.command=='debug' and not (a.line or a.list):
        a.trace=True
    root=a.source.resolve()
    if a.command=='init':
        init(root,a.type)
        return
    if a.command=='validate':
        print(validate(root)[0]['id'],'OK')
        return
    output=a.out or root.with_suffix(root.suffix+'.buzzmod')
    if a.command=='build':
        build(root,output)
        print(output)
        return
    with tempfile.TemporaryDirectory() as tmp:
        rt=a.runtime
        if a.command in ('simulate','debug','test') or (a.command=='watch' and a.event):
            rt=Path(tmp)/'runtime'
            (rt/'dev_hdd0').mkdir(parents=True)
            installed, pending = set(), set()
            def dependencies(source):
                info = validate(source)[0]
                check(info['id'] not in pending, 'dependency cycle at ' + info['id'])
                pending.add(info['id'])
                for req in info.get('requires', []):
                    key = req['id'] if isinstance(req, dict) else req
                    if key in installed:
                        continue
                    matches = [p.parent for p in root.parent.glob('*/manifest.json')
                               if json.loads(p.read_text(encoding='utf8')).get('id') == key]
                    check(len(matches) == 1, 'expected one sibling mod with ID ' + key)
                    dependencies(matches[0])
                    invoke(a,rt,'install','--file',str(matches[0]))
                    installed.add(key)
                pending.remove(info['id'])
            dependencies(root)
        check(rt and rt.is_dir(),'specify --runtime')
        previous=None
        while True:
            try:
                info,files=validate(root)
                fingerprint=tuple((key,hashlib.sha256(path.read_bytes()).digest()) for key,path in files)
                if fingerprint!=previous:
                    package=Path(tmp)/'package.buzzmod'
                    build(root,package)
                    result=invoke(a,rt,'install','--file',str(package))
                    mod=next(m for m in result['mods'] if m['id']==info['id'])
                    print(mod['id'],mod.get('blocked','installed'),flush=True)
                    if a.command in ('test','simulate','debug') and mod.get('blocked') and info['type']!='studio' and not info.get('resources'):
                        raise ValueError(mod['blocked'])
                    if a.command in ('simulate','debug') or (a.command=='watch' and a.event):
                        from simulate import simulate
                        simulate(a,rt/'mods'/info['id'],info)
                    if a.command=='test' and 'studio' in mod:
                        print(invoke(a,rt,'tool','--id',mod['id'])['tool'])
                    if a.command=='resources':
                        check(a.out,'specify --out')
                        inputs=dict(item.split('=',1) for item in a.input)
                        report=invoke(a,rt,'build-resources','--id',mod['id'],'--inputs',
                                      json.dumps(inputs),'--file',str(a.out))
                        print(report['tool'].get('report',''))
                    previous=fingerprint
            except (OSError,ValueError,KeyError) as e:
                if a.command!='watch':
                    raise
                print(e,file=sys.stderr)
            if a.command!='watch':
                return
            time.sleep(1)


if __name__=='__main__':
    try:
        main()
    except (OSError,ValueError,KeyError,TypeError,AttributeError,subprocess.TimeoutExpired) as e:
        sys.exit(str(e))
