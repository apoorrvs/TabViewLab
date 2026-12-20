package local.tabview.a9;

import android.content.res.ColorStateList;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.view.Gravity;
import android.view.View;
import android.widget.*;

final class Setup extends ScrollView {
 private static final int INK=0xffedf4ff, MUTED=0xffafc1d8, MINT=0xff7de5ce;
 private static final int BASE=0xff0b1422, PANEL=0xff142236;
 private final Display host;
 final Discovery discovery;
 private final Button usbTab,wifiTab;
 private final LinearLayout usb,wifi;
 private final TextView status;
 private final LinearLayout usbSteps;
 private final Button settings,help;

 Setup(Display host){
  super(host);
  this.host=host;
  setBackgroundColor(BASE);
  setFillViewport(true);
  LinearLayout body=new LinearLayout(host);
  body.setGravity(Gravity.CENTER_VERTICAL);
  body.setPadding(dp(36),dp(24),dp(36),dp(24));
  addView(body);
  LinearLayout menu=column(body,1);
  menu.setPadding(0,0,dp(28),0);
  // A Mac and a tablet, drawn at the current display density.
  menu.addView(new View(host){
   protected void onDraw(Canvas c){
    Paint pen=new Paint(Paint.ANTI_ALIAS_FLAG);
    c.scale(getResources().getDisplayMetrics().density,getResources().getDisplayMetrics().density);
    pen.setColor(MINT);pen.setStrokeWidth(2.5f);pen.setStyle(Paint.Style.STROKE);
    pen.setStrokeCap(Paint.Cap.ROUND);
    c.drawRoundRect(4,3,48,32,4,4,pen);
    c.drawLine(2,37,50,37,pen);
    pen.setStyle(Paint.Style.FILL);pen.setColor(BASE);
    c.drawRoundRect(31,10,65,43,6,6,pen);
    pen.setColor(MINT);pen.setStyle(Paint.Style.STROKE);
    c.drawRoundRect(35,14,68,39,4,4,pen);
    c.drawLine(48,35,55,35,pen);
   }
  },dp(72),dp(54));
  text(menu,"TabView",30,INK,true,4);
  text(menu,"Choose a connection",16,MUTED,false,24);
  usbTab=action(menu,"USB cable",false);
  wifiTab=action(menu,"Wi-Fi",false);
  LinearLayout panel=column(body,2);
  panel.setPadding(dp(28),dp(24),dp(28),dp(20));
  panel.setBackground(shape(PANEL,0xff243750));
  usb=column(panel,0);
  status=badge(usb,"");
  text(usb,"Connect by USB",24,INK,true,14);
  usbSteps=column(usb,0);
  settings=action(usb,"Open Developer options",true);
  settings.setOnClickListener(v->host.openSettings(android.provider.Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS));
  help=action(usb,"Can't find Developer options?",false);
  help.setOnClickListener(v->new android.app.AlertDialog.Builder(host)
   .setTitle("Enable Developer options")
   .setMessage("Open Settings > About tablet > Software information. Tap Build number seven times. Return to Settings and open Developer options.")
   .setPositiveButton("OK",null).show());
  wifi=column(panel,0);
  badge(wifi,"Landscape only");
  text(wifi,"Connect by Wi-Fi",24,INK,true,14);
  step(wifi,1,"Join the same trusted Wi-Fi network. Tap Show on local network.");
  step(wifi,2,"On your Mac, click Find tablets. Check the name and click Wi-Fi.");
  step(wifi,3,"Only approve pairing if all six code groups match.");
  discovery=new Discovery(host,this,wifi);
  text(panel,"Touch control needs Accessibility on your Mac.",14,MUTED,false,0).setPadding(0,dp(14),0,0);
  usbTab.setOnClickListener(v->select(false));
  wifiTab.setOnClickListener(v->select(true));
  select(false);
 }
 private int dp(int n){return Math.round(n*getResources().getDisplayMetrics().density);}
 private LinearLayout column(LinearLayout parent,int weight){
  LinearLayout box=new LinearLayout(host);
  box.setOrientation(LinearLayout.VERTICAL);
  parent.addView(box,new LinearLayout.LayoutParams(weight==0?-1:0,-2,weight));
  return box;
 }
 private TextView text(LinearLayout parent,String title,int size,int colour,boolean bold,int bottom){
  TextView v=new TextView(host);
  v.setText(title);v.setTextColor(colour);v.setTextSize(size);
  if(bold)v.setTypeface(Typeface.DEFAULT_BOLD);
  v.setPadding(0,0,0,dp(bottom));
  parent.addView(v);
  return v;
 }
 private TextView badge(LinearLayout parent,String title){
  TextView v=text(parent,title,13,MINT,true,0);
  v.setBackground(shape(0xff163c41,0xff235459));
  v.setPadding(dp(12),dp(5),dp(12),dp(5));
  LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(-2,-2);
  p.bottomMargin=dp(12);v.setLayoutParams(p);
  return v;
 }
 private void step(LinearLayout parent,int number,String copy){
  LinearLayout row=new LinearLayout(host);
  row.setGravity(Gravity.CENTER_VERTICAL);
  row.setPadding(0,0,0,dp(12));
  TextView n=text(row,Integer.toString(number),14,MINT,true,0);
  n.setGravity(Gravity.CENTER);n.setBackground(shape(0xff1c3646,0xff29495c));
  n.setLayoutParams(new LinearLayout.LayoutParams(dp(28),dp(28)));
  text(row,copy,16,INK,false,0).setPadding(dp(12),0,0,0);
  parent.addView(row);
 }
 private GradientDrawable shape(int fill,int border){
  GradientDrawable d=new GradientDrawable();
  d.setColor(fill);d.setCornerRadius(dp(16));d.setStroke(dp(1),border);
  return d;
 }
 private void style(Button b,int fill,int stroke,int ink){
  b.setTextColor(ink);
  b.setBackground(new RippleDrawable(ColorStateList.valueOf(0x334ea99e),shape(fill,stroke),null));
 }
 Button action(LinearLayout parent,String title,boolean primary){
  Button b=new Button(host);
  b.setAllCaps(false);b.setText(title);b.setTextSize(15);
  b.setMinHeight(dp(48));b.setPadding(dp(12),dp(10),dp(12),dp(10));
  b.setStateListAnimator(null);
  if(primary)style(b,MINT,MINT,BASE);
  else style(b,0xff1c3049,0xff304965,INK);
  LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(-1,-2);
  p.topMargin=dp(8);parent.addView(b,p);
  return b;
 }
 private void tab(Button b,boolean selected){
  b.setSelected(selected);
  if(selected)style(b,0xff14373c,MINT,MINT);
  else style(b,PANEL,0xff304965,INK);
 }
 private void select(boolean useWifi){
  if(!useWifi)discovery.stop();
  usb.setVisibility(useWifi?GONE:VISIBLE);
  wifi.setVisibility(useWifi?VISIBLE:GONE);
  tab(usbTab,!useWifi);tab(wifiTab,useWifi);
  scrollTo(0,0);
 }
 void refresh(boolean enabled){
  status.setText(enabled?"USB debugging is on":"Check USB debugging");
  help.setVisibility(enabled?GONE:VISIBLE);
  settings.setText(enabled?"Manage USB debugging":"Open Developer options");
  style(settings,enabled?0xff1c3049:MINT,enabled?0xff304965:MINT,enabled?INK:BASE);
  usbSteps.removeAllViews();
  if(enabled){
   step(usbSteps,1,"Connect a USB data cable. Click Start in TabView on your Mac.");
   step(usbSteps,2,"Approve debugging only for a Mac you trust. Click Start again if needed.");
   step(usbSteps,3,"Turn off USB debugging when you finish.");
  }else{
   step(usbSteps,1,"Turn on USB debugging in Developer options.");
   step(usbSteps,2,"Connect a USB data cable and click Start on your Mac.");
   step(usbSteps,3,"Approve debugging only for a Mac you trust. Click Start again if needed.");
  }
 }
}
