"""Schema-driven editor for the SDK's own question types."""
import copy
import json
import os
import re
import tempfile
import uuid
from pathlib import Path


def schema_for(source):
    schema=json.loads((source/'question.json').read_text(encoding='utf8'))
    if not re.fullmatch(r'[A-Za-z][A-Za-z0-9._-]{0,59}',schema['type']):
        raise ValueError('invalid type')
    fields=schema['fields']
    if not isinstance(fields,dict) or len(fields)>20:
        raise ValueError('specify at most 20 custom fields')
    for key,spec in fields.items():
        if not re.fullmatch('[a-z][a-z0-9_]*',key) or spec['kind'] not in ('choice','text','integer'):
            raise ValueError(key)
        if spec['kind']=='choice' and not spec.get('options'):
            raise ValueError('empty options for '+key)
    return schema


def project(path,schema):
    if not path.exists():
        lang=schema.get('language','en')
        return dict(format='buzz-question-studio',version=2,
                    pack=dict(title=schema['type'],language=lang,languages=[lang]),questions=[])
    data=json.loads(path.read_text(encoding='utf8'))
    if data.get('format')!='buzz-question-studio' or data.get('version')!=2:
        raise ValueError('expected a Question Studio v2 project')
    return data


def apply(schema,doc,row,values):
    q,a,b,c,d,correct,*fields=values
    if not all(s.strip() for s in (q,a,b,c,d)) or correct not in 'ABCD' or len(correct)!=1:
        raise ValueError('Complete the question, answers and correct letter')
    extra=dict(row.get('mod_question',{}).get('fields',{}))
    for (key,spec),v in zip(schema['fields'].items(),fields,strict=True):
        if spec['kind']=='integer':
            v=int(v)
            if not spec.get('min',-2147483648)<=v<=spec.get('max',2147483647):
                raise ValueError(key+' outside range')
        elif spec['kind']=='choice' and v not in spec['options']:
            raise ValueError(key+' invalid choice')
        elif spec.get('required') and not v.strip():
            raise ValueError('missing '+key)
        extra[key]=v
    lang=row.get('language',doc['pack']['language'])
    main=dict(question=q,answers=[a,b,c,d],correct_index='ABCD'.index(correct))
    row.update(main,language=lang,mod_question=dict(type=schema['type'],fields=extra))
    row.setdefault('translations',{}).setdefault(lang,{}).update(main)
    if 'id' not in row:
        row.update(id=str(uuid.uuid4()),difficulty=2,category=0,subject=0)
        doc['questions'].append(row)


def snapshot(path):
    try:
        return path.read_bytes()
    except FileNotFoundError:
        return None


def save(path,data,expected=None):
    with tempfile.TemporaryDirectory(dir=path.parent) as tmp:
        staged=Path(tmp)/'project'
        staged.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
        if snapshot(path)!=expected:
            raise ValueError('Project changed on disk. Reopen it before saving.')
        written=staged.read_bytes()
        os.replace(staged,path)
        return written


def edit(a):
    import tkinter as tk
    from tkinter import ttk, messagebox
    if not a.out or not a.out.name.endswith('.buzz.json'):
        raise ValueError('specify --out project.buzz.json')
    schema=schema_for(a.source)
    baseline=snapshot(a.out)
    doc=project(a.out,schema)
    root=tk.Tk()
    root.title(schema['type']+' | Buzz SDK')
    form=ttk.Frame(root,padding=16)
    form.grid(sticky='nsew')
    options=ttk.Combobox(form,width=70,state='readonly')
    options.grid(columnspan=2,sticky='ew',pady=6)
    controls=[]
    basic=[(s,{}) for s in ['Question','A','B','C','D']]
    basic.append(('Correct',dict(kind='choice',options=list('ABCD'))))
    for i,(name,spec) in enumerate(basic+list(schema['fields'].items()),1):
        ttk.Label(form,text=spec.get('label',name)).grid(row=i,column=0,sticky='w',padx=8)
        var=tk.StringVar()
        controls.append(var)
        field=ttk.Combobox(form,textvariable=var,state='readonly',values=spec['options']) if spec.get('kind')=='choice' else ttk.Entry(form,textvariable=var)
        field.grid(row=i,column=1,sticky='ew',pady=3)
    form.columnconfigure(1,weight=1)
    rows=[]
    def select(event=None):
        row=rows[options.current()]
        fields=row.get('mod_question',{}).get('fields',{})
        values=[row.get('question',''),*row.get('answers',['']*4),'ABCD'[row.get('correct_index',0)]]
        for k,f in schema['fields'].items():
            values.append(fields.get(k,f.get('default','')))
        for var,v in zip(controls,values,strict=True):
            var.set(v)
    def refresh():
        rows[:]=[{}]+[q for q in doc['questions'] if q.get('mod_question',{}).get('type')==schema['type']]
        options['values']=['+ New question']+[f"{i}. {r['question']}" for i,r in enumerate(rows[1:],1)]
        options.current(0)
        select()
    def commit():
        nonlocal doc,baseline
        try:
            selected=rows[options.current()]
            candidate=copy.deepcopy(doc)
            row=next((q for q,old in zip(candidate['questions'],doc['questions']) if old is selected),{})
            if row.get('correct_indices'):
                raise ValueError('Edit multiple answers in Question Studio')
            apply(schema,candidate,row,[v.get() for v in controls])
            baseline=save(a.out,candidate,baseline)
            doc=candidate
            refresh()
        except (ValueError,OSError) as exc:
            messagebox.showerror('Cannot save',str(exc))
    options.bind('<<ComboboxSelected>>',select)
    ttk.Button(form,text='Save question',command=commit).grid(column=1,sticky='e',pady=10)
    refresh()
    root.mainloop()
