package local.tabview.a9;
import android.app.Activity;
import android.content.pm.ActivityInfo;
import android.os.*;
import android.view.*;
import android.widget.*;
import android.graphics.*;
import android.media.*;
import java.net.*;
import java.io.*;
import java.nio.ByteBuffer;
import java.util.concurrent.atomic.AtomicBoolean;
public class Display extends Activity {
 SurfaceView screen; LinearLayout label; TextView message; Button back; volatile Socket active; volatile int generation; String key; int port; int videoWidth=1340,videoHeight=800; boolean resumed,portrait; Thread worker; String runningKey; int runningPort,runningWidth,runningHeight;
 final HandlerThread gestures=new HandlerThread("usb-touch");
 Handler sender;
 float downX,downY,lastX,lastY;
 boolean horizontal;
 float span,focusX,focusY;
 boolean magnifying;
 void pinch(MotionEvent e){
  float distance=(float)Math.hypot(e.getX(0)-e.getX(1),e.getY(0)-e.getY(1));
  if(e.getActionMasked()==MotionEvent.ACTION_POINTER_DOWN){
   gestureSocket=active;
   span=distance;
   focusX=(e.getX(0)+e.getX(1))/2;
   focusY=(e.getY(0)+e.getY(1))/2;
   return;
  }
  if(gestureSocket!=active||span<=0||distance<=0)return;
  if(!magnifying){
   if(Math.abs(distance-span)<slop)return;
   magnifying=true;
   sendGesture(screen,9,focusX,focusY,0);
  }
  int delta=Math.round(10000*(distance/span-1));
  if(delta!=0){
   sendGesture(screen,10,focusX,focusY,Math.max(-5000,Math.min(5000,delta)));
   span=distance;
  }
 }
 boolean tracking,scrolling;
 static final int HOLD_MS=450;
 int slop;
 public void onDestroy(){gestures.quitSafely();super.onDestroy();}
 void sendGesture(View v,int type,float x,float y,int delta){
  Socket target=active;
  if(target==null)return;
  int nx=Math.round(65535*Math.max(0,Math.min(1,x/Math.max(1,v.getWidth()-1))));
  int ny=Math.round(65535*Math.max(0,Math.min(1,y/Math.max(1,v.getHeight()-1))));
  byte[] packet=ByteBuffer.allocate(16).putInt(type).putInt(nx).putInt(ny).putInt(delta).array();
  sender.post(()->{
   if(target!=active)return;
   try{target.getOutputStream().write(packet);}
   catch(IOException e){try{target.close();}catch(IOException ignored){}}
  });
 }
 boolean dragging;
 float dragX,dragY;
 Socket gestureSocket;
 final Runnable beginDrag=()->{
  if(tracking&&!scrolling&&gestureSocket!=null&&gestureSocket==active&&label.getVisibility()!=View.VISIBLE){
   dragging=true;
   screen.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS);
   sendGesture(screen,5,downX,downY,0);
  }
 };
 void cancelGesture(){
  if(screen!=null)screen.removeCallbacks(beginDrag);
  if(dragging&&gestureSocket==active)sendGesture(screen,7,dragX,dragY,0);
  if(magnifying&&gestureSocket==active)sendGesture(screen,11,focusX,focusY,0);
  magnifying=false;span=0;tracking=scrolling=dragging=false;
  gestureSocket=null;
 }
 boolean touch(View v,MotionEvent e){
  int a=e.getActionMasked();
  if(e.getPointerCount()==2&&label.getVisibility()!=View.VISIBLE&&active!=null&&
     (a==MotionEvent.ACTION_POINTER_DOWN||a==MotionEvent.ACTION_MOVE)){
   if(a==MotionEvent.ACTION_POINTER_DOWN)cancelGesture();
   pinch(e);return true;
  }
  if(e.getPointerCount()!=1||a==MotionEvent.ACTION_CANCEL||label.getVisibility()==View.VISIBLE){
   cancelGesture();return true;
  }
  float x=e.getX(),y=e.getY();
  if(a==MotionEvent.ACTION_DOWN){
   cancelGesture();
   keyboard.endComposition();
   gestureSocket=active;
   downX=dragX=lastX=x;downY=dragY=lastY=y;tracking=true;
   v.postDelayed(beginDrag,Math.max(0L,e.getDownTime()+HOLD_MS-SystemClock.uptimeMillis()));
  }else if(tracking&&(a==MotionEvent.ACTION_MOVE||a==MotionEvent.ACTION_UP)){
   if(gestureSocket!=active){cancelGesture();return true;}
   if(dragging){
    dragX=x;dragY=y;
    if(a==MotionEvent.ACTION_UP)cancelGesture();
    else sendGesture(v,6,x,y,0);
    return true;
   }
   if(!scrolling&&Math.hypot(x-downX,y-downY)>slop){
    v.removeCallbacks(beginDrag);
    horizontal=Math.abs(x-downX)>Math.abs(y-downY);
    scrolling=true;
   }
   if(scrolling&&horizontal){
    int dx=Math.round((x-lastX)*videoWidth/Math.max(1,v.getWidth()));
    if(dx!=0){sendGesture(v,8,downX,downY,dx);lastX=x;}
   }else if(scrolling){
    int dy=Math.round((y-lastY)*videoHeight/Math.max(1,v.getHeight()));
    if(dy!=0){sendGesture(v,2,downX,downY,dy);lastY=y;}
   }else if(a==MotionEvent.ACTION_UP){
    keyboard.tappedAt(y);
    sendGesture(v,1,x,y,0);
   }
   if(a==MotionEvent.ACTION_UP)cancelGesture();
  }
  return true;
 }
 Discovery discovery;
 Setup setup;
 boolean debugging(){
  try{return android.provider.Settings.Global.getInt(getContentResolver(),android.provider.Settings.Global.ADB_ENABLED,0)==1;}
  catch(SecurityException e){return false;}
 }
 void openSettings(String action){
  try{startActivity(new android.content.Intent(action));}
  catch(android.content.ActivityNotFoundException|SecurityException e){
   try{startActivity(new android.content.Intent(android.provider.Settings.ACTION_SETTINGS));}
   catch(RuntimeException unavailable){Toast.makeText(this,"Open Settings manually.",Toast.LENGTH_LONG).show();}
  }
 }
 void addSetup(FrameLayout layout){
  label=new LinearLayout(this);label.setOrientation(LinearLayout.VERTICAL);
  label.setGravity(Gravity.CENTER);
  layout.addView(label,-1,-1);
  message=new TextView(this);message.setGravity(Gravity.CENTER);
  message.setTextSize(20);label.addView(message);
  setup=new Setup(this);discovery=setup.discovery;
  label.setBackgroundColor(setup.surfaceColour());message.setTextColor(setup.textColour());
  back=setup.action(label,"Back to setup",true);
  back.getLayoutParams().width=LinearLayout.LayoutParams.WRAP_CONTENT;
  back.setOnClickListener(v->{
   if(key==null||wireless||label.getVisibility()!=View.VISIBLE)return;
   stop();key=null;port=0;
   setIntent(new android.content.Intent(this,Display.class));
   updatePortraitSensor();
   setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE);
   refreshSetup();
  });
  layout.addView(setup,-1,-1);
 }
 void refreshSetup(){
  if(key!=null)discovery.stop();
  setup.setVisibility(key==null?View.VISIBLE:View.GONE);
  if(key==null)setup.refresh(debugging());
 }
 Keyboard keyboard;
 OrientationEventListener portraitSensor;
 void updatePortraitSensor(){
  if(resumed&&key!=null&&portrait)portraitSensor.enable();
  else portraitSensor.disable();
 }
 public void onCreate(Bundle b){super.onCreate(b);
 portraitSensor=new OrientationEventListener(this,android.hardware.SensorManager.SENSOR_DELAY_UI){
  public void onOrientationChanged(int angle){
   if(!resumed||key==null||!portrait||angle==ORIENTATION_UNKNOWN)return;
   // Sensor angles are relative to the panel's natural orientation.
   android.view.Display panel=getWindowManager().getDefaultDisplay();
   int rotation=panel.getRotation();
   Point size=new Point();panel.getRealSize(size);
   if((size.x>size.y)!=(rotation==Surface.ROTATION_90||rotation==Surface.ROTATION_270))
    angle=(angle+270)%360;
   int target;
   if(angle<=40||angle>=320)target=ActivityInfo.SCREEN_ORIENTATION_PORTRAIT;
   else if(angle>=140&&angle<=220)target=ActivityInfo.SCREEN_ORIENTATION_REVERSE_PORTRAIT;
   else return;
   if(getRequestedOrientation()!=target){cancelGesture();setRequestedOrientation(target);}
  }
 };
 FrameLayout layout=new FrameLayout(this);layout.setBackgroundColor(Color.BLACK);
 gestures.start();sender=new Handler(gestures.getLooper());slop=ViewConfiguration.get(this).getScaledTouchSlop();
 // Centre the video view itself so touch, pinch and drag coordinates exclude bars.
 screen=new SurfaceView(this){
  @Override protected void onMeasure(int widthSpec,int heightSpec){
   int w=MeasureSpec.getSize(widthSpec),h=MeasureSpec.getSize(heightSpec);
   double scale=Math.min((double)w/videoWidth,(double)h/videoHeight);
   setMeasuredDimension((int)Math.round(videoWidth*scale),(int)Math.round(videoHeight*scale));
  }
 };
 screen.setOnTouchListener(this::touch);
 layout.addView(screen,new FrameLayout.LayoutParams(-1,-1,Gravity.CENTER));
 keyboard=new Keyboard(this,layout);
 setContentView(layout); getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
 addSetup(layout);read(getIntent());refreshSetup();
 screen.getHolder().addCallback(new SurfaceHolder.Callback(){
 public void surfaceCreated(SurfaceHolder h){}
 public void surfaceChanged(SurfaceHolder h,int f,int w,int height){start();}
 public void surfaceDestroyed(SurfaceHolder h){if(wireless)discovery.stop();stop();}
 });}
 void read(android.content.Intent i){String s=i.getStringExtra("session");int p=i.getIntExtra("port",0);
 int width=i.getIntExtra("width",1340),height=i.getIntExtra("height",800);
 if(!Adaptive.valid(width,height)){key=null;port=0;return;}
 if(p>1024&&p<65536&&s!=null&&s.matches("[a-fA-F0-9-]{36}")){key=s;port=p;videoWidth=width;videoHeight=height;
 portrait=width==height?i.getBooleanExtra("portrait",false):width<height;
 screen.requestLayout();
 if(!portrait)setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE);
 else if(getRequestedOrientation()!=ActivityInfo.SCREEN_ORIENTATION_REVERSE_PORTRAIT)
  setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_PORTRAIT);
 }else{key=null;port=0;}}
 public void onNewIntent(android.content.Intent i){
  super.onNewIntent(i);
  // Launching from the app icon carries no USB session. Keep the current one.
  if(!i.hasExtra("session")){start();return;}
  discovery.stop();stop();
  setIntent(i);read(i);refreshSetup();updatePortraitSensor();start();
 }
 public void onWindowFocusChanged(boolean f){super.onWindowFocusChanged(f);if(!f)cancelGesture();if(f)getWindow().getDecorView().setSystemUiVisibility(5894);}
 public void onResume(){super.onResume();refreshSetup();resumed=true;updatePortraitSensor();start();}
 public void onPause(){discovery.stop();resumed=false;updatePortraitSensor();stop();super.onPause();}
 synchronized void stop(){keyboard.setClosed(false);cancelGesture();generation++;try{if(active!=null)active.close();}catch(Exception e){}active=null;worker=null;runningKey=null;}
 void start(){if(!resumed)return;
 if(key==null||!screen.getHolder().getSurface().isValid())return;
 // Surface measurement also handles square panels and fixed-orientation windows.
 synchronized(this){
 if(worker!=null&&worker.isAlive()&&key.equals(runningKey)&&port==runningPort&&videoWidth==runningWidth&&videoHeight==runningHeight)return;
 stop();int g=generation,p=port,w=videoWidth,h=videoHeight;String k=key;
 label.setVisibility(View.VISIBLE);message.setText("Connecting to TabView…");back.setVisibility(View.VISIBLE);
 runningKey=k;runningPort=p;runningWidth=w;runningHeight=h;
 worker=new Thread(()->stream(g,p,k,w,h),"tabview-stream");worker.start();}}
 void stream(int g,int p,String k,int w,int h){
 int retryMs=250;
 while(g==generation){
 try(Socket socket=new Socket()){
 synchronized(this){if(g!=generation)return;active=socket;}socket.connect(new InetSocketAddress("127.0.0.1",p),1500);socket.setTcpNoDelay(true);socket.setSoTimeout(4500);
 socket.getOutputStream().write(k.getBytes("US-ASCII"));DataInputStream in=new DataInputStream(new BufferedInputStream(socket.getInputStream(),65536));
 boolean[] received={false};
 try{decode(socket,in,g,w,h,false,received);}
 finally{if(received[0])retryMs=250;}
 }catch(Exception e){
  if(g==generation&&retryMs<2000)android.util.Log.w("TabView",e.toString());
 }finally{
  synchronized(this){if(g==generation)active=null;}
 }
  if(g!=generation)return;
 runOnUiThread(()->{if(g==generation&&active==null){cancelGesture();keyboard.setClosed(false);message.setText("Reconnecting by USB…\nCheck the cable and the Mac app.");label.setVisibility(0);}});
 SystemClock.sleep(retryMs);retryMs=Math.min(2000,retryMs*2);
 }}
 volatile boolean wireless;
 void endWifi(){
  if(!wireless)return;
  cancelGesture();keyboard.setClosed(false);
  wireless=false;generation++;active=null;
  label.setVisibility(View.VISIBLE);message.setText("Wi-Fi stopped");
  setup.setVisibility(View.VISIBLE);
 }
 void wifiVideo(Socket peer,java.util.function.BooleanSupplier onReady)throws Exception{
  DataInputStream in=new DataInputStream(new BufferedInputStream(peer.getInputStream(),65536));
  DataOutputStream out=new DataOutputStream(peer.getOutputStream());
  int probe=in.readUnsignedByte();
  final int w,h;
  if(probe==0x55){
   int[] size=Adaptive.size(this,false);
   if(size==null)throw new IOException("Unsupported display size");
   w=size[0];h=size[1];
   out.writeInt(w);out.writeInt(h);out.flush();
   probe=in.readUnsignedByte();
  }else{w=1340;h=800;}
  for(int i=0;i<10;i++){
   if((i==0?probe:in.readUnsignedByte())!=0x54)throw new IOException("Invalid clock probe");
   out.writeLong(System.nanoTime()/1000);out.flush();
  }
  int g=generation;
  java.util.concurrent.CountDownLatch ready=new java.util.concurrent.CountDownLatch(1);
  runOnUiThread(()->{
   try{
    if(!resumed||key!=null||g!=generation||peer.isClosed()||!onReady.getAsBoolean())return;
    // A previous USB session may have left portrait scroll scaling in place.
    videoWidth=w;videoHeight=h;screen.requestLayout();
    wireless=true;active=peer;
    label.setVisibility(View.VISIBLE);message.setText("Starting Wi-Fi video…");back.setVisibility(View.GONE);

   }finally{ready.countDown();}
  });
  if(!ready.await(3,java.util.concurrent.TimeUnit.SECONDS)||active!=peer)return;
  decode(peer,in,g,w,h,true,null);
 }
 void decode(Socket socket,DataInputStream in,int g,int w,int h,boolean wifi,boolean[] received)throws Exception{
 int first=in.readInt();if(g!=generation)return;
 if(first!=-60)throw new IOException("Unsupported stream format");
 Surface surface=screen.getHolder().getSurface();if(!surface.isValid())throw new IOException();
 MediaCodec codec=Adaptive.decoder(w,h);
 try{
 MediaFormat fmt=MediaFormat.createVideoFormat("video/avc",w,h);
 fmt.setInteger(MediaFormat.KEY_FRAME_RATE,60);fmt.setInteger(MediaFormat.KEY_OPERATING_RATE,w==1340&&h==800?120:60);fmt.setInteger(MediaFormat.KEY_PRIORITY,0);
 if(codec.getCodecInfo().getCapabilitiesForType("video/avc").isFeatureSupported("low-latency"))fmt.setInteger("low-latency",1);
 codec.configure(fmt,surface,null,0);
 AtomicBoolean draining=new AtomicBoolean(true);

 Thread output=null;boolean started=false;
 try{
 // Only the first frame of this connection may clear the reconnect overlay.
 AtomicBoolean firstFrame=new AtomicBoolean(true);
 codec.setOnFrameRenderedListener((mc,pts,nano)->{
  if(g==generation&&active==socket&&firstFrame.compareAndSet(true,false)){
   label.setVisibility(View.GONE);
   try{mc.setOnFrameRenderedListener(null,null);}catch(IllegalStateException ignored){}
  }
 },new Handler(getMainLooper()));
 codec.start();started=true;
 output=new Thread(()->{
 long due=0;
 MediaCodec.BufferInfo info=new MediaCodec.BufferInfo();
 try{while(draining.get()&&g==generation){
 int out=codec.dequeueOutputBuffer(info,10000);
 if(out>=0){
  // Only drop decoded frames if a newer one is already ready for display.
  int next;
  while(draining.get()&&g==generation&&(next=codec.dequeueOutputBuffer(info,0))>=0){
   codec.releaseOutputBuffer(out,false);
   out=next;
  }
  if(w==1340&&h==800&&draining.get()&&g==generation){
   // Align consecutive frames to one 60 Hz interval. Reset after a stall or burst.
   long now=System.nanoTime();
   long target=now+36000000L;
   // Correct drift gradually to avoid jitter from individual decode times.
   if(due==0||due<target-13000000L||due>target+15000000L)due=target;
   else due+=(target-due)/32;
   if(wifi&&android.util.Log.isLoggable("TVTiming",android.util.Log.DEBUG))
    android.util.Log.d("TVTiming",info.presentationTimeUs+" "+due);
   codec.releaseOutputBuffer(out,due);
   due+=16666667L;
  }else codec.releaseOutputBuffer(out,draining.get()&&g==generation);
 }
 }}catch(IllegalStateException e){draining.set(false);try{socket.close();}catch(IOException ignored){}}
 },"video-output");
 output.start();
 // The Mac sends the header before VideoToolbox finishes cold startup.
 // Do not reconnect repeatedly while it creates the first encoder.
 int streamTimeout=socket.getSoTimeout();
 boolean awaitingPacket=true;
 socket.setSoTimeout(45000);
 final int maxPacket=Math.max(3000000,w*h*3/2);
 byte[] bytes=new byte[256*1024];
 while(g==generation&&draining.get()){int len=in.readInt();
 if(len==-61||len==-62){
  boolean closed=len==-61;
  runOnUiThread(()->{if(g==generation&&active==socket)keyboard.setClosed(closed);});
  continue;
 }
 if(len==-63||len==-64){
  boolean show=len==-63;
  runOnUiThread(()->{if(g==generation&&active==socket){if(show)keyboard.showInput();else keyboard.hideInput();}});
  continue;
 }
 long capture=wifi?in.readLong():0;
 if(len<=0||len>maxPacket)break;
 if(len>bytes.length)bytes=new byte[Math.min(maxPacket,Math.max(len,2*bytes.length))];
 in.readFully(bytes,0,len);
 if(awaitingPacket){socket.setSoTimeout(streamTimeout);awaitingPacket=false;}
 int slot=-1;
 long deadline=SystemClock.elapsedRealtime()+2000;
 while(slot<0&&g==generation&&draining.get()){
  slot=codec.dequeueInputBuffer(10000);
  if(slot<0&&SystemClock.elapsedRealtime()>=deadline)throw new IOException("Decoder stalled");
 }
 if(slot<0)break;
 ByteBuffer input=codec.getInputBuffer(slot);if(input==null)throw new IOException("Decoder input buffer unavailable");
 if(input.capacity()<len)throw new IOException("Frame exceeds decoder capacity");
 input.clear();input.put(bytes,0,len);
 codec.queueInputBuffer(slot,0,len,wifi?capture:System.nanoTime()/1000,0);
 if(received!=null)received[0]=true;
 }
 }finally{draining.set(false);if(output!=null)output.join();if(started)try{codec.stop();}catch(IllegalStateException ignored){}}
 }finally{codec.release();}

 }
}
