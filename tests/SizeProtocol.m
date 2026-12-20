#import <Cocoa/Cocoa.h>
#import "Pairing.h"
#include <assert.h>

// Exercise the paired stream prefix without requiring a local network or a real identity.
@interface SizePeer:TVPair
@property NSUInteger sent,probes;
@property uint32_t width,height;
@property BOOL rejected;
@end
@implementation SizePeer
-(void)send:(NSData *)bytes then:(void (^)(void))next{
 assert(bytes.length==1&&*(const uint8_t *)bytes.bytes==0x55);
 self.sent++;next();
}
-(void)read:(uint32_t)n then:(void (^)(NSData *))next{
 assert(n==8);
 uint32_t response[]={CFSwapInt32HostToBig(self.width),CFSwapInt32HostToBig(self.height)};
 next([NSData dataWithBytes:response length:sizeof(response)]);
}
-(void)probe:(int)count{self.probes=count;}
-(void)end:(NSString *)message{self.rejected=YES;}
@end
int main(void){@autoreleasepool{
 SizePeer *legacy=[SizePeer new];
 [legacy requestSize];
 assert(!legacy.sent&&legacy.probes==10&&!legacy.frameWidth);
 uint32_t cases[][2]={{1340,800},{2400,1080},{4096,2160},{1080,1080},{0,0},{800,1340},{2401,1080},{4096,4096},{UINT32_MAX,800}};
 for(int i=0;i<sizeof(cases)/sizeof(cases[0]);i++){
  SizePeer *p=[SizePeer new];p.adaptive=YES;p.width=cases[i][0];p.height=cases[i][1];
  [p requestSize];
  assert(p.sent==1);
  if(i<4)assert(!p.rejected&&p.probes==10&&p.frameWidth==p.width&&p.frameHeight==p.height);
  else assert(p.rejected&&!p.probes);
 }
 puts("Wi-Fi resolution protocol passed");
}}
