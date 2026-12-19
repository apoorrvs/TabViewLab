package local.tabview.a9;

import android.content.Context;
import android.net.nsd.NsdManager;
import android.net.nsd.NsdServiceInfo;
import android.widget.Button;
import android.widget.LinearLayout;
import java.net.DatagramSocket;
import java.io.IOException;
import java.util.UUID;

final class Discovery {
 private final NsdManager nsd;
 private final Button button;
 private final Runnable expiry=this::stop;
 private Registration current;

 Discovery(Context context,LinearLayout box){
  nsd=context.getSystemService(NsdManager.class);
  button=new Button(context);
  button.setAllCaps(false);
  button.setText("Show on local network for 60 seconds");
  button.setOnClickListener(v->{if(current==null)start();else stop();});
  box.addView(button);
  Button identity=new Button(context);
  identity.setAllCaps(false);
  identity.setText("Show tablet identity");
  identity.setOnClickListener(v->{
   identity.setEnabled(false);
   identity.setText("Checking tablet key…");
   new Thread(()->{
    try{
     String fingerprint=TabletIdentity.verifiedFingerprint();
     identity.post(()->{
      identity.setText("Tablet ID   "+fingerprint+"   •   Unpaired");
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
  box.addView(identity);
 }

 // Reserve an ephemeral port for DNS-SD. No datagrams are read or answered.
 private final class Registration implements NsdManager.RegistrationListener {
  final DatagramSocket socket;
  Registration() throws IOException { socket=new DatagramSocket(0); }
  public void onServiceRegistered(NsdServiceInfo service){
   button.post(()->{
    if(current!=this)return;
    button.setText(service.getServiceName()+"   •   Stop discovery");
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
  try{
   if(nsd==null)throw new IOException();
   current=new Registration();
   NsdServiceInfo service=new NsdServiceInfo();
   service.setServiceName("TabView-"+UUID.randomUUID().toString().substring(0,4).toUpperCase(java.util.Locale.ROOT));
   service.setServiceType("_tabview._udp.");
   service.setPort(current.socket.getLocalPort());
   button.setText("Starting discovery… Tap to stop");
   nsd.registerService(service,NsdManager.PROTOCOL_DNS_SD,current);
   button.postDelayed(expiry,60000);
  }catch(IOException|IllegalArgumentException|IllegalStateException|SecurityException e){
   stop();
   button.setText("Discovery unavailable. Tap to retry");
  }
 }
 void stop(){
  Registration old=current;
  if(old==null)return;
  current=null;
  button.removeCallbacks(expiry);
  old.socket.close();
  try{nsd.unregisterService(old);}
  catch(IllegalArgumentException|IllegalStateException|SecurityException ignored){}
  button.setText("Show on local network for 60 seconds");
 }
}
