import json
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile
from buzzmod import EDITIONS, build, init, validate, resource_archive
from editor import apply, project, save, schema_for


class SDKTest(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name)

    def test_regional_archives(self):
        self.assertEqual(len(EDITIONS), 6)
        for title, languages in EDITIONS.items():
            self.assertTrue(resource_archive(title + '_GLOBALSCRIPTS.SDAT'))
            for lang in languages:
                self.assertTrue(resource_archive(lang + '.PAK'))
                self.assertTrue(resource_archive(title + '_' + lang + 'SCRIPTS.SDAT'))
        for invalid in ('BCUS98209_POL.EDAT', 'BCES00647_USA.EDAT', '../POL.PAK', 'XYZ.PAK'):
            self.assertFalse(resource_archive(invalid))

    def test_menu_text_limit(self):
        folder = self.root / 'assets'
        init(folder, 'assets')
        path = folder / 'manifest.json'
        data = json.loads(path.read_text())
        data['translations'] = {'pl': {'hint': 'a' * 119 + '😀'}}
        path.write_text(json.dumps(data))
        with self.assertRaisesRegex(ValueError, 'pl.hint'):
            validate(folder)

    def test_build(self):
        for kind in ('gameplay','frontend','assets'):
            folder=self.root/kind
            init(folder,kind)
            out=self.root/(kind+'.buzzmod')
            build(folder,out)
            first=out.read_bytes()
            build(folder,out)
            self.assertEqual(out.read_bytes(),first)
            with ZipFile(out) as z:
                self.assertIsNone(z.testzip())
                self.assertIn('manifest.json',z.namelist())
            (folder/'recipe.bmm').write_bytes(b'local input')
            with self.assertRaises(ValueError):
                validate(folder)

    def test_wasm_contract(self):
        import shutil
        folder=self.root/'example'
        shutil.copytree(Path(__file__).resolve().parents[1]/'examples/api6-wasm', folder)
        validate(folder)
        manifest=folder/'manifest.json'
        data=json.loads(manifest.read_text())
        manifest.write_text(json.dumps({**data,'apiVersion':5}))
        with self.assertRaisesRegex(ValueError,'API 6'):
            validate(folder)
        manifest.write_text(json.dumps(data))
        (folder/'wasm/upper.cpp').unlink()
        with self.assertRaisesRegex(ValueError,'missing WASM'):
            validate(folder)

    def test_resource_contract(self):
        folder=self.root/'local.resources'
        init(folder,'assets')
        path=folder/'manifest.json'
        data=json.loads(path.read_text(encoding='utf8'))
        for patch in [{'target':'x'}, {'required':'GLOBAL.PAK'}, {'required':['bad']}, {'schema':True}]:
            path.write_text(json.dumps({**data,'resources':{**data['resources'],**patch}}),encoding='utf8')
            with self.assertRaises(ValueError):
                validate(folder)

    def test_external_save(self):
        path=self.root/'open.buzz.json'
        baseline=save(path,{'revision':1})
        baseline=save(path,{'revision':2},baseline)
        path.write_bytes(b'changed elsewhere')
        with self.assertRaises(ValueError):
            save(path,{'revision':3},baseline)
        self.assertEqual(path.read_bytes(),b'changed elsewhere')

    def test_editor(self):
        schema=schema_for(Path(__file__).resolve().parents[1]/'examples/api5-questions')
        path=self.root/'test.buzz.json'
        doc=project(path,schema)
        fields=['Q','One','Two','Three','Four','B','15','hint','double']
        apply(schema,doc,{},fields)
        save(path,doc)
        doc=project(path,schema)
        row=doc['questions'][0]
        self.assertEqual(row['mod_question']['fields']['seconds'],15)
        self.assertEqual(row['translations']['pl']['correct_index'],1)
        fields[6]='61'
        with self.assertRaises(ValueError):
            apply(schema,doc,row,fields)
        fields[6]='30'
        apply(schema,doc,row,fields)
        self.assertEqual(len(doc['questions']),1)
        self.assertEqual(row['mod_question']['fields']['seconds'],30)


if __name__=='__main__':
    unittest.main()
