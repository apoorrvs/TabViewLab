package local.tabview.a9;

import android.app.AlertDialog;
import android.content.SharedPreferences;
import android.util.Base64;
import android.widget.Button;
import javax.net.ssl.*;
import java.net.*;
import java.io.*;
import java.security.*;
import java.security.cert.X509Certificate;
import java.util.Locale;
import java.util.concurrent.*;

final class Pairing {
 private final Button view;
 private final SharedPreferences pins;
 private final BlockingQueue<Boolean> answer=new ArrayBlockingQueue<>(1);
 private volatile boolean closed;
 private volatile SSLServerSocket listener;
 private volatile SSLSocket active;
 private AlertDialog prompt;
 Pairing(Button view){
  this.view=view;
  pins=view.getContext().getSharedPreferences("peers",0);
 }
 interface Events { void listening(int port); void connected(); void stream(SSLSocket peer) throws Exception; void finished(String result); }
 void start(Events events){
  new Thread(()->{
   String result="Verification failed. Tap to retry";
   try{
    KeyStore.PrivateKeyEntry identity=TabletIdentity.entry();
    SSLContext tls=SSLContext.getInstance("TLSv1.3");
    tls.init(new KeyManager[]{new ServerIdentity(identity)},null,null);
    try(SSLServerSocket server=(SSLServerSocket)tls.getServerSocketFactory().createServerSocket(0,1)){
     listener=server;
     if(closed)return;
     server.setEnabledProtocols(new String[]{"TLSv1.3"});
     server.setSoTimeout(60000);
     view.post(()->{if(!closed)events.listening(server.getLocalPort());});
     try(SSLSocket peer=(SSLSocket)server.accept()){
      active=peer;
      if(closed)return;
      peer.setSoTimeout(12000);
      peer.setTcpNoDelay(true);peer.startHandshake();
      peer.setSoTimeout(60000);
      view.post(()->{if(!closed)events.connected();});
      result=verify(peer,identity.getCertificate().getPublicKey().getEncoded());
      if(result==null&&!closed){
       peer.setSoTimeout(12000);
       events.stream(peer);
       result="Wi-Fi stopped. Tap to reconnect";
      }
     }
    }
   }catch(SocketTimeoutException e){result="Timed out. Tap to retry";}
   catch(EOFException e){result="Peer disconnected. Tap to retry";}
   catch(Exception e){
    android.util.Log.w("TabViewPair",e.getClass().getSimpleName());
   }
   String status=result;
   view.post(()->{if(!closed)events.finished(status);});
  },"tablet-pair").start();
 }
 private String verify(SSLSocket socket,byte[] tablet)throws IOException,GeneralSecurityException{
  DataInputStream in=new DataInputStream(socket.getInputStream());
  DataOutputStream out=new DataOutputStream(socket.getOutputStream());
  byte[] nonce=new byte[32],mac=new byte[91];
  new SecureRandom().nextBytes(nonce);
  out.write(nonce);out.flush();
  in.readFully(mac);
  int size=in.readUnsignedByte();
  if(size<8||size>72)throw new IOException();
  byte[] proof=new byte[size];in.readFully(proof);
  ByteArrayOutputStream msg=new ByteArrayOutputStream();
  msg.write("TabView/1/Mac".getBytes(java.nio.charset.StandardCharsets.US_ASCII));
  msg.write(tablet);msg.write(mac);msg.write(nonce);
  if(!PeerProof.verify(mac,msg.toByteArray(),proof))throw new SignatureException();
  String pin=Base64.encodeToString(mac,Base64.NO_WRAP);
  String saved=pins.getString("mac",null);
  if(saved!=null&&!saved.equals(pin))return "Different Mac. Forget pairing first";
  byte[] hash=MessageDigest.getInstance("SHA-256").digest(msg.toByteArray());
  StringBuilder code=new StringBuilder();
  for(int i=0;i<12;i++)code.append(String.format(Locale.ROOT,"%02X%s",hash[i]&255,i%2==1?" ":""));
  int known=in.readUnsignedByte();
  if(known>1)throw new IOException();
  boolean confirm=saved==null||known==0;
  out.writeByte(confirm?1:4);out.flush();
  if(confirm){
   view.post(()->{
    if(closed)return;
    prompt=new AlertDialog.Builder(view.getContext()).setTitle("Pair with this Mac?")
      .setMessage("Check every group on both screens.\n\n"+code.toString().trim())
      .setPositiveButton("Codes match",(d,i)->answer.offer(true))
      .setNegativeButton("Cancel",(d,i)->answer.offer(false))
      .setOnCancelListener(d->answer.offer(false)).show();
   });
   try{if(!Boolean.TRUE.equals(answer.poll(60,TimeUnit.SECONDS)))return "Cancelled. Tap to retry";}
   catch(InterruptedException e){Thread.currentThread().interrupt();return "Cancelled";}
  }
  socket.setSoTimeout(65000);
  int action=in.readUnsignedByte();
  if((action!=2&&action!=5)||closed)return "Cancelled";
  if(saved==null&&!pins.edit().putString("mac",pin).commit())throw new IOException();
  out.writeByte(3);out.flush();
  if(action==5)return null;
  return confirm?"Mac paired. Tap to verify again":"Mac verified. Tap to verify again";
 }
 void close(){
  closed=true;answer.offer(false);
  if(prompt!=null)prompt.dismiss();
  try{if(listener!=null)listener.close();}catch(IOException ignored){}
  SSLSocket peer=active;
  if(peer!=null)new Thread(()->{try{peer.close();}catch(IOException ignored){}}).start();
 }
 private static final class ServerIdentity extends X509ExtendedKeyManager {
  private final KeyStore.PrivateKeyEntry entry;
  ServerIdentity(KeyStore.PrivateKeyEntry e){entry=e;}
  public String[] getClientAliases(String t,Principal[] p){return null;}
  public String chooseClientAlias(String[] t,Principal[] p,Socket s){return null;}
  public String[] getServerAliases(String t,Principal[] p){return "EC".equals(t)?new String[]{"tablet"}:null;}
  public String chooseServerAlias(String t,Principal[] p,Socket s){return "EC".equals(t)?"tablet":null;}
  public X509Certificate[] getCertificateChain(String a){return new X509Certificate[]{(X509Certificate)entry.getCertificate()};}
  public PrivateKey getPrivateKey(String a){return entry.getPrivateKey();}
 }
}
