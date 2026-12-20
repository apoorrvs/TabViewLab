#import <VideoToolbox/VideoToolbox.h>
#import <Cocoa/Cocoa.h>
#import "Drag.h"
#import "Panel.h"
#import "ExternalKeyboard.h"
#import "MacIdentity.h"
#import "Discovery.h"
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <arpa/inet.h>
#import <unistd.h>
#import <IOKit/IOKitLib.h>
#import <stdatomic.h>
@interface NSObject (Virtual)
-(id)initWithDescriptor:(id)d;
-(id)initWithWidth:(NSUInteger)w height:(NSUInteger)h refreshRate:(double)r;
-(BOOL)applySettings:(id)s;
-(CGDirectDisplayID)displayID;
-(void)setQueue:(dispatch_queue_t)q;
-(void)setSizeInMillimeters:(CGSize)sz;
@end
static id virtualScreen(NSUInteger frameWidth,NSUInteger frameHeight){
 id desc=[NSClassFromString(@"CGVirtualDisplayDescriptor") new];
 [desc setQueue:dispatch_get_main_queue()];
 [desc setSizeInMillimeters:(frameWidth>frameHeight?CGSizeMake(190,113):CGSizeMake(113,190))];
 [desc setValuesForKeysWithDictionary:@{@"name":@"TabView USB",@"vendorID":@1234,@"productID":@115,@"serialNum":@815,@"maxPixelsWide":@1340,@"maxPixelsHigh":@1340}];
 id d=[[NSClassFromString(@"CGVirtualDisplay") alloc]initWithDescriptor:desc];
 id s=[NSClassFromString(@"CGVirtualDisplaySettings") new];
 id m=[[NSClassFromString(@"CGVirtualDisplayMode") alloc]initWithWidth:frameWidth height:frameHeight refreshRate:60.0];
 if(!m||!d)return nil;
 [s setValue:@[m] forKey:@"modes"];
 return [d applySettings:s]?d:nil;
}
static NSString *adb(NSArray *args){
 NSString *path=[NSBundle.mainBundle pathForAuxiliaryExecutable:@"adb"];
 if(!path)return @"";
 NSTask *t=[NSTask new]; t.launchPath=path;t.arguments=args;
 NSPipe *p=[NSPipe pipe]; t.standardOutput=p;t.standardError=[NSFileHandle fileHandleWithNullDevice];
 if(![t launchAndReturnError:nil])return @"";
 NSData *data=p.fileHandleForReading.readDataToEndOfFile;[t waitUntilExit];
 if(t.terminationStatus)return @"";
 return [[[NSString alloc]initWithData:data encoding:NSUTF8StringEncoding]stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}
@interface Controller:NSObject<NSApplicationDelegate,SCStreamOutput,SCStreamDelegate>
@property NSWindow *win;
@property TVDiscovery *discovery;
@property TVWiFi *wifi;
@property NSButton *forgetButton;
@property int64_t captured;
@property NSTextField *label;
@property NSButton *button,*videoButton,*touchButton;
@property NSSegmentedControl *orientation;
@property id screen;
@property SCStream *stream;
@property (atomic,strong) id frame;
@property NSCondition *frameReady;
@property NSTimer *lidTimer;
@property BOOL lidClosed;
@property uint64_t tapCheckSeq;
@property (atomic) uint64_t inputSeq;
@property (atomic) BOOL inputFocused;
@property id activity;
@property NSString *key;
@property NSObject *touchClient;
@property TVDrag *drag;
@property NSString *port;
@property NSString *serial;
@property int sock;
@property BOOL launched;
@property NSButton *panelButton;
@property CGDirectDisplayID hiddenPanel;
@property(atomic) int64_t lastSentUS;
@end
@implementation Controller
-(void)applicationDidFinishLaunching:(NSNotification*)n{
 self.drag=[TVDrag new];
 self.frameReady=[NSCondition new];
 self.sock=-1;
 self.win=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,460,446) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
 self.win.title=@"TabView"; self.win.releasedWhenClosed=NO;
 NSTextField *title=[NSTextField labelWithString:@"Galaxy Tab A9   /   USB + Wi-Fi"];
 title.font=[NSFont boldSystemFontOfSize:21];title.frame=NSMakeRect(24,344,410,34);
 [self.win.contentView addSubview:title];
 self.label=[NSTextField wrappingLabelWithString:@"Click Start for USB. For landscape video over Wi-Fi, show the tablet on your network, click Find tablets, then Wi-Fi."];
 self.label.frame=NSMakeRect(24,104,410,74);self.label.font=[NSFont systemFontOfSize:14];[self.win.contentView addSubview:self.label];
 self.orientation=[NSSegmentedControl segmentedControlWithLabels:@[@"Landscape",@"Portrait"] trackingMode:NSSegmentSwitchTrackingSelectOne target:nil action:NULL];
 self.orientation.selectedSegment=0;self.orientation.frame=NSMakeRect(24,62,230,30);
 self.orientation.accessibilityLabel=@"Display orientation";
 [self.win.contentView addSubview:self.orientation];
 self.button=[NSButton buttonWithTitle:@"Start" target:self action:@selector(start:)];
 self.button.frame=NSMakeRect(296,18,140,35);self.button.keyEquivalent=@"\r";[self.win.contentView addSubview:self.button];
 NSTextField *note=[NSTextField wrappingLabelWithString:@"Screen Recording sends the second display. Accessibility lets tablet gestures and typing control your Mac. It is optional."];
 note.frame=NSMakeRect(24,284,412,55);note.font=[NSFont systemFontOfSize:13];[self.win.contentView addSubview:note];
 self.videoButton=[NSButton buttonWithTitle:@"Allow Screen Recording" target:self action:@selector(video:)];
 self.touchButton=[NSButton buttonWithTitle:@"Allow Accessibility" target:self action:@selector(touchAccess:)];
 self.videoButton.frame=NSMakeRect(20,236,215,38);self.touchButton.frame=NSMakeRect(235,236,202,38);
 [self.win.contentView addSubview:self.videoButton];[self.win.contentView addSubview:self.touchButton];
 NSButton *identity=[NSButton buttonWithTitle:@"Show Mac identity" target:self action:@selector(showIdentity:)];
 identity.frame=NSMakeRect(19,18,175,35);[self.win.contentView addSubview:identity];
 self.discovery=[TVDiscovery new];
 self.discovery.button=[NSButton buttonWithTitle:@"Find tablets" target:self.discovery action:@selector(toggle:)];
 self.discovery.window=self.win;
 self.discovery.wifiButton=[NSButton buttonWithTitle:@"Wi-Fi" target:self.discovery action:@selector(pair:)];
 self.discovery.wifiButton.frame=NSMakeRect(195,18,94,35);
 self.discovery.wifiButton.enabled=NO;
 [self.win.contentView addSubview:self.discovery.wifiButton];
 __weak Controller *owner=self;
 self.discovery.video=^(TVWiFi *link){
  Controller *c=owner;
  if(!c||c.screen){[link close];return;}
  c.wifi=link;[c start:c.discovery.wifiButton];
 };
 self.discovery.pairButton=[NSButton buttonWithTitle:@"Pair" target:self.discovery action:@selector(pair:)];
 self.discovery.pairButton.enabled=NO;
 self.discovery.pairButton.frame=NSMakeRect(352,189,92,35);
 [self.win.contentView addSubview:self.discovery.pairButton];
 NSButton *forget=[NSButton buttonWithTitle:@"Forget tablet" target:self.discovery action:@selector(forget:)];
 self.forgetButton=forget;forget.frame=NSMakeRect(252,62,185,30);[self.win.contentView addSubview:forget];
 self.discovery.button.frame=NSMakeRect(19,189,136,35);
 self.discovery.status=[NSTextField labelWithString:@"Discovery off"];
 self.discovery.status.font=[NSFont systemFontOfSize:12];
 self.discovery.status.frame=NSMakeRect(154,194,195,22);
 self.discovery.status.alignment=NSTextAlignmentRight;
 [self.win.contentView addSubview:self.discovery.button];
 [self.win.contentView addSubview:self.discovery.status];
 for(NSView *view in self.win.contentView.subviews)
  [view setFrameOrigin:NSMakePoint(view.frame.origin.x,view.frame.origin.y+44)];
 self.panelButton=[NSButton buttonWithTitle:@"Turn off Mac display" target:self action:@selector(togglePanel:)];
 self.panelButton.enabled=NO;
 self.panelButton.frame=NSMakeRect(19,18,417,35);
 self.panelButton.toolTip=@"Keep the keyboard and trackpad active. The Mac display returns when streaming stops.";
 [self.win.contentView addSubview:self.panelButton];
 [self.win center];[self.win makeKeyAndOrderFront:nil];[NSApp activateIgnoringOtherApps:YES];
 [self refreshPermissions];
 if(!CGPreflightScreenCaptureAccess()||!AXIsProcessTrusted()){
  NSAlert *intro=[NSAlert new];intro.messageText=@"Set up TabView";
  intro.informativeText=@"Allow Screen Recording to show the desktop. For touch and typing, also allow Accessibility. You can change either permission in this window. Reopen TabView if macOS asks.";
  if(!CGPreflightScreenCaptureAccess())[intro addButtonWithTitle:@"Allow Screen Recording"];
  if(!AXIsProcessTrusted())[intro addButtonWithTitle:@"Set up touch"];
  [intro addButtonWithTitle:@"Later"];
  [intro beginSheetModalForWindow:self.win completionHandler:^(NSModalResponse result){
   NSInteger i=result-NSAlertFirstButtonReturn;
   if(i<0||i>=intro.buttons.count)return;
   NSString *choice=intro.buttons[i].title;
   if([choice isEqual:@"Allow Screen Recording"])[self video:nil];
   if([choice isEqual:@"Set up touch"])[self touchAccess:nil];
  }];
 }
}
-(void)applicationDidBecomeActive:(NSNotification*)n{if(self.videoButton)[self refreshPermissions];}
-(void)refreshPermissions{
 BOOL v=CGPreflightScreenCaptureAccess(),t=AXIsProcessTrusted();
 self.videoButton.title=v?@"Screen Recording enabled":@"Allow Screen Recording";
 self.touchButton.title=t?@"Accessibility enabled":@"Allow Accessibility";
 self.videoButton.enabled=!v;self.touchButton.enabled=!t;
}
-(void)video:(id)sender{
 self.label.stringValue=@"Enable TabView in Screen & System Audio Recording. Reopen TabView if requested. For touch, click Allow Accessibility.";
 if(!CGPreflightScreenCaptureAccess()&&!CGRequestScreenCaptureAccess())
  [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"]];
 [self refreshPermissions];
}
-(void)touchAccess:(id)sender{
 self.label.stringValue=@"Allow TabView to control your Mac for touch and typing. Return here after approving the system prompt.";
 if(!AXIsProcessTrusted()){
  if([NSUserDefaults.standardUserDefaults boolForKey:@"requestedTouch"])
   [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"]];
  else{
   AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)@{(__bridge NSString*)kAXTrustedCheckOptionPrompt:@YES});
   [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"requestedTouch"];
  }
 }
 [self refreshPermissions];
}
-(void)showIdentity:(NSButton *)sender{
 sender.enabled=NO;
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
  NSString *fingerprint=TVMacFingerprint();
  dispatch_async(dispatch_get_main_queue(),^{
   sender.enabled=YES;
   NSAlert *alert=[NSAlert new];
   alert.messageText=fingerprint?@"Mac identity":@"Mac identity unavailable";
   alert.informativeText=fingerprint?[fingerprint stringByAppendingString:@"\n\nThis identifies your Mac. Check pairing status separately."]:@"Check Keychain access and try again.";
   [alert beginSheetModalForWindow:self.win completionHandler:nil];
  });
 });
}
-(BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)app{return YES;}
-(void)applicationWillTerminate:(NSNotification*)n{[self.discovery stop:@""];[self stop];}
static BOOL lidIsClosed(void){
 io_service_t root=IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("IOPMrootDomain"));
 if(!root)return NO;
 id value=CFBridgingRelease(IORegistryEntryCreateCFProperty(root,CFSTR("AppleClamshellState"),NULL,0));
 IOObjectRelease(root);
 return [value isEqual:@YES];
}
static BOOL isAXTextInput(AXUIElementRef el){
 if(!el)return NO;
 CFTypeRef enabled=NULL;
 if(AXUIElementCopyAttributeValue(el,kAXEnabledAttribute,&enabled)==kAXErrorSuccess&&enabled){
  BOOL off=[(__bridge id)enabled isEqual:@NO];
  CFRelease(enabled);
  if(off)return NO;
 }
 CFTypeRef role=NULL;
 if(AXUIElementCopyAttributeValue(el,kAXRoleAttribute,&role)==kAXErrorSuccess&&role){
  NSString *r=(__bridge NSString*)role;
  BOOL match=[r isEqualToString:(__bridge NSString*)kAXTextFieldRole]
      ||[r isEqualToString:(__bridge NSString*)kAXTextAreaRole]
      ||[r isEqualToString:(__bridge NSString*)kAXComboBoxRole];
  CFRelease(role);
  if(match)return YES;
 }
 CFTypeRef subrole=NULL;
 if(AXUIElementCopyAttributeValue(el,kAXSubroleAttribute,&subrole)==kAXErrorSuccess&&subrole){
  NSString *sr=(__bridge NSString*)subrole;
  BOOL match=[sr isEqualToString:(__bridge NSString*)kAXSearchFieldSubrole]
      ||[sr isEqualToString:@"AXSecureTextField"];
  CFRelease(subrole);
  if(match)return YES;
 }
 CFTypeRef editable=NULL;
 if(AXUIElementCopyAttributeValue(el,CFSTR("AXEditable"),&editable)==kAXErrorSuccess&&editable){
  BOOL yes=[(__bridge id)editable isEqual:@YES];
  CFRelease(editable);
  if(yes)return YES;
 }
 CFTypeRef sel=NULL;
 if(AXUIElementCopyAttributeValue(el,kAXSelectedTextRangeAttribute,&sel)==kAXErrorSuccess&&sel){
  CFRelease(sel);
  Boolean settable=false;
  if(AXUIElementIsAttributeSettable(el,kAXValueAttribute,&settable)==kAXErrorSuccess&&settable)return YES;
 }
 return NO;
}
static BOOL fieldContainsPoint(AXUIElementRef field,CGPoint point){
 CFTypeRef pos=NULL,size=NULL;
 CGPoint origin;CGSize extent;
 BOOL inside=AXUIElementCopyAttributeValue(field,kAXPositionAttribute,&pos)==kAXErrorSuccess&&pos&&
  CFGetTypeID(pos)==AXValueGetTypeID()&&AXValueGetValue(pos,kAXValueCGPointType,&origin)&&
  AXUIElementCopyAttributeValue(field,kAXSizeAttribute,&size)==kAXErrorSuccess&&size&&
  CFGetTypeID(size)==AXValueGetTypeID()&&AXValueGetValue(size,kAXValueCGSizeType,&extent)&&
  CGRectContainsPoint((CGRect){origin,extent},point);
 if(pos)CFRelease(pos);
 if(size)CFRelease(size);
 return inside;
}
// A tab switch can restore a text field's focus without a tap on the field.
static BOOL tappedFocusedInput(CGPoint point){
 AXUIElementRef sys=AXUIElementCreateSystemWide();
 if(!sys)return NO;
 CFTypeRef focused=NULL;
 AXUIElementRef hit=NULL;
 BOOL result=NO;
 if(AXUIElementCopyElementAtPosition(sys,point.x,point.y,&hit)==kAXErrorSuccess&&hit&&
    AXUIElementCopyAttributeValue(sys,kAXFocusedUIElementAttribute,&focused)==kAXErrorSuccess&&focused&&
    isAXTextInput((AXUIElementRef)focused)){
  // Chromium can expose the address bar container instead of its editor.
  CFTypeRef role=NULL;
  if(AXUIElementCopyAttributeValue(hit,kAXRoleAttribute,&role)==kAXErrorSuccess&&role){
   if(CFEqual(role,kAXGroupRole))result=fieldContainsPoint((AXUIElementRef)focused,point);
   CFRelease(role);
  }
  // Text and placeholder children can be the hit target inside an editor.
  for(int depth=0;!result&&hit&&depth<5;depth++){
   if(CFEqual(hit,focused)){result=YES;break;}
   CFTypeRef parent=NULL;
   AXUIElementCopyAttributeValue(hit,kAXParentAttribute,&parent);
   CFRelease(hit);
   hit=(AXUIElementRef)parent;
  }
 }
 if(hit)CFRelease(hit);
 if(focused)CFRelease(focused);
 CFRelease(sys);
 return result;
}
-(BOOL)liveTablet{
 CGDirectDisplayID tablet=[self.screen displayID];
 return self.launched&&tablet&&CGDisplayIsActive(tablet)&&!CGDisplayIsBuiltin(tablet)
  &&!CGDisplayIsInMirrorSet(tablet)&&TVClockUS()-self.lastSentUS<3000000;
}
-(void)restorePanel{
 if(!self.hiddenPanel)return;
 if(!CGDisplayIsActive(self.hiddenPanel)&&!panelEnabled(self.hiddenPanel,YES)){
  self.label.stringValue=@"Could not restore the Mac display. Quit TabView to reset displays.";
  return;
 }
 self.hiddenPanel=0;
 self.panelButton.title=@"Turn off Mac display";
}
-(void)togglePanel:(id)sender{
 if(self.hiddenPanel){[self restorePanel];return;}
 if(![self liveTablet]||lidIsClosed())return;
 CGDirectDisplayID ids[16];uint32_t count=0;
 CGGetActiveDisplayList(16,ids,&count);
 for(uint32_t i=0;i<count;i++){
  if(!CGDisplayIsBuiltin(ids[i]))continue;
  if(!panelEnabled(ids[i],NO))break;
  self.hiddenPanel=ids[i];
  self.panelButton.title=@"Turn on Mac display";
  return;
 }
 self.label.stringValue=@"macOS could not switch off the built-in display.";
}
-(void)stop{
 [self restorePanel];
 self.panelButton.enabled=self.hiddenPanel!=0;
 [self.lidTimer invalidate];self.lidTimer=nil;self.lidClosed=NO;
 self.tapCheckSeq++;self.inputFocused=NO;
 if(self.activity){[NSProcessInfo.processInfo endActivity:self.activity];self.activity=nil;}
 [self.drag cancel];self.touchClient=nil;
 self.key=nil;self.launched=NO;
 if(self.wifi)self.discovery.status.stringValue=@"Discovery off";
 [self.wifi close];self.wifi=nil;
 self.discovery.button.enabled=YES;self.forgetButton.enabled=YES;
 [self.stream stopCaptureWithCompletionHandler:^(NSError *e){}]; self.stream=nil;
 if(self.sock>=0){shutdown(self.sock,SHUT_RDWR);close(self.sock);self.sock=-1;}
 if(self.port)adb(@[@"-s",self.serial,@"reverse",@"--remove",self.port]);
 self.port=nil;self.screen=nil;self.frame=nil;self.button.title=@"Start"; self.button.enabled=YES;self.orientation.enabled=YES;
}
-(void)fail:(NSString*)s{[self stop]; self.label.stringValue=s;}
-(void)start:(id)sender{
 if(self.screen){[self fail:@"Disconnected. Click Start to reconnect."];return;}
 if(!CGPreflightScreenCaptureAccess()){[self stop];[self video:nil];return;}
 if(!self.wifi){
 [self.discovery stop:@"Discovery off"];
 NSString *devices=adb(@[@"devices"]);
 if([devices containsString:@"unauthorized"]){[self fail:@"Approve USB debugging on the tablet for this Mac, then click Start again."];return;}
 self.serial=adb(@[@"-d",@"get-serialno"]);
 if(!self.serial.length||[self.serial isEqual:@"unknown"]){[self fail:@"Connect one Galaxy Tab A9 with a data cable. Open TabView on the tablet and check USB debugging."];return;}
 NSString *model=adb(@[@"-d",@"shell",@"getprop",@"ro.product.model"]);
 if(!([model isEqual:@"SM-X115"]||[model isEqual:@"SM-X110"])){[self fail:@"This version supports Galaxy Tab A9 models SM-X110 and SM-X115."];return;}
 if(![adb(@[@"-d",@"shell",@"pm",@"path",@"local.tabview.a9"]) hasPrefix:@"package:"]){[self fail:@"Install TabView.apk on your tablet. Open it, then click Start again."];return;}
 }
 self.discovery.button.enabled=NO;self.forgetButton.enabled=NO;
 if(self.wifi)self.orientation.selectedSegment=0;
 const NSUInteger frameWidth=self.orientation.selectedSegment==1?640:1340;
 const NSUInteger frameHeight=self.orientation.selectedSegment==1?1072:800;
 self.orientation.enabled=NO;
 CGDirectDisplayID orig=CGMainDisplayID();int width=CGDisplayBounds(orig).size.width;self.screen=virtualScreen(frameWidth,frameHeight);if(!self.screen){[self fail:@"macOS could not create a virtual screen."];return;}
 self.button.title=@"Stop";self.label.stringValue=@"Connecting the second screen…";
 self.key=NSUUID.UUID.UUIDString;
 NSString *k=self.key;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{
 if(self.key!=k)return;
 CGDirectDisplayID extra=[self.screen displayID];
 if(orig!=extra&&CGDisplayMirrorsDisplay(orig)==extra){
 CGDisplayConfigRef config; CGBeginDisplayConfiguration(&config);
 CGConfigureDisplayMirrorOfDisplay(config,orig,kCGNullDirectDisplay);
 CGConfigureDisplayOrigin(config,orig,0,0);CGConfigureDisplayOrigin(config,extra,width,0);
 CGCompleteDisplayConfiguration(config,kCGConfigureForSession);}
 CFArrayRef modes=CGDisplayCopyAllDisplayModes(extra,(__bridge CFDictionaryRef)@{(__bridge NSString*)kCGDisplayShowDuplicateLowResolutionModes:@YES});
 BOOL modeApplied=NO;
 for(id x in (__bridge NSArray*)modes){CGDisplayModeRef m=(__bridge CGDisplayModeRef)x;
 if(CGDisplayModeGetWidth(m)==frameWidth&&CGDisplayModeGetHeight(m)==frameHeight&&CGDisplayModeGetPixelWidth(m)==frameWidth&&CGDisplayModeGetPixelHeight(m)==frameHeight){
 CGDisplayConfigRef change=NULL;
 if(CGBeginDisplayConfiguration(&change)==kCGErrorSuccess){
 if(CGConfigureDisplayWithDisplayMode(change,extra,m,NULL)==kCGErrorSuccess)modeApplied=CGCompleteDisplayConfiguration(change,kCGConfigureForSession)==kCGErrorSuccess;
 else CGCancelDisplayConfiguration(change);
 }
 break;}}
 if(modes)CFRelease(modes);
 if(!modeApplied){[self fail:@"macOS could not set the selected display size. Click Start to retry."];return;}
 [SCShareableContent getShareableContentExcludingDesktopWindows:NO onScreenWindowsOnly:YES completionHandler:^(SCShareableContent *c,NSError *e){
 dispatch_async(dispatch_get_main_queue(),^{
 if(self.key!=k)return;
 for(SCDisplay *d in c.displays)if(d.displayID==[self.screen displayID]&&d.displayID!=CGMainDisplayID()&&!CGDisplayIsInMirrorSet(d.displayID)){
 CGDisplayModeRef active=CGDisplayCopyDisplayMode(d.displayID);
 BOOL correct=active&&CGDisplayModeGetWidth(active)==frameWidth&&CGDisplayModeGetHeight(active)==frameHeight&&CGDisplayModeGetPixelWidth(active)==frameWidth&&CGDisplayModeGetPixelHeight(active)==frameHeight;
 if(active)CFRelease(active);
 if(!correct){[self fail:@"macOS selected a different display size. Click Start to retry."];return;}
 [self capture:d width:frameWidth height:frameHeight];return;}
 [self fail:e.localizedDescription?:@"No separate screen detected. Check Displays and disable mirroring."];
 });}];});
}
-(void)capture:(SCDisplay*)d width:(NSUInteger)frameWidth height:(NSUInteger)frameHeight{
 SCContentFilter *filter=[[SCContentFilter alloc]initWithDisplay:d excludingWindows:@[]];
 SCStreamConfiguration *cfg=[SCStreamConfiguration new];cfg.width=frameWidth;cfg.height=frameHeight;cfg.showsCursor=YES;cfg.minimumFrameInterval=CMTimeMake(1,frameWidth==1340&&frameHeight==800?120:60);cfg.queueDepth=3;cfg.pixelFormat=kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange;
 self.stream=[[SCStream alloc]initWithFilter:filter configuration:cfg delegate:self];
 NSError *err=nil;
 if(![self.stream addStreamOutput:self type:SCStreamOutputTypeScreen sampleHandlerQueue:dispatch_queue_create("frames",DISPATCH_QUEUE_SERIAL) error:&err]){[self fail:err.localizedDescription];return;}
 NSString *k=self.key;
 [self.stream startCaptureWithCompletionHandler:^(NSError *e){dispatch_async(dispatch_get_main_queue(),^{if(k!=self.key)return;if(e)[self fail:e.localizedDescription];else [self serveWidth:frameWidth height:frameHeight];});}];
}
-(void)stream:(SCStream*)s didStopWithError:(NSError*)err{dispatch_async(dispatch_get_main_queue(),^{if(self.stream==s)[self fail:err.localizedDescription];});}
-(void)stream:(SCStream*)s didOutputSampleBuffer:(CMSampleBufferRef)b ofType:(SCStreamOutputType)t{
 @autoreleasepool{
 CVImageBufferRef buf=CMSampleBufferGetImageBuffer(b);if(!buf||s!=self.stream)return;
 [self.frameReady lock];
 if(s==self.stream){
 self.captured=TVClockUS();self.frame=(__bridge id)buf;
 [self.frameReady signal];
 }
 [self.frameReady unlock];
 }}
static BOOL push(int fd,NSData *data){
 const char *p=data.bytes;size_t n=data.length;
 while(n){ssize_t r=send(fd,p,n,0);if(r<=0)return NO;p+=r;n-=r;}return YES;}
// Four network-order words: action, normalised x and y, signed pixel scroll.
-(void)handleTouch:(const uint32_t *)words session:(NSString*)key client:(NSObject*)client{
  uint32_t action=ntohl(words[0]),x=ntohl(words[1]),y=ntohl(words[2]);
  int32_t dy=(int32_t)ntohl(words[3]);
  BOOL keyEvent=(action==3||action==4);
  if(keyEvent){
   if(y||dy||!self.lidClosed)return;
   if(action==3&&(x<32||x>0x10ffff||(x>=0xd800&&x<=0xdfff)))return;
   if(action==4&&(x<1||x>4))return;
  }else if(action>=9&&action<=11){
   if(x>65535||y>65535||(action==10?(dy < -5000||dy>5000||!dy):dy!=0))return;
  }else if(x>65535||y>65535||!(((action==1||(action>=5&&action<=7))&&dy==0)||((action==2||action==8)&&dy>=-1340&&dy<=1340&&dy)))return;
  dispatch_async(dispatch_get_main_queue(),^{
   if(self.key!=key||self.touchClient!=client||!self.screen||!AXIsProcessTrusted())return;
   CGDirectDisplayID display=[self.screen displayID];
   if(!CGDisplayIsActive(display)||CGDisplayIsInMirrorSet(display)||CGDisplayIsBuiltin(display)){[self.drag cancel];return;}
   if(keyEvent){
    if(!self.lidClosed||!lidIsClosed())return;
    static const CGKeyCode keys[]={0,51,36,48,53};
    CGKeyCode code=action==4?keys[x]:0;
    UniChar chars[2];
    int count=CFStringGetSurrogatePairForLongCharacter(x,chars)?2:1;
    if(count==1)chars[0]=(UniChar)x;
    CGEventRef down=CGEventCreateKeyboardEvent(NULL,code,true);
    CGEventRef up=CGEventCreateKeyboardEvent(NULL,code,false);
    if(down&&up){
     if(action==3){CGEventKeyboardSetUnicodeString(down,count,chars);CGEventKeyboardSetUnicodeString(up,count,chars);}
     CGEventPost(kCGHIDEventTap,down);CGEventPost(kCGHIDEventTap,up);
    }
    if(down)CFRelease(down);
    if(up)CFRelease(up);
    return;
   }
   CGRect r=CGDisplayBounds(display);
   if(CGRectIsEmpty(r))return;
   CGPoint point=CGPointMake(r.origin.x+round(x*(r.size.width-1)/65535.0),
                             r.origin.y+round(y*(r.size.height-1)/65535.0));
   if(action>=5&&action<=7){[self.drag handle:action point:point];return;}
   [self.drag cancel];
   CGEventRef move=CGEventCreateMouseEvent(NULL,kCGEventMouseMoved,point,kCGMouseButtonLeft);
   if(!move)return;
   CGEventPost(kCGHIDEventTap,move);CFRelease(move);
   if(action>=9&&action<=11){
    // SkyLight gesture fields: magnify subtype, scale delta and NSEvent phase.
    CGEventRef pinch=CGEventCreate(NULL);
    if(!pinch)return;
    CGEventSetType(pinch,29);
    CGEventSetLocation(pinch,point);
    CGEventSetIntegerValueField(pinch,110,8);
    CGEventSetDoubleValueField(pinch,113,dy/10000.0);
    // Field 132 uses HID phase bits. AppKit inserts Stationary before Changed.
    enum { pinchBegan=1, pinchChanged=2, pinchEnded=4 };
    CGEventSetIntegerValueField(pinch,132,action==9?pinchBegan:action==10?pinchChanged:pinchEnded);
    CGEventPost(kCGHIDEventTap,pinch);
    CFRelease(pinch);
    return;
   }
   if(action==1){
    CGEventRef down=CGEventCreateMouseEvent(NULL,kCGEventLeftMouseDown,point,kCGMouseButtonLeft);
    CGEventRef up=CGEventCreateMouseEvent(NULL,kCGEventLeftMouseUp,point,kCGMouseButtonLeft);
    if(down&&up){CGEventPost(kCGHIDEventTap,down);CGEventPost(kCGHIDEventTap,up);}
    if(down)CFRelease(down);
    if(up)CFRelease(up);
    if(self.lidClosed&&lidIsClosed()){
     uint64_t checkSeq=++self.tapCheckSeq;
     dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(60*NSEC_PER_MSEC)),dispatch_get_main_queue(),^{
      if(self.key!=key||self.touchClient!=client||self.tapCheckSeq!=checkSeq||!self.lidClosed||!lidIsClosed()||!AXIsProcessTrusted())return;
      BOOL show=tappedFocusedInput(point);
      self.inputFocused=show&&!externalKeyboardPresent();
      self.inputSeq++;
      [self.frameReady lock];[self.frameReady signal];[self.frameReady unlock];
      if(!show)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,220*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
       if(self.key!=key||self.touchClient!=client||self.tapCheckSeq!=checkSeq||!self.lidClosed||!lidIsClosed())return;
       if(tappedFocusedInput(point)&&!externalKeyboardPresent()){
        self.inputFocused=YES;
        self.inputSeq++;
       }
      });
     });
    }
   }else{
    CGEventRef wheel=action==8?CGEventCreateScrollWheelEvent(NULL,kCGScrollEventUnitPixel,2,0,dy)
                               :CGEventCreateScrollWheelEvent(NULL,kCGScrollEventUnitPixel,1,dy);
    if(wheel){CGEventSetLocation(wheel,point);CGEventPost(kCGHIDEventTap,wheel);CFRelease(wheel);}
   }
  });
}
-(void)receiveTouch:(TVWiFi *)link session:(NSString*)key client:(NSObject*)client{
 nw_connection_receive(link.conn,16,16,^(dispatch_data_t data,nw_content_context_t ctx,bool done,nw_error_t error){
  if(self.key!=key||self.touchClient!=client)return;
  if(!error&&data&&dispatch_data_get_size(data)==16){
   uint32_t words[4];
   [(NSData *)data getBytes:words length:sizeof(words)];
   [self handleTouch:words session:key client:client];
   if(!done){[self receiveTouch:link session:key client:client];return;}
  }
  dispatch_async(dispatch_get_main_queue(),^{
   if(self.key==key&&self.touchClient==client)[self fail:@"Wi-Fi closed. Show the tablet again and click Find tablets."];
  });
 });
}
-(void)readTouch:(int)fd session:(NSString*)key client:(NSObject*)client{
 uint32_t words[4];size_t used=0;
 while(key==self.key&&client==self.touchClient){
  ssize_t n=recv(fd,(char*)words+used,sizeof(words)-used,0);
  if(n<0&&(errno==EINTR||errno==EAGAIN))continue;
  if(n<=0)break;
  used+=n;if(used<sizeof(words))continue;
  used=0;
  [self handleTouch:words session:key client:client];
 }
 dispatch_async(dispatch_get_main_queue(),^{
  if(self.touchClient==client){[self.drag cancel];self.touchClient=nil;}
 });
 close(fd);
}
-(void)client:(int)fd session:(NSString*)k width:(NSUInteger)frameWidth height:(NSUInteger)frameHeight wifi:(TVWiFi *)wifi{
 if(!wifi){
 struct timeval timeout={3,0};setsockopt(fd,SOL_SOCKET,SO_RCVTIMEO,&timeout,sizeof(timeout));setsockopt(fd,SOL_SOCKET,SO_SNDTIMEO,&timeout,sizeof(timeout));
 char buf[36];if(recv(fd,buf,36,MSG_WAITALL)!=36||memcmp(buf,k.UTF8String,36)!=0)return;
 }
 int neg=htonl((uint32_t)-60);
 NSData *hello=[NSData dataWithBytes:&neg length:4];
 if(!(wifi?[wifi write:hello]:push(fd,hello)))return;
 VTCompressionSessionRef enc=NULL;
 NSDictionary *spec=@{(__bridge NSString*)kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder:@YES,(__bridge NSString*)kVTVideoEncoderSpecification_EnableLowLatencyRateControl:@YES};
 OSStatus r=VTCompressionSessionCreate(NULL,(int32_t)frameWidth,(int32_t)frameHeight,kCMVideoCodecType_H264,(__bridge CFDictionaryRef)spec,NULL,NULL,NULL,NULL,&enc);
 if(r||!enc){
  dispatch_async(dispatch_get_main_queue(),^{if(self.key==k)[self fail:@"Low-latency encoding unavailable."];});
  return;
 }
 #define SET(p,v) VTSessionSetProperty(enc,kVTCompressionPropertyKey_##p,(__bridge CFTypeRef)(v))
 SET(MaxFrameDelayCount,@1);SET(RealTime,@YES);SET(AllowFrameReordering,@NO);SET(ExpectedFrameRate,@60);SET(AverageBitRate,@16000000);SET(MaxKeyFrameInterval,@60);
 VTSessionSetProperty(enc,kVTCompressionPropertyKey_ProfileLevel,kVTProfileLevel_H264_High_AutoLevel);
 VTCompressionSessionPrepareToEncodeFrames(enc);
 NSObject *client=[NSObject new];
 int input=wifi?-1:dup(fd);
 if(input>=0&&self.key==k){
  dispatch_sync(dispatch_get_main_queue(),^{
   if(self.key==k){[self.drag cancel];self.touchClient=client;}
  });
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE,0),^{
   [self readTouch:input session:k client:client];
  });
 }else if(input>=0)close(input);
 __block int sentLid=0;
 __block uint64_t sentInputSeq=self.inputSeq;
 __block atomic_bool failed=false;
 id last=nil;
 while(self.key==k&&!atomic_load(&failed)){@autoreleasepool{
 // A decoder can hold a frame until the next access unit arrives.
 // Wake immediately on damage and keep that wait short on a still desktop.
 [self.frameReady lock];
 if(self.frame==last)[self.frameReady waitUntilDate:[NSDate dateWithTimeIntervalSinceNow:(frameWidth==1340&&frameHeight==800?0.024:1.0/60)]];
 id pix=self.frame;int64_t captured=self.captured;
 [self.frameReady unlock];
 if(self.key!=k)break;
 if(!pix||CVPixelBufferGetWidth((__bridge CVPixelBufferRef)pix)!=frameWidth||CVPixelBufferGetHeight((__bridge CVPixelBufferRef)pix)!=frameHeight){last=pix;continue;}
 last=pix;
 if(wifi.failed)break;
 if(wifi.waiting)continue;
 CMTime pts=CMClockGetTime(CMClockGetHostTimeClock());
 OSStatus e=VTCompressionSessionEncodeFrameWithOutputHandler(enc,(__bridge CVPixelBufferRef)pix,pts,kCMTimeInvalid,NULL,NULL,^(OSStatus status,VTEncodeInfoFlags flags,CMSampleBufferRef b){
 @autoreleasepool{
 if(status||!b||atomic_load(&failed)||self.key!=k)return;
 NSMutableData *packet=[NSMutableData data];
 uint32_t marker=htonl(1);
 CMFormatDescriptionRef fmt=CMSampleBufferGetFormatDescription(b);
 CFArrayRef a=CMSampleBufferGetSampleAttachmentsArray(b,false);
 if(!a||!CFDictionaryContainsKey(CFArrayGetValueAtIndex(a,0),kCMSampleAttachmentKey_NotSync)){
 for(int i=0;i<2;i++){const uint8_t *p=NULL;size_t size=0;
 if(!CMVideoFormatDescriptionGetH264ParameterSetAtIndex(fmt,i,&p,&size,NULL,NULL)){[packet appendBytes:&marker length:4];[packet appendBytes:p length:size];}}}
 CMBlockBufferRef block=CMSampleBufferGetDataBuffer(b);if(!block)return;
 size_t length=CMBlockBufferGetDataLength(block);
 for(size_t off=0;off+4<=length;){
 uint32_t n;CMBlockBufferCopyDataBytes(block,off,4,&n);n=ntohl(n);off+=4;if(n>length-off)return;
 [packet appendBytes:&marker length:4];NSUInteger offset=packet.length;
 [packet increaseLengthBy:n]; CMBlockBufferCopyDataBytes(block,off,n,(char*)packet.mutableBytes+offset);off+=n;}
 // Write state changes between complete packets on the encoder output queue.
 int lid=self.lidClosed?1:0;
 if(lid!=sentLid){
  uint32_t control=htonl((uint32_t)(lid?-61:-62));
  NSData *state=[NSData dataWithBytes:&control length:4];
  if(!(wifi?[wifi write:state]:push(fd,state))){atomic_store(&failed,true);return;}
  sentLid=lid;
 }
 uint64_t seq=self.inputSeq;
 if(seq!=sentInputSeq){
  BOOL show=self.inputFocused;
  uint32_t control=htonl((uint32_t)(show?-63:-64));
  NSData *state=[NSData dataWithBytes:&control length:4];
  if(!(wifi?[wifi write:state]:push(fd,state))){atomic_store(&failed,true);return;}
  sentInputSeq=seq;
 }
 uint32_t size=htonl(packet.length);
 if(wifi){
  uint64_t stamp=CFSwapInt64HostToBig((uint64_t)(captured+wifi.offset));
  NSMutableData *frame=[NSMutableData dataWithCapacity:packet.length+12];
  [frame appendBytes:&size length:4];[frame appendBytes:&stamp length:8];[frame appendData:packet];
  if(![wifi write:frame]){atomic_store(&failed,true);return;}
 }else if(!push(fd,[NSData dataWithBytes:&size length:4])||!push(fd,packet)){atomic_store(&failed,true);return;}
 self.lastSentUS=TVClockUS();
 if(!self.launched)dispatch_async(dispatch_get_main_queue(),^{if(k==self.key){self.launched=YES;self.label.stringValue=[NSString stringWithFormat:@"Streaming over %@  •  %lu × %lu  •  up to 60 FPS\n%@",wifi?@"Wi-Fi":@"USB",(unsigned long)frameWidth,(unsigned long)frameHeight,AXIsProcessTrusted()?@"Tap to click. Swipe to scroll. Pinch to zoom.":@"For touch, allow TabView in Privacy & Security > Accessibility."];}});}});
 if(e){NSLog(@"TabView encode error %d",(int)e);break;}
 }}
 if(!wifi)shutdown(fd,SHUT_RDWR);
 VTCompressionSessionInvalidate(enc);CFRelease(enc);
}
-(void)serveWidth:(NSUInteger)frameWidth height:(NSUInteger)frameHeight{
 self.lidClosed=lidIsClosed();
 self.lidTimer=[NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *timer){
  self.lidClosed=lidIsClosed();
  BOOL live=[self liveTablet];
  if(self.hiddenPanel&&(!live||self.lidClosed||CGDisplayIsActive(self.hiddenPanel)))[self restorePanel];
  self.panelButton.enabled=self.hiddenPanel||(!self.lidClosed&&live);
  if(self.inputFocused&&(!self.lidClosed||externalKeyboardPresent())){
   self.inputFocused=NO;
   self.inputSeq++;
  }
 }];
 if(self.wifi){
  TVWiFi *link=self.wifi;NSString *k=self.key;
  self.activity=[NSProcessInfo.processInfo beginActivityWithOptions:NSActivityIdleDisplaySleepDisabled|NSActivityIdleSystemSleepDisabled reason:@"TabView Wi-Fi display"];
  NSObject *client=[NSObject new];
  self.touchClient=client;
  [self receiveTouch:link session:k client:client];
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
   [self client:-1 session:k width:frameWidth height:frameHeight wifi:link];
   dispatch_async(dispatch_get_main_queue(),^{if(self.key==k)[self fail:@"Wi-Fi stream stopped. Find the tablet again."];});
  });
  return;
 }
 int fd=socket(AF_INET,SOCK_STREAM,0);self.sock=fd;
 struct sockaddr_in a={.sin_family=AF_INET,.sin_addr.s_addr=htonl(INADDR_LOOPBACK)};
 socklen_t len=sizeof(a);
 if(bind(fd,(void*)&a,len)||listen(fd,5)||getsockname(fd,(void*)&a,&len)){[self fail:@"Could not open local USB stream."];return;}
 NSString *k=self.key;
 NSString *port=adb(@[@"-s",self.serial,@"reverse",@"tcp:0",[NSString stringWithFormat:@"tcp:%u",ntohs(a.sin_port)]]);
 if(port.intValue<=0){[self fail:@"USB link failed. Check cable and reconnect."];return;}
 self.activity=[NSProcessInfo.processInfo beginActivityWithOptions:NSActivityIdleDisplaySleepDisabled|NSActivityIdleSystemSleepDisabled reason:@"TabView USB display"];
 self.port=[@"tcp:" stringByAppendingString:port];
 dispatch_queue_t q=dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0);
 dispatch_async(q,^{while(k==self.key){int c=accept(fd,NULL,NULL);if(c<0)break;dispatch_async(q,^{[self client:c session:k width:frameWidth height:frameHeight wifi:nil];close(c);dispatch_async(dispatch_get_main_queue(),^{if(k==self.key){self.launched=NO;self.label.stringValue=@"Waiting for the tablet. Check the USB cable and open TabView.";}});});}});
 self.label.stringValue=@"Opening TabView on your tablet…";
 NSString *serial=self.serial,*link=self.port,*destination=[NSString stringWithFormat:@"tcp:%u",ntohs(a.sin_port)];
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
 NSString *receiver=@"local.tabview.a9/.Display";
 NSArray *launch=@[@"-s",serial,@"shell",@"am",@"start",@"-n",receiver,@"--es",@"session",k,@"--ei",@"port",port,@"--ei",@"width",@(frameWidth).stringValue,@"--ei",@"height",@(frameHeight).stringValue];
 adb(launch);BOOL retry=NO;
 while(self.key==k){@autoreleasepool{sleep(4);if(self.key!=k)break;
 if(![adb(@[@"-s",serial,@"get-state"]) isEqual:@"device"]){retry=YES;
 dispatch_async(dispatch_get_main_queue(),^{if(self.key==k){self.launched=NO;self.label.stringValue=@"USB disconnected. Reconnecting…";}});
 if(self.key==k&&[adb(@[@"devices"]) componentsSeparatedByString:@"\n"].count==1){adb(@[@"reconnect",@"offline"]);}continue;}
 if(self.key==k&&![adb(@[@"-s",serial,@"reverse",@"--list"]) containsString:[NSString stringWithFormat:@"%@ %@",link,destination]]){
 adb(@[@"-s",serial,@"reverse",@"--no-rebind",link,destination]);if(retry&&self.key==k)adb(launch);retry=NO;}
 }}
 });
}
@end
int main(int argc,char **argv){@autoreleasepool{
 if(argc==2&&strcmp(argv[1],"--check-identity")==0){
  NSString *fp=TVMacFingerprint();if(!fp)return 1;
  puts(fp.UTF8String);return 0;
 }
 signal(SIGPIPE,SIG_IGN);NSApplication *a=NSApplication.sharedApplication;
 if(argc>1&&strcmp(argv[1],"--test")==0){id v=virtualScreen(1340,800);printf("virtual display %u\n",[v displayID]);return v?0:1;}
 [a setActivationPolicy:NSApplicationActivationPolicyRegular];Controller *c=[Controller new];a.delegate=c;[a run];}return 0;}
