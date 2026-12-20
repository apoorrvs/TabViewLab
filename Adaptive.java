package local.tabview.a9;

import android.content.Context;
import android.graphics.Point;
import android.media.MediaCodec;
import android.media.MediaCodecInfo;
import android.media.MediaCodecList;
import android.hardware.display.DisplayManager;
import java.io.IOException;
import java.util.ArrayList;

/** Negotiate pixels, not density-independent Android layout units. */
public final class Adaptive {
 private Adaptive(){}
 static final String MIME="video/avc";
 static final int MAX_AXIS=4096,MAX_PIXELS=4096*2160,MIN_AXIS=240;

 static boolean valid(int w,int h){
  return w>=MIN_AXIS&&h>=MIN_AXIS&&w<=MAX_AXIS&&h<=MAX_AXIS
    &&((w|h)&1)==0&&w*h<=MAX_PIXELS;
 }

 private static final class Decoder {
  final String name;
  final boolean hardware;
  final MediaCodecInfo.VideoCapabilities video;
  Decoder(MediaCodecInfo info){
   name=info.getName();hardware=info.isHardwareAccelerated();
   video=info.getCapabilitiesForType(MIME).getVideoCapabilities();
  }
  boolean accepts(int w,int h,boolean require60){
   try{return require60?video.areSizeAndRateSupported(w,h,60):video.isSizeSupported(w,h);}
   catch(IllegalArgumentException e){return false;}
  }
 }

 private static ArrayList<Decoder> decoders(){
  ArrayList<Decoder> list=new ArrayList<>();
  for(MediaCodecInfo info:new MediaCodecList(MediaCodecList.REGULAR_CODECS).getCodecInfos()){
   if(info.isEncoder()||info.isAlias())continue;
   for(String type:info.getSupportedTypes())if(MIME.equalsIgnoreCase(type)){
    try{list.add(new Decoder(info));}catch(IllegalArgumentException ignored){}
    break;
   }
  }
  return list;
 }

 // Choose the largest supported even rectangle within the panel and transport limits.
 // Test the actual orientation. AVC decoders often allow different widths and heights.
 static int[] fit(int width,int height,java.util.function.BiPredicate<Integer,Integer> accepts){
  int longer=Math.max(width,height),shorter=Math.min(width,height);
  for(int edge=Math.min(longer,MAX_AXIS)&~1;edge>=MIN_AXIS;edge-=2){
   int other=Math.min(shorter&~1,2*(int)Math.round(edge*0.5*shorter/longer));
   if(other<MIN_AXIS)break;
   int w=width>=height?edge:other,h=width>=height?other:edge;
   if(valid(w,h)&&accepts.test(w,h))return new int[]{w,h};
  }
  return null;
 }

 public static int[] size(Context context,boolean portrait){
  Point px=new Point();
  // A broadcast receiver has no associated window. Use the default display
  // directly and honour Android's active resolution, including user overrides.
  android.view.Display panel=context.getSystemService(DisplayManager.class).getDisplay(android.view.Display.DEFAULT_DISPLAY);
  if(panel==null)return null;
  panel.getRealSize(px);
  int longer=Math.max(px.x,px.y),shorter=Math.min(px.x,px.y);
  int w=portrait?shorter:longer,h=portrait?longer:shorter;
  ArrayList<Decoder> codecs=decoders();
  // Prefer real-time hardware playback, then any supported hardware mode.
  // Use a software decoder only when hardware cannot accept this aspect.
  for(int rank=0;rank<3;rank++){
   boolean hardware=rank!=2,require60=rank==0;
   int[] choice=fit(w,h,(x,y)->{
    for(Decoder codec:codecs)
     if(codec.hardware==hardware&&codec.accepts(x,y,require60))return true;
    return false;
   });
   if(choice!=null)return choice;
  }
  return null;
 }

 static MediaCodec decoder(int w,int h)throws IOException{
  ArrayList<Decoder> codecs=decoders();
  for(int rank=0;rank<3;rank++){
   for(Decoder codec:codecs){
    if(codec.hardware!=(rank!=2)||!codec.accepts(w,h,rank==0))continue;
    try{return MediaCodec.createByCodecName(codec.name);}
    catch(IOException|IllegalArgumentException ignored){}
   }
  }
  return MediaCodec.createDecoderByType(MIME);
 }
}
