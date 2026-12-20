#import <Network/Network.h>
#import <time.h>

static inline BOOL TVValidSize(NSUInteger w,NSUInteger h){
 return w>=240 && h>=240 && w<=4096 && h<=4096 && !((w|h)&1) && w*h<=4096*2160;
}

static int64_t TVClockUS(void){return clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)/1000;}

// Keep at most three writes in flight. End a stalled stream rather than
// dropping arbitrary H.264 reference frames or queueing an unbounded delay.
@interface TVWiFi : NSObject
@property(nonatomic,strong) nw_connection_t conn;
@property(nonatomic,strong) dispatch_semaphore_t room;
@property(nonatomic) int64_t offset;
@property(nonatomic) NSUInteger frameWidth,frameHeight;
@property(atomic) BOOL failed,waiting;
@end
@implementation TVWiFi
-(instancetype)init{
 if((self=[super init]))_room=dispatch_semaphore_create(3);
 return self;
}
-(BOOL)write:(NSData *)bytes{
 if(self.failed)return NO;
 if(dispatch_semaphore_wait(self.room,DISPATCH_TIME_NOW)){
  // Pause new encodes during packet loss. Keep the encoded reference frame.
  self.waiting=YES;
  long expired=dispatch_semaphore_wait(self.room,dispatch_time(DISPATCH_TIME_NOW,6*NSEC_PER_SEC));
  self.waiting=NO;
  if(expired){NSLog(@"TabView Wi-Fi send stalled for 6 seconds");self.failed=YES;return NO;}
  if(self.failed){dispatch_semaphore_signal(self.room);return NO;}
 }
 dispatch_data_t data=dispatch_data_create(bytes.bytes,bytes.length,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{(void)bytes;});
 nw_connection_send(self.conn,data,NW_CONNECTION_DEFAULT_MESSAGE_CONTEXT,true,^(nw_error_t error){
  if(error&&!self.failed){NSLog(@"TabView Wi-Fi send error %d",nw_error_get_error_code(error));self.failed=YES;}
  dispatch_semaphore_signal(self.room);
 });
 return YES;
}
-(void)close{
 self.failed=YES;
 nw_connection_cancel(self.conn);
}
@end
