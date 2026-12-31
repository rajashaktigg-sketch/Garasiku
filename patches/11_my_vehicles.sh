#!/usr/bin/env bash
# Patch 11: ganti nama jadi My Vehicles, deskripsi & teks HP bahasa Inggris (2.4.0)
set -e
python3 - <<'PYEOF'
import json
J='src/main/java/id/garasiku/'; A='src/main/resources/assets/garasiku/'
def read(p): return open(p,encoding='utf-8').read()
def write(p,s): open(p,'w',encoding='utf-8').write(s)
def sub(p,old,new):
    s=read(p); assert s.count(old)==1,(p,old,s.count(old)); write(p,s.replace(old,new))
p='src/main/resources/fabric.mod.json'; d=json.loads(read(p))
d['name']='My Vehicles'
d['description']='Build, paint and drive cars, motorcycles, buses and trucks. Multiple seats, fuel, repairs, horns, sirens and an in-game phone with GPS.'
write(p,json.dumps(d,indent=2))
for lang in ('en_us','id_id'):
    p=A+'lang/%s.json'%lang; d=json.loads(read(p))
    d['key.category.garasiku.main']='My Vehicles'; d['itemGroup.garasiku']='My Vehicles'
    write(p,json.dumps(d,ensure_ascii=False,indent=1))
# teks HP yang tertanam -> Inggris
p=J+'client/PhoneScreen.java'
for old,new in (('"Jam", "Peta", "Chat", "Calc", "Musik"','"Time", "Map", "Chat", "Calc", "Music"'),
    ('"HP"','"Phone"'),('"Tandai sini"','"Mark here"'),('"Hapus"','"Clear"'),
    ('"Aku OTW!", "Tunggu ya", "Jemput aku dong", "Kirim lokasiku"','"On my way!", "Wait for me", "Pick me up", "Send location"'),
    ('text.equals("Kirim lokasiku")','text.equals("Send location")'),('"Posisiku: "','"My position: "'),
    ('"Hari ke-"','"Day "'),('"Musik HP"','"Music"'),('"Sedang diputar" : "Berhenti"','"Playing" : "Stopped"')):
    sub(p,old,new)
sub(J+'client/GpsMap.java','"U", cx','"N", cx')
s=read('gradle.properties')
import re
write('gradle.properties',re.sub(r'(?m)^mod_version=.*','mod_version=2.4.0',s))
print('patch 11 selesai')
PYEOF
# SELESAI-PENUH
