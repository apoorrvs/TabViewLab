#import <Network/Network.h>

#import "Pairing.h"
@interface TVDiscovery : NSObject
@property(nonatomic,strong) nw_browser_t browser;
@property(nonatomic,strong) nw_endpoint_t endpoint;
@property(nonatomic) BOOL adaptive;
@property(nonatomic,strong) TVPair *attempt;
@property(nonatomic,strong) NSButton *pairButton,*wifiButton;
@property(nonatomic,copy) void (^changed)(void);
@property(nonatomic,copy) void (^needsVideo)(void);
@property(nonatomic,copy) void (^video)(TVWiFi *);
@property(nonatomic,weak) NSWindow *window;
@property(nonatomic,strong) NSButton *button;
@property(nonatomic,strong) NSTextField *status;
@property(nonatomic,strong) NSTimer *timer;
@end

@implementation TVDiscovery
-(void)forget:(id)sender{
 NSAlert *a=[NSAlert new];a.messageText=@"Forget paired tablet?";
 [a addButtonWithTitle:@"Cancel"];[a addButtonWithTitle:@"Forget"];
 [a beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse result){
  if(result==NSAlertSecondButtonReturn){
   [self stop:@"Tablet forgotten"];
   [NSUserDefaults.standardUserDefaults removeObjectForKey:@"tabletPin"];
   if(self.changed)self.changed();
  }
 }];
}
-(void)pair:(id)sender{
 if(!self.endpoint)return;
 if(sender==self.wifiButton&&!CGPreflightScreenCaptureAccess()){self.status.stringValue=@"Allow Screen Recording";if(self.needsVideo)self.needsVideo();return;}
 nw_endpoint_t target=self.endpoint;
 [self stop:@"Verifying…"];
 self.button.title=@"Cancel";
 self.attempt=[TVPair new];self.attempt.window=self.window;self.attempt.status=self.status;
 __weak TVDiscovery *owner=self;
 if(sender==self.wifiButton)self.attempt.video=self.video;
 self.attempt.adaptive=self.adaptive;
 self.attempt.finish=^(NSString *result){
  owner.attempt=nil;owner.status.stringValue=result;owner.button.title=@"Find Devices";
  if(owner.changed)owner.changed();
 };
 [self.attempt start:target];
 if(self.changed)self.changed();
}
-(void)stop:(NSString *)message {
 [self.attempt end:message];self.endpoint=nil;self.pairButton.enabled=NO;self.wifiButton.enabled=NO;
 [self.timer invalidate]; self.timer=nil;
 nw_browser_t old=self.browser;
 self.browser=nil;
 if(old) nw_browser_cancel(old);
 self.button.title=@"Find Devices";
 self.status.stringValue=message;
 if(self.changed)self.changed();
}
-(void)toggle:(id)sender {
 if(self.browser||self.attempt){[self stop:@"Nearby devices"];return;}
 nw_browse_descriptor_t desc=nw_browse_descriptor_create_bonjour_service("_tabview._tcp","local.");
 nw_browse_descriptor_set_include_txt_record(desc,true);
 self.browser=nw_browser_create(desc,nw_parameters_create());
 if(!self.browser){[self stop:@"Discovery unavailable"];return;}
 self.button.title=@"Stop Search";
 self.status.stringValue=@"Searching local network…";
 __weak TVDiscovery *owner=self;
 __weak nw_browser_t session=self.browser;
 nw_browser_set_queue(self.browser,dispatch_get_main_queue());
 nw_browser_set_state_changed_handler(self.browser,^(nw_browser_state_t state,nw_error_t error){
  TVDiscovery *d=owner;
  if(!d.browser||d.browser!=session)return;
  if(state==nw_browser_state_failed)[d stop:@"Check Local Network access"];
  if(state==nw_browser_state_waiting)d.status.stringValue=@"Waiting for local network access";
  if(state==nw_browser_state_ready)d.status.stringValue=@"Searching local network…";
 });
 NSMutableDictionary *names=[NSMutableDictionary dictionary];
 NSString *(^nameOf)(nw_browse_result_t)=^NSString *(nw_browse_result_t result){
  if(!result)return nil;
  nw_endpoint_t endpoint=nw_browse_result_copy_endpoint(result);
  const char *s=nw_endpoint_get_bonjour_service_name(endpoint);
  if(!s||strlen(s)!=12||strncmp(s,"TabView-",8)||strspn(s+8,"0123456789ABCDEF")!=4)return nil;
  return [NSString stringWithUTF8String:s];
 };
 nw_browser_set_browse_results_changed_handler(self.browser,^(nw_browse_result_t before,nw_browse_result_t after,bool complete){
  TVDiscovery *d=owner;
  if(!d.browser||d.browser!=session)return;
  NSString *removed=nameOf(before), *added=nameOf(after);
  if(removed)[names removeObjectForKey:removed];
  if(added)names[added]=after;
  if(!complete)return;
  nw_browse_result_t only=names.count==1?names.allValues.firstObject:nil;
  d.endpoint=only?nw_browse_result_copy_endpoint(only):nil;
  nw_txt_record_t txt=only?nw_browse_result_copy_txt_record_object(only):nil;
  d.adaptive=txt && nw_txt_record_find_key(txt,"size1")==nw_txt_record_find_key_non_empty_value;
  d.pairButton.enabled=d.endpoint!=nil;d.wifiButton.enabled=d.endpoint!=nil;
  if(!names.count)d.status.stringValue=@"Searching local network…";
  else if(names.count==1)d.status.stringValue=[names.allKeys.firstObject stringByAppendingString:@" found"];
  else d.status.stringValue=[NSString stringWithFormat:@"%lu devices found",(unsigned long)names.count];
  if(d.changed)d.changed();
 });
 nw_browser_start(self.browser);
 if(self.changed)self.changed();
 self.timer=[NSTimer scheduledTimerWithTimeInterval:60 repeats:NO block:^(NSTimer *t){[owner stop:@"Search ended"]; }];
}
@end
