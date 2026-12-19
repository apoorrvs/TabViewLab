#import <Network/Network.h>

// Discovery is passive. Never resolve, connect or give input access to a result.
@interface TVDiscovery : NSObject
@property(nonatomic,strong) nw_browser_t browser;
@property(nonatomic,strong) NSButton *button;
@property(nonatomic,strong) NSTextField *status;
@property(nonatomic,strong) NSTimer *timer;
@end

@implementation TVDiscovery
-(void)stop:(NSString *)message {
 [self.timer invalidate]; self.timer=nil;
 nw_browser_t old=self.browser;
 self.browser=nil;
 if(old) nw_browser_cancel(old);
 self.button.title=@"Find tablets";
 self.status.stringValue=message;
}
-(void)toggle:(id)sender {
 if(self.browser){[self stop:@"Discovery off"];return;}
 nw_browse_descriptor_t desc=nw_browse_descriptor_create_bonjour_service("_tabview._udp","local.");
 self.browser=nw_browser_create(desc,nw_parameters_create());
 if(!self.browser){[self stop:@"Discovery unavailable"];return;}
 self.button.title=@"Stop search";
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
 NSMutableSet<NSString *> *names=[NSMutableSet set];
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
  if(removed)[names removeObject:removed];
  if(added)[names addObject:added];
  if(!complete)return;
  if(!names.count)d.status.stringValue=@"Searching local network…";
  else if(names.count==1)d.status.stringValue=[names.anyObject stringByAppendingString:@" found • unpaired"];
  else d.status.stringValue=[NSString stringWithFormat:@"%lu tablets found • unpaired",(unsigned long)names.count];
 });
 nw_browser_start(self.browser);
 self.timer=[NSTimer scheduledTimerWithTimeInterval:60 repeats:NO block:^(NSTimer *t){[owner stop:@"Search ended"]; }];
}
@end
