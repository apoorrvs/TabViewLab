package local.tabview.a9;

import android.content.res.ColorStateList;
import android.content.res.Configuration;
import android.graphics.*;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.os.Build;
import android.view.Gravity;
import android.view.View;
import android.widget.*;

final class Setup extends ScrollView {
 private final Display host;
 final Discovery discovery;
 private final int surface,card,ink,muted,primary,onPrimary,soft,onSoft,tonal;
 private final boolean compact;
 private final LinearLayout body,menu,panel,usb,wifi;
 private final Button usbTab,wifiTab,settings,help;
 private final TextView status;
 private final TextView[] instructions=new TextView[3];
 private final Artwork artwork;
 private static final int MATCH=-1,WRAP=-2;

 Setup(Display host){
  super(host);
  this.host=host;
  Configuration config=getResources().getConfiguration();
  compact=config.screenHeightDp<490;
  boolean night=(config.uiMode&Configuration.UI_MODE_NIGHT_MASK)==Configuration.UI_MODE_NIGHT_YES;
  // Use the system's tonal palettes on Android 12+, with a violet theme for older devices.
  boolean dynamic=Build.VERSION.SDK_INT>=31;
  surface=dynamic?host.getColor(night?android.R.color.system_neutral1_900:android.R.color.system_neutral1_10):night?0xff17151f:0xfffbf8ff;
  ink=dynamic?host.getColor(night?android.R.color.system_neutral1_100:android.R.color.system_neutral1_900):night?0xffe9e3f1:0xff1e1b25;
  muted=dynamic?host.getColor(night?android.R.color.system_neutral2_200:android.R.color.system_neutral2_700):night?0xffc9c3d5:0xff504b5d;
  primary=dynamic?host.getColor(night?android.R.color.system_accent1_200:android.R.color.system_accent1_600):night?0xffcabaff:0xff5e479f;
  onPrimary=dynamic?host.getColor(night?android.R.color.system_accent1_800:android.R.color.system_accent1_0):night?0xff34206e:Color.WHITE;
  soft=dynamic?host.getColor(night?android.R.color.system_accent1_700:android.R.color.system_accent1_100):night?0xff4c3684:0xffe9dfff;
  onSoft=dynamic?host.getColor(night?android.R.color.system_accent1_100:android.R.color.system_accent1_900):night?0xffe9dfff:0xff210852;
  tonal=dynamic?host.getColor(night?android.R.color.system_accent3_200:android.R.color.system_accent3_500):0xff389e93;
  card=mix(surface,primary,night?.085f:.06f);
  setBackgroundColor(surface);
  setFillViewport(true);
  body=new LinearLayout(host);body.setGravity(Gravity.CENTER);addView(body);
  menu=column();body.addView(menu);
  menu.setGravity(Gravity.CENTER_HORIZONTAL);
  artwork=new Artwork();
  menu.addView(artwork,MATCH,dp(compact?126:180));
  TextView name=text(menu,"TabView",compact?30:36,ink,true);
  name.setGravity(Gravity.CENTER);name.setAccessibilityHeading(true);
  Point size=new Point();
  host.getWindowManager().getDefaultDisplay().getRealSize(size);
  TextView model=text(menu,Build.MODEL+"   ·   "+Math.max(size.x,size.y)+" × "+Math.min(size.x,size.y),14,muted,false);
  model.setGravity(Gravity.CENTER);
  model.setPadding(0,dp(3),0,dp(compact?16:24));
  LinearLayout modes=new LinearLayout(host);
  modes.setBackground(shape(mix(surface,primary,.12f),32));
  modes.setPadding(dp(4),dp(4),dp(4),dp(4));
  menu.addView(modes,MATCH,WRAP);
  usbTab=mode(modes,"USB cable");wifiTab=mode(modes,"Wi-Fi");
  panel=column();body.addView(panel);
  panel.setBackground(shape(card,32));
  int inset=dp(compact?20:28);
  panel.setPadding(inset,inset,inset,inset);
  usb=column();panel.addView(usb);
  status=heading(usb,"Connect by USB");
  for(int i=0;i<3;i++)instructions[i]=step(usb,i+1,"");
  settings=action(usb,"Open Developer options",true);
  settings.setOnClickListener(v->host.openSettings(android.provider.Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS));
  help=action(usb,"Can't find Developer options?",false);
  help.setOnClickListener(v->new android.app.AlertDialog.Builder(host)
   .setTitle("Enable Developer options")
   .setMessage("In Settings, open About phone or About tablet. On Samsung, open Software information. Tap Build number seven times, then search Settings for Developer options.")
   .setPositiveButton("OK",null).show());
  wifi=column();panel.addView(wifi);
  heading(wifi,"Connect by Wi-Fi").setText("Landscape only");
  step(wifi,1,"Join the same trusted Wi-Fi network on both devices.");
  step(wifi,2,"Tap Show device below. On your Mac, choose Wi-Fi and click Find Devices.");
  step(wifi,3,"Check the name, then click Connect. Approve only if all six code groups match.");
  discovery=new Discovery(host,this,wifi);
  usbTab.setOnClickListener(v->select(false));
  wifiTab.setOnClickListener(v->select(true));
  select(false);
 }
 private int dp(int n){return Math.round(n*getResources().getDisplayMetrics().density);}
 private static int mix(int a,int b,float f){
  return Color.rgb(Math.round(Color.red(a)*(1-f)+Color.red(b)*f),
   Math.round(Color.green(a)*(1-f)+Color.green(b)*f),Math.round(Color.blue(a)*(1-f)+Color.blue(b)*f));
 }
 // Stack the connection selector above the steps on narrow windows. Long instructions
 // can scroll when font scaling or a small landscape screen requires it.
 private int layoutWidth;
 @Override protected void onMeasure(int widthSpec,int heightSpec){
  int w=MeasureSpec.getSize(widthSpec);
  if(w!=layoutWidth){
   layoutWidth=w;
   boolean stack=w<dp(650);
   int pad=dp(stack?16:compact?24:40),gap=dp(stack?20:compact?28:48);
   int available=Math.min(dp(1040),w-2*pad);
   int left=stack?available:Math.round((available-gap)*.40f);
   int vertical=dp(compact?14:26);
   body.setPadding(pad,vertical,pad,vertical);
   body.setOrientation(stack?LinearLayout.VERTICAL:LinearLayout.HORIZONTAL);
   LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(left,WRAP);
   if(stack)p.bottomMargin=gap;else p.setMarginEnd(gap);
   menu.setLayoutParams(p);
   panel.setLayoutParams(new LinearLayout.LayoutParams(stack?available:available-gap-left,WRAP));
  }
  super.onMeasure(widthSpec,heightSpec);
 }
 private LinearLayout column(){
  LinearLayout box=new LinearLayout(host);box.setOrientation(LinearLayout.VERTICAL);return box;
 }
 private TextView text(LinearLayout parent,String title,int size,int colour,boolean medium){
  TextView v=new TextView(host);v.setText(title);v.setTextSize(size);v.setTextColor(colour);
  v.setTypeface(Typeface.create(medium?"sans-serif-medium":"sans-serif",Typeface.NORMAL));
  v.setIncludeFontPadding(false);parent.addView(v);return v;
 }
 private TextView heading(LinearLayout parent,String title){
  TextView h=text(parent,title,compact?24:28,ink,true);h.setAccessibilityHeading(true);
  TextView note=text(parent,"",14,primary,true);
  note.setPadding(0,dp(5),0,dp(compact?12:20));return note;
 }
 private TextView step(LinearLayout parent,int number,String copy){
  LinearLayout row=new LinearLayout(host);row.setGravity(Gravity.CENTER_VERTICAL);
  row.setPadding(0,0,0,dp(compact?8:14));parent.addView(row);
  TextView n=text(row,Integer.toString(number),14,onSoft,true);
  n.setGravity(Gravity.CENTER);n.setBackground(shape(soft,20));
  int d=Math.max(dp(28),(int)n.getTextSize()*2);
  n.setLayoutParams(new LinearLayout.LayoutParams(d,d));
  TextView label=text(row,copy,compact?14:16,ink,false);
  label.setPaddingRelative(dp(12),0,0,0);label.setLineSpacing(dp(1),1);
  return label;
 }
 private GradientDrawable shape(int fill,int radius){
  GradientDrawable d=new GradientDrawable();d.setColor(fill);d.setCornerRadius(dp(radius));return d;
 }
 private void style(Button b,int fill,int colour){
  b.setTextColor(colour);
  b.setBackground(new RippleDrawable(ColorStateList.valueOf(0x30000000|(colour&0xffffff)),shape(fill,48),shape(Color.WHITE,48)));
 }
 private Button button(String title){
  Button b=new Button(host);
  b.setAllCaps(false);b.setText(title);b.setTextSize(14);
  b.setMinWidth(0);b.setMinHeight(dp(48));b.setPadding(dp(10),dp(9),dp(10),dp(9));
  b.setStateListAnimator(null);b.setIncludeFontPadding(false);
  b.setTypeface(Typeface.create("sans-serif-medium",Typeface.NORMAL));return b;
 }
 Button action(LinearLayout parent,String title,boolean filled){
  Button b=button(title);
  style(b,filled?primary:Color.TRANSPARENT,filled?onPrimary:primary);
  LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(MATCH,WRAP);
  p.topMargin=dp(filled?8:2);parent.addView(b,p);return b;
 }
 private Button mode(LinearLayout group,String title){
  Button b=button(title);group.addView(b,new LinearLayout.LayoutParams(0,WRAP,1));return b;
 }
 private void tab(Button b,boolean selected,String title){
  b.setSelected(selected);b.setText(selected?"✓  "+title:title);b.setContentDescription(title);
  style(b,selected?primary:Color.TRANSPARENT,selected?onPrimary:muted);
 }
 private void select(boolean useWifi){
  if(!useWifi)discovery.stop();
  usb.setVisibility(useWifi?GONE:VISIBLE);wifi.setVisibility(useWifi?VISIBLE:GONE);
  tab(usbTab,!useWifi,"USB cable");tab(wifiTab,useWifi,"Wi-Fi");
  artwork.wireless=useWifi;artwork.invalidate();scrollTo(0,0);
 }
 void refresh(boolean enabled){
  // Some Android versions hide this global setting from third-party apps.
  status.setText(enabled?"USB debugging is on":"Landscape and portrait");
  help.setVisibility(enabled?GONE:VISIBLE);
  settings.setText(enabled?"Manage USB debugging":"Open Developer options");
  instructions[0].setText(enabled?"Connect this device to your Mac with a USB data cable.":"Check that USB debugging is on in Developer options.");
  instructions[1].setText(enabled?"In TabView on your Mac, choose USB cable and click Start Display.":"Connect a data cable. On your Mac, choose USB cable and click Start Display.");
  instructions[2].setText("Approve debugging only for a Mac you trust. Turn it off after use.");
 }
 int surfaceColour(){return surface;}
 int textColour(){return ink;}

 // Flat, wallpaper-coloured artwork. The two screens share a horizon.
 private final class Artwork extends View {
  private final Paint pen=new Paint(Paint.ANTI_ALIAS_FLAG);
  private final Path path=new Path();
  boolean wireless;
  Artwork(){super(host);setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO);}
  void box(Canvas c,float l,float t,float r,float b,float radius,int colour){
   pen.setColor(colour);c.drawRoundRect(l,t,r,b,radius,radius,pen);
  }
  void landscape(Canvas c,int x,int y,int w,int h,int frame,boolean small){
   box(c,x,y,x+w,y+h,small?12:10,frame);
   c.save();path.reset();path.addRoundRect(x+5,y+5,x+w-5,y+h-5,6,6,Path.Direction.CW);c.clipPath(path);
   c.drawColor(small?tonal:soft);
   pen.setColor(small?soft:tonal);c.drawCircle(x+w*.68f,y+h*.38f,h*.18f,pen);
   for(int i=0;i<2;i++){
    path.reset();path.moveTo(x,y+h*(.56f+i*.24f));
    path.cubicTo(x+w*.33f,y+h*(i==0?.02f:.95f),x+w*.54f,y+h*(i==0?1.12f:.26f),x+w,y+h*(i==0?.52f:.68f));
    path.lineTo(x+w,y+h);path.lineTo(x,y+h);path.close();
    pen.setColor(i==0?primary:mix(frame,primary,.42f));c.drawPath(path,pen);
   }
   c.restore();
  }
  @Override protected void onDraw(Canvas c){
   float s=Math.min(getWidth()/320f,getHeight()/162f);c.save();
   c.translate((getWidth()-320*s)/2,(getHeight()-162*s)/2);c.scale(s,s);
   pen.setColor(mix(surface,primary,.10f));c.drawOval(13,18,300,145,pen);
   int frame=mix(0xff171526,primary,.21f);
   landscape(c,31,29,184,114,frame,false);
   box(c,16,137,230,147,5,frame);box(c,94,137,150,140,2,muted);
   box(c,175,65,312,151,15,surface);
   landscape(c,178,68,131,80,frame,true);
   box(c,228,138,259,141,2,Color.WHITE);
   pen.setColor(primary);pen.setStyle(Paint.Style.STROKE);pen.setStrokeWidth(5);pen.setStrokeCap(Paint.Cap.ROUND);
   if(wireless){
    c.drawArc(228,22,284,78,225,90,false,pen);c.drawArc(239,33,273,67,225,90,false,pen);c.drawPoint(256,47,pen);
   }else{
    c.drawLine(237,47,270,16,pen);c.drawLine(238,31,238,46,pen);c.drawLine(238,46,253,46,pen);
    c.drawLine(255,16,270,16,pen);c.drawLine(270,16,270,31,pen);
   }
   pen.setStyle(Paint.Style.FILL);c.restore();
  }
 }
}
