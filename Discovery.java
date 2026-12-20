package local.tabview.a9;

import android.net.nsd.NsdManager;
import android.net.nsd.NsdServiceInfo;
import android.widget.Button;
import android.widget.LinearLayout;

import java.io.IOException;
import java.util.UUID;

final class Discovery {
 private final NsdManager nsd;
 private final Button button;
 private final Runnable expiry=this::stop;
 private volatile Registration current;
 private final Display display;
 private final Button forget;

 Discovery(Display context,Setup setup,LinearLayout box){
  display=context;
  nsd=context.getSystemService(NsdManager.class);
  button=setup.action(box,"Show on local network for 60 seconds",true);
  button.setOnClickListener(v->{if(current==null)start();else stop();});
  Button identity=setup.action(box,"Show tablet identity",false);
  identity.setOnClickListener(v->{
   identity.setEnabled(false);
   identity.setText("Checking tablet key…");
   new Thread(()->{
    try{
     String fingerprint=TabletIdentity.verifiedFingerprint();
     identity.post(()->{
      identity.setText("Tablet ID   "+fingerprint+"  ");
      identity.setEnabled(true);
     });
    }catch(java.security.GeneralSecurityException|IOException|RuntimeException e){
     identity.post(()->{
      identity.setText("Tablet key unavailable. Tap to retry");
      identity.setEnabled(true);
     });
    }
   },"tablet-identity").start();
  });
  forget=setup.action(box,"Forget paired Mac",false);
  updatePairing();
  forget.setOnClickListener(v->new android.app.AlertDialog.Builder(context)
   .setMessage("Remove the saved Mac and stop discovery?")
   .setPositiveButton("Forget",(d,i)->{stop();context.getSharedPreferences("peers",0).edit().clear().apply();updatePairing();})
   .setNegativeButton("Cancel",null).show());
 }


 private void updatePairing(){
  forget.setVisibility(display.getSharedPreferences("peers",0).contains("mac")?Button.VISIBLE:Button.GONE);
 }

 private final class Registration implements NsdManager.RegistrationListener,Runnable {
  final long deadline=android.os.SystemClock.uptimeMillis()+60000;
  String name;
  boolean verifying;
  public void run(){
   if(current!=this||verifying)return;
   long left=deadline-android.os.SystemClock.uptimeMillis();
   if(left<=0)return;
   button.setText(name+"   •   "+((left+999)/1000)+" s   •   Stop discovery");
   button.postDelayed(this,Math.min(1000,left));
  }
  final Pairing pair=new Pairing(button);

  public void onServiceRegistered(NsdServiceInfo service){
   button.post(()->{
    if(current!=this)return;
    name=service.getServiceName();
    run();
   });
  }
  public void onRegistrationFailed(NsdServiceInfo service,int code){
   button.post(()->{
    if(current!=this)return;
    stop();
    button.setText("Discovery unavailable. Tap to retry");
   });
  }
  public void onServiceUnregistered(NsdServiceInfo service){}
  public void onUnregistrationFailed(NsdServiceInfo service,int code){}
 }

 private void start(){
  Registration reg=new Registration();
  current=reg;
  button.setText("Starting discovery… Tap to stop");
  button.postDelayed(expiry,60000);
  reg.pair.start(new Pairing.Events(){
   public void finished(String result){if(current==reg){stop();button.setText(result);}}
   public void stream(javax.net.ssl.SSLSocket peer)throws Exception{
    if(current!=reg)return;
    display.wifiVideo(peer,()->{
     if(current!=reg)return false;
     button.removeCallbacks(expiry);
     try{nsd.unregisterService(reg);}catch(RuntimeException ignored){}
     display.setup.setVisibility(android.view.View.GONE);
     return true;
    });
   }
   public void connected(){
    if(current!=reg)return;
    button.removeCallbacks(expiry);
    reg.verifying=true;
    button.removeCallbacks(reg);
    button.postDelayed(expiry,120000);
    button.setText("Verifying Mac… Tap to cancel");
   }
   public void listening(int port){
    if(current!=reg)return;
    try{
     if(nsd==null)throw new IllegalStateException();
      NsdServiceInfo service=new NsdServiceInfo();
      service.setServiceName("TabView-"+UUID.randomUUID().toString().substring(0,4).toUpperCase(java.util.Locale.ROOT));
      service.setServiceType("_tabview._tcp.");
      service.setPort(port);
      service.setAttribute("size1","1");
      button.setText("Starting discovery… Tap to stop");
      nsd.registerService(service,NsdManager.PROTOCOL_DNS_SD,current);
     }catch(IllegalArgumentException|IllegalStateException|SecurityException e){
      stop();
      button.setText("Discovery unavailable. Tap to retry");
     }
   }
  });
 }
 void stop(){
  Registration old=current;
  if(old==null)return;
  current=null;
  button.removeCallbacks(expiry);
  button.removeCallbacks(old);
  old.pair.close();
  updatePairing();
  display.endWifi();
  try{if(nsd!=null)nsd.unregisterService(old);}
  catch(IllegalArgumentException|IllegalStateException|SecurityException ignored){}
  button.setText("Show on local network for 60 seconds");
 }
}
