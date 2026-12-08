#!/usr/bin/env python3
"""Shot lists for web/scripts/showcase.ts (README.md in this folder).

  python3 shots.py portrait|landscape [city,city…] > shots.json   # city shots, ids <city>_<kind>_<p|l>
  python3 shots.py minigames <repo> > mg.json                     # every Gallery minigame, played by the monkey

Kinds per city: lm (approach to a landmark model, postcard), lm2, drift (top-down, drifts and a
donut), cockpit, nature (bridges, hills, water, ferries), radio (radio on, phone Radio app).
"""
import json, re, sys
R = [{'t':0.4,'radio':True},{'t':1.4,'phone':'radio'},{'t':3.2,'phone':False}]
def L(k, cam, frm, to, speed=16, seconds=7, **kw):
    d = dict(k=k, camera=cam, frm=frm, to=to, speed=speed, seconds=seconds); d.update(kw); return d
lm = lambda x: {'landmark': x}
C = {
 'nyc': dict(car='taxi_classic', shots=[
  L('lm','chase',lm('times_square'),lm('empire_state'),15,8,startBeforeM=420),
  L('lm2','chase',lm('grand_central'),lm('chrysler'),15,7,startBeforeM=380),
  L('drift','topdown',lm('one_bryant_park'),lm('rockefeller'),21,7,drift=True,actions=[{'t':4.6,'donut':1.8}]),
  L('cockpit','cockpit',lm('washington_arch'),lm('flatiron'),18,6,startBeforeM=700),
  L('nature','chase',{'road':'Brooklyn Bridge','pick':'west'},{'road':'Brooklyn Bridge','pick':'east'},20,8,skipM=380,actions=[{'t':4,'camera':'high'}]),
  L('radio','chase',lm('carnegie_hall'),lm('central_park'),14,10,startBeforeM=600,actions=R),
 ]),
 'prague': dict(car='lidovka', shots=[
  L('lm','chase',lm('st_nicholas'),lm('prague_castle'),14,8,startBeforeM=500),
  L('lm2','chase',lm('powder_tower'),lm('tyn_church'),13,7,startBeforeM=350),
  L('drift','topdown',lm('old_town_square'),lm('dancing_house'),21,7,drift=True,skipM=80,actions=[{'t':4.8,'donut':1.8}]),
  L('cockpit','cockpit',{'road':'Nuselský most','pick':'north'},{'road':'Nuselský most','pick':'south'},20,6),
  L('nature','chase',lm('national_theatre'),lm('petrin_tower'),14,8,startBeforeM=700,actions=[{'t':4,'camera':'high'}]),
  L('radio','chase',lm('wenceslas_square'),lm('national_museum'),13,10,startBeforeM=650,actions=R),
 ]),
 'tokyo': dict(car='taxi_kumo', shots=[
  L('lm','chase',lm('hamarikyu'),lm('tokyo_tower'),15,8,startBeforeM=500),
  L('lm2','chase',lm('sumida_river'),lm('skytree'),15,7,startBeforeM=500),
  L('drift','topdown',lm('ginza_clock'),lm('kabukiza'),21,7,drift=True,actions=[{'t':4.6,'donut':1.8}]),
  L('cockpit','cockpit',{'road':'Circle 1','pick':'west'},{'road':'Circle 1','pick':'north'},22,6,skipM=200),
  L('nature','high',lm('tsukiji_outer'),lm('kachidoki_bridge'),18,8,startBeforeM=600,actions=[{'t':4,'camera':'chase'}]),
  L('radio','chase',lm('kanda_myojin'),lm('akihabara'),14,10,startBeforeM=600,actions=R),
 ]),
 'moscow': dict(car='sedan_sokol', shots=[
  L('lm','chase',lm('bolshoi'),lm('st_basils'),14,8,startBeforeM=450),
  L('lm2','chase',lm('manege'),lm('christ_saviour'),15,7,startBeforeM=500),
  L('drift','topdown',lm('lubyanka_square'),lm('red_gates'),21,7,drift=True,actions=[{'t':4.6,'donut':1.8}]),
  L('cockpit','cockpit',lm('house_on_embankment'),lm('borovitskaya_tower'),18,6,startBeforeM=600),
  L('nature','high',lm('tretyakov'),lm('zaryadye'),18,8,startBeforeM=700,actions=[{'t':4,'camera':'chase'}]),
  L('radio','chase',lm('pushkin_square'),lm('bolshoi'),14,10,startBeforeM=600,actions=R),
 ]),
 'istanbul': dict(car='taxi_ceylan', shots=[
  L('lm','chase',lm('grand_bazaar'),lm('hagia_sophia'),14,8,startBeforeM=500),
  L('lm2','chase',lm('hippodrome'),lm('blue_mosque'),13,7,startBeforeM=350),
  L('drift','topdown',lm('taksim_square'),lm('istiklal_avenue'),21,7,drift=True,actions=[{'t':4.6,'donut':1.8}]),
  L('cockpit','cockpit',lm('new_mosque'),lm('galata_tower'),17,6,startBeforeM=700),
  L('nature','chase',{'road':'15 Temmuz Şehitler Köprüsü','pick':'west'},{'road':'15 Temmuz Şehitler Köprüsü','pick':'east'},22,8,skipM=150,actions=[{'t':4,'camera':'high'}]),
  L('radio','chase',lm('sirkeci_station'),lm('topkapi_palace'),14,10,startBeforeM=600,actions=R),
 ]),
 'rio': dict(car='mini_tatu', shots=[
  L('lm','chase',lm('parque_lage'),lm('corcovado_summit'),14,8,startBeforeM=700),
  L('lm2','chase',lm('santa_teresa'),lm('lapa_arches'),14,7,startBeforeM=500),
  L('drift','topdown',lm('copacabana_beach'),lm('copacabana_fort'),21,7,drift=True,actions=[{'t':4.6,'donut':1.8}]),
  L('cockpit','cockpit',lm('arpoador'),lm('copacabana_beach'),20,6,startBeforeM=900),
  L('nature','high',lm('botafogo_cove'),lm('urca_wall'),18,8,startBeforeM=900,actions=[{'t':4,'camera':'chase'}]),
  L('radio','chase',lm('flamengo_park'),lm('gloria_church'),14,10,startBeforeM=600,actions=R),
 ]),
 'hongkong': dict(car='taxi_hk_red', shots=[
  L('lm','chase',lm('hong_kong_park'),lm('victoria_peak'),14,8,startBeforeM=700),
  L('lm2','high',lm('old_supreme_court'),lm('central_ferry_pier'),15,7,startBeforeM=500,actions=[{'t':3.5,'camera':'chase'}]),
  L('drift','topdown',lm('blue_house'),lm('convention_centre'),21,7,drift=True,actions=[{'t':4.6,'donut':1.8}]),
  L('cockpit','cockpit',{'road':'Gascoigne Road Flyover','pick':'west'},{'road':'Gascoigne Road Flyover','pick':'east'},20,6,skipM=100),
  L('nature','high',lm('space_museum'),lm('clock_tower'),15,8,startBeforeM=500,actions=[{'t':4,'camera':'chase'}]),
  L('radio','chase',lm('noonday_gun'),lm('central_plaza'),14,10,startBeforeM=700,actions=R),
 ]),
}
if sys.argv[1] == 'minigames':
    txt = open(sys.argv[2] + '/content/minigames/catalog.yaml').read()
    shots = []
    for m in re.finditer(r"\{id: ([a-z_]+), engine: ([a-z]+)", txt):
        i, e = m.groups()
        if e == 'drive':
            continue  # taxi, drift, sprint run in the world
        mode = 'tap' if e in ('board', 'tiles', 'puzzle', 'cards', 'dice', 'service', 'rhythm') else 'flick'
        shots.append({'id': 'mg_' + i, 'mg': i, 'orient': 'portrait', 'seconds': 4, 'preroll': 5, 'mode': mode, 'every': 0.5, 'seed': 11, 'level': 2})
    json.dump(shots, sys.stdout, indent=0)
    sys.exit()
orient = sys.argv[1]; cities = sys.argv[2].split(',') if len(sys.argv) > 2 else list(C)
out = []
for c in cities:
    for s in C[c]['shots']:
        d = {'id': f"{c}_{s['k']}_{orient[0]}", 'city': c, 'orient': orient, 'seconds': s['seconds'], 'camera': s['camera'], 'from': s['frm'], 'to': s['to'], 'speed': s['speed'], 'preroll': 1.5, 'car': C[c]['car']}
        for k in ('drift','skipM','startBeforeM','actions'):
            if k in s: d[k] = s[k]
        if s['camera'] == 'cockpit':
            d['tune'] = {'camera.cockpit.pitchDeg': -11.0 if orient == 'portrait' else -3.0, 'camera.cockpit.eyeHeightM': 1.5}
        d['postcardS'] = 1.6
        out.append(d)
json.dump(out, sys.stdout, indent=0)
