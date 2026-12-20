package local.tabview.a9;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

// Only the authorised ADB shell (or a privileged system app) can query this receiver.
public final class Resolution extends BroadcastReceiver {
 @Override public void onReceive(Context context,Intent intent){
  if(!isOrderedBroadcast())return;
  try{
   int[] size=Adaptive.size(context,intent.getBooleanExtra("portrait",false));
   if(size==null){setResult(1,"Unavailable",null);return;}
   setResult(0,size[0]+"x"+size[1],null);
  }catch(RuntimeException e){
   setResult(1,"Unavailable",null);
  }
 }
}
