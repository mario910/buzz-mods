"""Check a full local nine-character direct import. No disc data is checked in."""
from pathlib import Path
import zipfile,re
from io import BytesIO
from buzzmod import roster_archives
import sys
pack=zipfile.ZipFile(sys.argv[1])
def archive(name):
 return zipfile.ZipFile(BytesIO(pack.read('assets/'+name)))
models=archive('GLOBAL.PAK')
for actor in 'Stevie Nerd Pelvis ActionGirl Gina Ash Napoleon Sakura CaveGirl'.split():
 for i in range(1,5):
  for ext in 'emo ean ema ete esc esh'.split():
   key=f'Global/GRAPHICS/BZ3_CONTESTANTS/BZ3_{actor.upper()}/{actor}{i}.{ext}'
   assert models.read(key),key
cast=[5,2,3,8,12,13,18,25,35]
for lang, comments, speech_file in roster_archives(pack)[1]:
 text=archive(comments).read(lang+'/COMMENTARY/comments.dat')
 code=archive(speech_file).read(lang+'/SCRIPTS/speechinfo.clu')
 count=0
 for uid in cast:
  files=archive(f'CHRSND{uid:02}.PAK').namelist()
  entries=re.findall(rb'\n80(\d{7}),'+str(uid).encode()+rb',\[',text)
  assert all(any(e.startswith(b) for e in entries) for b in [b'24080',b'24127',b'24925',b'24926']),(lang,uid,entries)
  for e in entries:
   assert b'90'+e+b'\0' in code and any(n.startswith(lang+'/Audio/Commentary/PreLoaded/90'+e.decode()) for n in files)
   count+=1
 print(lang,count)
