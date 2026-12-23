"""Run trusted local mods against the Studio-generated guest entry."""
import json
from pathlib import Path


def simulate(a, folder, info):
    try:
        from lupa.lua51 import LuaRuntime, LuaError
    except ImportError as e:
        raise ValueError('Install the optional simulator with python -m pip install lupa==2.9') from e
    entry = {'gameplay':'gameplay.lua','frontend':'frontend.lua','roundLibrary':'rounds.lua'}.get(info['type'])
    if not entry:
        raise ValueError('For Studio tools use test or resources')
    source = (folder / entry).read_text(encoding='utf8')
    args = json.loads(a.context)
    if not isinstance(args,dict):
        raise ValueError('context must be a JSON object')
    vm = LuaRuntime(register_eval=False, register_builtins=False, max_memory=64*1024*1024)
    state = vm.globals()
    state.ctx = vm.table_from(args, recursive=True)
    state.seats = a.players
    state.event = a.event
    state.stopline = a.line
    state.trace = a.trace
    state.pause = lambda values: input(values+' [enter=step, c=continue, q=quit] ')
    if a.list:
        for i, line in enumerate(source.splitlines(),1):
            print(f'{i:4} {line}')
        return
    try:
        run = vm.execute(Path(__file__).with_name('simulation.lua').read_text(encoding='utf8'))
        run(vm.compile(source,name='@guest'))
        value = state.result
        def convert(x):
            if hasattr(x, 'items'):
                return {str(k):convert(v) for k,v in x.items()}
            return x
        data = convert(value)
        print(json.dumps(data,ensure_ascii=False,default=str),flush=True)
        for key, expected in json.loads(a.expect).items():
            if data.get(key)!=expected:
                raise ValueError(f'expected {key}={expected}, observed {data.get(key)}')
    except LuaError as e:
        raise ValueError(str(e)) from e
