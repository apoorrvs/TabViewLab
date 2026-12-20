"""Run with an active landscape stream. ADB carries diagnostics only."""
import re,sys,subprocess as sp,time,statistics as stats
if len(sys.argv)!=4 or sys.argv[1] not in ('local.tabview.a9','local.tabview.preview') or sys.argv[3] not in ("usb","wifi"):
 raise SystemExit("Usage: video.py PACKAGE MOTION_EXECUTABLE usb|wifi")
pkg=sys.argv[1]
wifi=sys.argv[3]=="wifi"
def adb(*args):return sp.check_output(['adb','-d',*args],text=True,timeout=8)
def sh(s):return adb('shell',s)
layer=re.search(r'SurfaceView\['+re.escape(pkg)+r'/[^ ]*?\(BLAST\)#\d+',sh('dumpsys SurfaceFlinger --list'))[0]
def sample():
 return {int(a)//1000:int(b)//1000 for a,b,c in [row.split() for row in sh("dumpsys SurfaceFlinger --latency '"+layer+"'").splitlines()[1:] if len(row.split())==3] if 0<int(b)<9e18}
if wifi:pid=sh('pidof '+pkg).strip()
original=sh('getprop log.tag.TVTiming').strip() if wifi else None
motion=sp.Popen([sys.argv[2]])
try:
 if wifi:adb('shell','setprop log.tag.TVTiming D')
 time.sleep(2)
 start=max(sample().values())
 values={}
 for _ in range(12):
  time.sleep(.96)
  snap=sample()
  assert max(snap.values())>max(values.values(),default=start) and min(snap.values())<=max(values.values(),default=start)
  values.update(snap)
 assert motion.poll() is None
 times=sorted({v for v in values.values() if v>start})
 gaps=[(b-a)/1000 for a,b in zip(times,times[1:])]
 print(pkg,sys.argv[3],len(times),'frames',round(1000/stats.mean(gaps),2),'fps',sum(g>25 for g in gaps),'long gaps',round(max(gaps),1),'ms max')
 if wifi:
  lines=adb('logcat','-d','--pid='+pid,'-s','TVTiming:D')
  stamps={int(due)//1000:int(capture) for capture,due in re.findall(r'TVTiming\s*: (\d+) (\d+)',lines)}
  pairs=sorted((v,stamps[k]) for k,v in values.items() if v>start and k in stamps)
  print('matched',len(pairs))
  if len(pairs)>.9*len(times):
   delay=[(v-c)/1000 for v,c in pairs]
   print('median/p95 ms',round(stats.median(delay),1),round(stats.quantiles(delay,n=20)[18],1),'unique buffers/s',round((len(set(c for _,c in pairs))-1)*1e6/(pairs[-1][0]-pairs[0][0]),2))
finally:
 if motion.poll() is None:motion.terminate();motion.wait()
 if wifi:adb('shell',"setprop log.tag.TVTiming '"+original+"'")
