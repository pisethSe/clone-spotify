"""Render the two original instrumental previews for each Sidewave album."""
from pathlib import Path
import math, re, struct, random, subprocess, tempfile, wave, json
root=Path(__file__).resolve().parents[1]
rows=[
('nova-lane','Nova Lane','Dream pop','violet-skies','Past Midnight','Neon Rain','Slow Motion','Soft lights',True,0,8,52,100,'#9a95ef'),
('orchard-vale','Orchard Vale','Indie folk','the-long-way','Wood and Water','Paper Maps','By the Pines','Open roads',True,1,10,50,86,'#efb072'),
('violet-relay','Violet Relay','Electronic','glass-hours','Halogen','Prism Shift','Afterimage','Club windows',True,2,9,45,123,'#5ab9dc'),
('mare-sol','Maré Sol','R&B','soft-tides','Salt Air','April Sun','Driftwood','Sunday coast',True,3,13,48,84,'#e2d078'),
('saint-static','Saint Static','Hip-hop','night-service','Night Routes','Block Seven','Turnstiles','Night drives',False,6,12,43,96,'#fb89ae'),
('june-harbor','June Harbor','Ambient','open-window','Still Life','North Glass','Hush','Deep focus',True,5,14,53,72,'#53d8c8'),
('west-of-arden','West of Arden','Alt rock','after-the-bridge','Southbound','Cut Across','Loose Ends','Backstage',False,4,11,47,112,'#ec8965'),
('olive-coast','Olive Coast','Jazz','blue-hour','In the Round','Second Set','Amber Room','Closing time',True,7,15,46,94,'#daa567')]
def slug(v):return v.lower().replace(' ','-')
def note(n):return math.tau*440*2**((n-69)/12)
def render(name,base,bpm,variant,index):
    beat=60/bpm
    rate=22050
    randomizer=random.Random(name)
    score=[0,7,12,16,14,12,7,4,5,12,16,21,19,16,12,9] if not variant else [12,16,19,23,21,16,19,14,9,12,16,19,14,12,7,9]
    tones=[note(base+x) for x in score]
    low=[note(base+x) for x in ([-12,-15,-7,-12] if variant else [-12,-12,-7,-7])]
    frames=bytearray()
    length=12*beat
    for n in range(round(rate*length)):
        t=n/rate; step=int(t/beat*2); d=t-step*.5*beat; pos=t%beat
        pitch=tones[(step+index*2)%16]
        f=low[int(t/beat/4)%4]
        tone=(math.sin(pitch*d)+.26*math.sin(pitch*2*d)+.15*math.sin(pitch*1.002*d))*min(1,d*85)*math.exp(-(4+index%3)*d)*min(1,(beat*.5-d)*58)
        bass=math.sin(f*t)*(.7+.3*math.cos(math.tau*t/beat))*min(1,(t%(beat*4))*50,((beat*4)-t%(beat*4))*50)
        kick=math.sin(math.tau*(54*pos-1.8*math.exp(-28*pos)))*math.exp(-16*pos)
        hat=(randomizer.random()-.5)*math.exp(-57*d)*(.18 if step%2 else .07)
        pad=(math.sin(note(base+7)*t)+math.sin(note(base+12)*t))*math.sin(math.pi*t/(4*beat))**2
        sample=.28*tone+.18*bass+.085*pad+(.15*kick+hat if index!=5 else 0)
        frames+=struct.pack('<h',round(sample*min(1,t*22,max(0,(length-t)*3))*32767))
    with tempfile.TemporaryDirectory() as folder:
        wav=Path(folder)/'new.wav'
        with wave.open(str(wav),'wb') as out:
            out.setparams((1,2,rate,0,'NONE','not compressed'))
            out.writeframes(frames)
        target=root/'assets/previews'/(slug(name)+'.mp3')
        subprocess.run(['ffmpeg','-y','-loglevel','error','-i',str(wav),'-b:a','48k',str(target)],check=True)
        return round(float(subprocess.check_output(['ffprobe','-v','error','-show_entries','format=duration','-of','csv=p=0',str(target)]))*1000)
def insert(table,cols,values):
    return 'INSERT INTO '+table+'('+cols+') VALUES\n  '+',\n  '.join('('+', '.join(str(i) if type(i)==int else "'"+str(i).replace("'","''")+"'" for i in row)+')' for row in values)+'\nON CONFLICT DO NOTHING;\n'
albums=[];tracks=[];profiles=[];dates=[];data=[]
for i,(aid,artist,genre,single,title,a,b,listname,verified,photo,cover,base,bpm,color) in enumerate(rows):
    album=slug(title)
    day='2026-12-%02d'%(15-i)
    earlier='2026-08-%02d'%(6+i)
    profiles.append((aid,str(verified).lower()))
    dates.extend([(single,earlier),(album,day)])
    albums.append((album,title,aid,'Album',color))
    items=[]
    for k,song in enumerate([a,b]):
        ms=render(song,base,bpm+k*4,k,i)
        tracks.append((slug(song),album,song,genre,ms,'/_cdn/static/'+slug(song)+'.mp3',k+1,8+i*2+k,'true'))
        items.append(dict(id=slug(song),title=song,ms=ms))
    data.append(dict(id=aid,artist=artist,genre=genre,single=single,album=album,title=title,list=listname,photo=photo,cover=cover,verified=verified,
                     date=day,earlier=earlier,tracks=items,picks=[single,rows[(i+3)%8][3],slug(a),rows[(i+5)%8][3],slug(b)],color=color))
sql="""-- Editorial data is independent of listener documents. Reruns preserve changes.
CREATE TABLE IF NOT EXISTS sidewave_artist_profiles (
  artist_id text PRIMARY KEY REFERENCES sidewave_artists ON DELETE CASCADE,
  verified boolean NOT NULL DEFAULT false
);
CREATE TABLE IF NOT EXISTS sidewave_release_dates (
  album_id text PRIMARY KEY REFERENCES sidewave_albums ON DELETE CASCADE,
  released_on date NOT NULL
);
CREATE INDEX IF NOT EXISTS sidewave_audience_opt_in ON sidewave_listener_state(user_id)
 WHERE data->'artistPrefs'->>'contribute'='true';
"""
sql+=insert('sidewave_albums','id,title,artist_id,kind,color',albums)+insert('sidewave_tracks','id,album_id,title,genre,duration_ms,preview_path,track_number,sort_order,published',tracks)
sql+=insert('sidewave_artist_profiles','artist_id,verified',profiles)+insert('sidewave_release_dates','album_id,released_on',dates)
(root/'backend/postgres/012_artists.sql').write_text(sql)
(root/'lib/features/catalog/album_data.dart').write_text('// Generated by tool/artist_sessions.py\nconst albumData = <Map<String, Object>>'+json.dumps(data,ensure_ascii=False)+';\n')
print(len(tracks),'tracks')

