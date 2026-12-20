package local.tabview.a9;

import android.hardware.input.InputManager;
import android.view.InputDevice;
import android.text.InputType;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowManager;
import android.view.inputmethod.*;
import android.os.Build;
import android.widget.FrameLayout;
import java.io.IOException;
import java.net.Socket;
import java.nio.ByteBuffer;

// Invisible 1x1 IME target. No typed text is saved in a widget.
final class Keyboard extends View implements InputManager.InputDeviceListener {
 private final Display host;
 private final InputMethodManager ime;
 private volatile boolean closed;
 private boolean opening,editing;
 private String composing="";
 private int editorGeneration;

 // The Mac has no IME composition buffer. Mirror changes as they arrive,
 // then commit only the suffix that has not already been sent.
 private void replaceComposition(CharSequence value,boolean commit){
  String next=value==null?"":value.toString();
  int common=0;
  while(common<composing.length()&&common<next.length()){
   int cp=composing.codePointAt(common);
   if(cp!=next.codePointAt(common))break;
   common+=Character.charCount(cp);
  }
  int remove=composing.codePointCount(common,composing.length());
  for(int i=0;i<remove;i++)send(4,1);
  text(next.substring(common));
  composing=commit?"":next;
 }

 void endComposition(){
  if(!composing.isEmpty()){
   composing="";
   if(closed&&isFocused())ime.restartInput(this);
  }
 }
 private final Runnable show=()->showAfterFocus();
 private final Runnable verify=()->verifyOpen();

 Keyboard(Display host,FrameLayout layout){
  super(host);
  this.host=host;
  ime=host.getSystemService(InputMethodManager.class);
  setAlpha(0f);
  setClickable(false);
  setLongClickable(false);
  setFocusableInTouchMode(false);
  setSaveEnabled(false);
  setImportantForAutofill(IMPORTANT_FOR_AUTOFILL_NO);
  layout.addView(this,new FrameLayout.LayoutParams(1,1));
  host.getWindow().setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_NOTHING
      |WindowManager.LayoutParams.SOFT_INPUT_STATE_ALWAYS_HIDDEN);
  setOnApplyWindowInsetsListener((v,insets)->{
   if(Build.VERSION.SDK_INT>=30){
    boolean up=insets.isVisible(WindowInsets.Type.ime());
    if(up)opening=false;else composing="";
    positionDesktop(up?insets.getInsets(WindowInsets.Type.ime()).bottom:0);
   }
   return insets;
  });
 }

 @Override public boolean onTouchEvent(MotionEvent e){return false;}

 private boolean visible(){
  if(Build.VERSION.SDK_INT<30)return isFocused()&&ime.isActive(this);
  WindowInsets insets=getRootWindowInsets();
  return insets!=null&&insets.isVisible(WindowInsets.Type.ime());
 }

 private float tapY,fieldY;
 void tappedAt(float y){tapY=y;}

 // Move the SurfaceView itself so Android keeps touch coordinates in desktop space.
 private void positionDesktop(int bottom){
  int height=((View)host.screen.getParent()).getHeight()-host.screen.getTop();
  float gap=36*getResources().getDisplayMetrics().density;
  float shift=closed&&bottom>0?Math.min(bottom,Math.max(0,fieldY+gap-(height-bottom))):0;
  host.screen.setTranslationY(-Math.round(shift));
 }

 private boolean physicalKeyboard(){
  for(int id:InputDevice.getDeviceIds()){
   InputDevice d=InputDevice.getDevice(id);
   if(d!=null&&!d.isVirtual()&&d.isExternal()&&d.isEnabled()
       &&d.getKeyboardType()==InputDevice.KEYBOARD_TYPE_ALPHABETIC)return true;
  }
  return false;
 }

 @Override public void onInputDeviceAdded(int id){
  if(closed&&physicalKeyboard())dismiss();
 }
 @Override public void onInputDeviceChanged(int id){onInputDeviceAdded(id);}
 @Override public void onInputDeviceRemoved(int id){}

 void showInput(){
  if(!closed||physicalKeyboard())return;
  fieldY=tapY;
  if(Build.VERSION.SDK_INT>=30&&getRootWindowInsets()!=null)
   positionDesktop(getRootWindowInsets().getInsets(WindowInsets.Type.ime()).bottom);
  if(editing&&visible()&&isFocused())return;
  editing=true;
  if(opening)return;
  opening=true;
  setFocusable(true);
  setFocusableInTouchMode(true);
  requestFocus();
  // Let Android finish switching the input target before asking for the IME.
  post(show);
 }

 void hideInput(){
  dismiss();
 }

 private void showAfterFocus(){
  if(!closed||!opening)return;
  if(!isFocused())requestFocus();
  // Android can keep the old connection after the same hidden editor regains
  // focus. Replace it before showing Gboard, even if the keyboard is visible.
  ime.restartInput(this);
  ime.showSoftInput(this,0);
  postDelayed(verify,600);
 }

 private void verifyOpen(){
  if(!opening||!closed)return;
  opening=false;
  if(!visible()&&isFocused()&&hasWindowFocus()){
   if(Build.VERSION.SDK_INT>=30&&getWindowInsetsController()!=null)
    getWindowInsetsController().show(WindowInsets.Type.ime());
   else ime.showSoftInput(this,0);
  }
 }

 private void dismiss(){
  fieldY=0;positionDesktop(0);
  editing=false;composing="";editorGeneration++;
  opening=false;
  removeCallbacks(show);
  removeCallbacks(verify);
  ime.hideSoftInputFromWindow(getWindowToken(),0);
  setFocusable(false);
  clearFocus();
 }

 void setClosed(boolean value){
  if(closed==value)return;
  closed=value;
  InputManager inputs=host.getSystemService(InputManager.class);
  if(value)inputs.registerInputDeviceListener(this,null);
  else{inputs.unregisterInputDeviceListener(this);dismiss();}
 }

 private void send(int action,int code){
  Socket target=host.active;
  if(!closed||target==null||!host.resumed||!isFocused())return;
  byte[] packet=ByteBuffer.allocate(16).putInt(action).putInt(code).array();
  host.sender.post(()->{
   if(!closed||host.active!=target)return;
   try{target.getOutputStream().write(packet);}
   catch(IOException e){try{target.close();}catch(IOException ignored){}}
  });
 }

 private void text(CharSequence chars){
  if(chars==null)return;
  for(int i=0;i<chars.length();){
   int cp=Character.codePointAt(chars,i);
   i+=Character.charCount(cp);
   if(cp=='\n'||cp=='\r')send(4,2);
   else if(cp=='\t')send(4,3);
   else if(!Character.isISOControl(cp)&&(cp<0xd800||cp>0xdfff))send(3,cp);
  }
 }

 @Override public boolean onCheckIsTextEditor(){return closed&&editing;}

 @Override public InputConnection onCreateInputConnection(EditorInfo info){
  if(!closed||!editing)return null;
  info.inputType=InputType.TYPE_CLASS_TEXT|InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS
      |InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD;
  info.imeOptions=EditorInfo.IME_FLAG_NO_EXTRACT_UI|EditorInfo.IME_FLAG_NO_FULLSCREEN
      |EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING|EditorInfo.IME_ACTION_NONE;
  info.initialSelStart=info.initialSelEnd=0;
  final int generation=++editorGeneration;
  composing="";
  return new BaseInputConnection(this,true){
   private boolean current(){return generation==editorGeneration&&editing&&closed&&isFocused();}
   @Override public boolean setComposingText(CharSequence s,int position){
    if(!current())return false;
    replaceComposition(s,false);return true;
   }
   @Override public boolean finishComposingText(){
    if(!current())return false;
    composing="";return true;
   }
   @Override public boolean commitText(CharSequence s,int position){
    if(!current())return false;
    replaceComposition(s,true);return true;
   }
   @Override public boolean deleteSurroundingText(int before,int after){
    if(!current()||after!=0||before<0||before>1024)return false;
    composing="";
    for(int i=0;i<before;i++)send(4,1);
    return true;
   }
   @Override public boolean deleteSurroundingTextInCodePoints(int before,int after){
    return deleteSurroundingText(before,after);
   }
   @Override public boolean performEditorAction(int action){
    if(!finishComposingText())return false;
    send(4,2);return true;
   }
   @Override public boolean sendKeyEvent(KeyEvent event){
    if(!current())return false;
    if(event.getAction()!=KeyEvent.ACTION_DOWN)return true;
    composing="";
    switch(event.getKeyCode()){
     case KeyEvent.KEYCODE_DEL:send(4,1);break;
     case KeyEvent.KEYCODE_ENTER:performEditorAction(0);break;
     case KeyEvent.KEYCODE_TAB:send(4,3);break;
     case KeyEvent.KEYCODE_ESCAPE:send(4,4);break;
     default:
      int cp=event.getUnicodeChar();
      if(cp>0&&Character.isValidCodePoint(cp))send(3,cp);
    }
    return true;
   }
  };
 }
}
