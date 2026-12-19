#import <VideoToolbox/VideoToolbox.h>
#import <Cocoa/Cocoa.h>
#import "Drag.h"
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
 NSString *path=nil;
 for(NSString *candidate in @[[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Android/sdk/platform-tools/adb"],@"/opt/homebrew/bin/adb",@"/usr/local/bin/adb"]){
  if([[NSFileManager defaultManager] isExecutableFileAtPath:candidate]){path=candidate;break;}
 }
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
@property NSTextField *label;
@property NSButton *button;
@property NSSegmentedControl *orientation;
@property id screen;
@property SCStream *stream;
@property (atomic,strong) id frame;
@property NSCondition *frameReady;
@property NSTimer *lidTimer;
@property BOOL lidClosed;
@property id activity;
@property NSString *key;
@property NSObject *touchClient;
@property TVDrag *drag;
@property NSString *port;
@property NSString *serial;
@property int sock;
@property BOOL launched;
@end
@implementation Controller
-(void)applicationDidFinishLaunching:(NSNotification*)n{
 self.drag=[TVDrag new];
 self.frameReady=[NSCondition new];
 self.sock=-1;
 self.win=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,420,250) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
 self.win.title=@"TabView Lab"; self.win.releasedWhenClosed=NO;
 NSTextField *title=[NSTextField labelWithString:@"Galaxy Tab A9   /   USB"];
 title.font=[NSFont boldSystemFontOfSize:21];title.frame=NSMakeRect(24,190,375,34);
 [self.win.contentView addSubview:title];
 self.label=[NSTextField wrappingLabelWithString:@"Connect the tablet by USB. Click Start to extend your desktop. Stop the stream before changing orientation."];
 self.label.frame=NSMakeRect(24,105,375,75);self.label.font=[NSFont systemFontOfSize:14];[self.win.contentView addSubview:self.label];
 self.orientation=[NSSegmentedControl segmentedControlWithLabels:@[@"Landscape",@"Portrait"] trackingMode:NSSegmentSwitchTrackingSelectOne target:nil action:NULL];
 self.orientation.selectedSegment=0;self.orientation.frame=NSMakeRect(24,62,230,30);
 self.orientation.accessibilityLabel=@"Display orientation";
 [self.win.contentView addSubview:self.orientation];
 self.button=[NSButton buttonWithTitle:@"Start" target:self action:@selector(start:)];
 self.button.frame=NSMakeRect(258,18,140,35);self.button.keyEquivalent=@"\r";[self.win.contentView addSubview:self.button];
 [self.win center];[self.win makeKeyAndOrderFront:nil];[NSApp activateIgnoringOtherApps:YES];
}
-(BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)app{return YES;}
-(void)applicationWillTerminate:(NSNotification*)n{[self stop];}
static BOOL lidIsClosed(void){
 io_service_t root=IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("IOPMrootDomain"));
 if(!root)return NO;
 id value=CFBridgingRelease(IORegistryEntryCreateCFProperty(root,CFSTR("AppleClamshellState"),NULL,0));
 IOObjectRelease(root);
 return [value isEqual:@YES];
}
-(void)stop{
 [self.lidTimer invalidate];self.lidTimer=nil;self.lidClosed=NO;
 if(self.activity){[NSProcessInfo.processInfo endActivity:self.activity];self.activity=nil;}
 [self.drag cancel];self.touchClient=nil;
 self.key=nil;self.launched=NO;
 [self.stream stopCaptureWithCompletionHandler:^(NSError *e){}]; self.stream=nil;
 if(self.sock>=0){shutdown(self.sock,SHUT_RDWR);close(self.sock);self.sock=-1;}
 if(self.port)adb(@[@"-s",self.serial,@"reverse",@"--remove",self.port]);
 self.port=nil;self.screen=nil;self.frame=nil;self.button.title=@"Start"; self.button.enabled=YES;self.orientation.enabled=YES;
}
-(void)fail:(NSString*)s{[self stop]; self.label.stringValue=s;}
-(void)start:(id)sender{
 if(self.screen){[self fail:@"Disconnected. Click Start to reconnect."];return;}
 if(!CGPreflightScreenCaptureAccess()){
 self.label.stringValue=@"Allow TabViewLab in System Settings → Privacy & Security → Screen & System Audio Recording. Then reopen TabView and click Start.";
 CGRequestScreenCaptureAccess();return;}
 if([adb(@[@"devices"]) componentsSeparatedByString:@"\n"].count==1){adb(@[@"reconnect",@"offline"]);sleep(2);}
 self.serial=adb(@[@"-d",@"get-serialno"]);
 if(!self.serial.length||![adb(@[@"-d",@"shell",@"getprop",@"ro.product.model"]) isEqual:@"SM-X115"]){[self fail:@"Connect one Galaxy Tab A9 via USB and authorise USB debugging on the tablet."];return;}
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
 self.frame=(__bridge id)buf;
 [self.frameReady signal];
 }
 [self.frameReady unlock];
 }}
static BOOL push(int fd,NSData *data){
 const char *p=data.bytes;size_t n=data.length;
 while(n){ssize_t r=send(fd,p,n,0);if(r<=0)return NO;p+=r;n-=r;}return YES;}
// Four network-order words: action, normalised x and y, signed pixel scroll.
-(void)readTouch:(int)fd session:(NSString*)key client:(NSObject*)client{
 uint32_t words[4];size_t used=0;
 while(key==self.key&&client==self.touchClient){
  ssize_t n=recv(fd,(char*)words+used,sizeof(words)-used,0);
  if(n<0&&(errno==EINTR||errno==EAGAIN))continue;
  if(n<=0)break;
  used+=n;if(used<sizeof(words))continue;
  used=0;
  uint32_t action=ntohl(words[0]),x=ntohl(words[1]),y=ntohl(words[2]);
  int32_t dy=(int32_t)ntohl(words[3]);
  BOOL keyEvent=(action==3||action==4);
  if(keyEvent){
   if(y||dy||!self.lidClosed)continue;
   if(action==3&&(x<32||x>0x10ffff||(x>=0xd800&&x<=0xdfff)))continue;
   if(action==4&&(x<1||x>4))continue;
  }else if(x>65535||y>65535||!(((action==1||(action>=5&&action<=7))&&dy==0)||(action==2&&dy>=-1340&&dy<=1340&&dy)))continue;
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
   if(action>=5){[self.drag handle:action point:point];return;}
   [self.drag cancel];
   CGEventRef move=CGEventCreateMouseEvent(NULL,kCGEventMouseMoved,point,kCGMouseButtonLeft);
   if(!move)return;
   CGEventPost(kCGHIDEventTap,move);CFRelease(move);
   if(action==1){
    CGEventRef down=CGEventCreateMouseEvent(NULL,kCGEventLeftMouseDown,point,kCGMouseButtonLeft);
    CGEventRef up=CGEventCreateMouseEvent(NULL,kCGEventLeftMouseUp,point,kCGMouseButtonLeft);
    if(down&&up){CGEventPost(kCGHIDEventTap,down);CGEventPost(kCGHIDEventTap,up);}
    if(down)CFRelease(down);
    if(up)CFRelease(up);
   }else{
    CGEventRef wheel=CGEventCreateScrollWheelEvent(NULL,kCGScrollEventUnitPixel,1,dy);
    if(wheel){CGEventSetLocation(wheel,point);CGEventPost(kCGHIDEventTap,wheel);CFRelease(wheel);}
   }
  });
 }
 dispatch_async(dispatch_get_main_queue(),^{
  if(self.touchClient==client){[self.drag cancel];self.touchClient=nil;}
 });
 close(fd);
}
-(void)client:(int)fd session:(NSString*)k width:(NSUInteger)frameWidth height:(NSUInteger)frameHeight{
 struct timeval timeout={3,0};setsockopt(fd,SOL_SOCKET,SO_RCVTIMEO,&timeout,sizeof(timeout));setsockopt(fd,SOL_SOCKET,SO_SNDTIMEO,&timeout,sizeof(timeout));
 char buf[36];if(recv(fd,buf,36,MSG_WAITALL)!=36||memcmp(buf,k.UTF8String,36)!=0)return;
 int neg=htonl((uint32_t)-60); if(!push(fd,[NSData dataWithBytes:&neg length:4]))return;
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
 int input=dup(fd);
 if(input>=0&&self.key==k){
  dispatch_sync(dispatch_get_main_queue(),^{
   if(self.key==k){[self.drag cancel];self.touchClient=client;}
  });
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE,0),^{
   [self readTouch:input session:k client:client];
  });
 }else if(input>=0)close(input);
 __block int sentLid=0;
 __block atomic_bool failed=false;
 id last=nil;
 while(self.key==k&&!atomic_load(&failed)){@autoreleasepool{
 // A decoder can hold a frame until the next access unit arrives.
 // Wake immediately on damage and keep that wait short on a still desktop.
 [self.frameReady lock];
 if(self.frame==last)[self.frameReady waitUntilDate:[NSDate dateWithTimeIntervalSinceNow:(frameWidth==1340&&frameHeight==800?0.024:1.0/60)]];
 id pix=self.frame;
 [self.frameReady unlock];
 if(self.key!=k)break;
 if(!pix||CVPixelBufferGetWidth((__bridge CVPixelBufferRef)pix)!=frameWidth||CVPixelBufferGetHeight((__bridge CVPixelBufferRef)pix)!=frameHeight){last=pix;continue;}
 last=pix;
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
  if(!push(fd,[NSData dataWithBytes:&control length:4])){atomic_store(&failed,true);return;}
  sentLid=lid;
 }
 uint32_t size=htonl(packet.length);
 if(!push(fd,[NSData dataWithBytes:&size length:4])||!push(fd,packet)){atomic_store(&failed,true);return;}
 if(!self.launched)dispatch_async(dispatch_get_main_queue(),^{if(k==self.key){self.launched=YES;self.label.stringValue=[NSString stringWithFormat:@"Streaming over USB  •  %lu × %lu  •  up to 60 FPS\n%@",(unsigned long)frameWidth,(unsigned long)frameHeight,AXIsProcessTrusted()?@"Tap to click. Swipe vertically to scroll.":@"For touch, allow TabViewLab in Privacy & Security > Accessibility."];}});}});
 if(e)break;
 }}
 shutdown(fd,SHUT_RDWR);
 VTCompressionSessionInvalidate(enc);CFRelease(enc);
}
-(void)serveWidth:(NSUInteger)frameWidth height:(NSUInteger)frameHeight{
 int fd=socket(AF_INET,SOCK_STREAM,0);self.sock=fd;
 struct sockaddr_in a={.sin_family=AF_INET,.sin_addr.s_addr=htonl(INADDR_LOOPBACK)};
 socklen_t len=sizeof(a);
 if(bind(fd,(void*)&a,len)||listen(fd,5)||getsockname(fd,(void*)&a,&len)){[self fail:@"Could not open local USB stream."];return;}
 NSString *k=self.key;
 NSString *port=adb(@[@"-s",self.serial,@"reverse",@"tcp:0",[NSString stringWithFormat:@"tcp:%u",ntohs(a.sin_port)]]);
 if(port.intValue<=0){[self fail:@"USB link failed. Check cable and reconnect."];return;}
 self.activity=[NSProcessInfo.processInfo beginActivityWithOptions:NSActivityIdleDisplaySleepDisabled|NSActivityIdleSystemSleepDisabled reason:@"TabView USB display"];
 self.lidClosed=lidIsClosed();
 self.lidTimer=[NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *timer){
  self.lidClosed=lidIsClosed();
 }];
 self.port=[@"tcp:" stringByAppendingString:port];
 dispatch_queue_t q=dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0);
 dispatch_async(q,^{while(k==self.key){int c=accept(fd,NULL,NULL);if(c<0)break;dispatch_async(q,^{[self client:c session:k width:frameWidth height:frameHeight];close(c);dispatch_async(dispatch_get_main_queue(),^{if(k==self.key){self.launched=NO;self.label.stringValue=@"Waiting for the tablet. Check the USB cable and open TabView.";}});});}});
 self.label.stringValue=@"Opening TabView on your tablet…";
 NSString *serial=self.serial,*link=self.port,*destination=[NSString stringWithFormat:@"tcp:%u",ntohs(a.sin_port)];
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
 NSString *receiver=[adb(@[@"-s",serial,@"shell",@"pm",@"path",@"local.tabview.trial"]) hasPrefix:@"package:"]?@"local.tabview.trial/.Display":@"local.tabview.usb/.Display";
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
 signal(SIGPIPE,SIG_IGN);NSApplication *a=NSApplication.sharedApplication;
 if(argc>1&&strcmp(argv[1],"--test")==0){id v=virtualScreen(1340,800);printf("virtual display %u\n",[v displayID]);return v?0:1;}
 [a setActivationPolicy:NSApplicationActivationPolicyRegular];Controller *c=[Controller new];a.delegate=c;[a run];}return 0;}
