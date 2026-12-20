#import <Foundation/Foundation.h>
#import <Network/Network.h>
#include <assert.h>

// Hold network completions until the test releases a send slot.
static NSMutableArray *pending;
#define nw_connection_send(conn,data,context,complete,callback...) [pending addObject:[callback copy]]
#import "WiFi.h"

int main(void){@autoreleasepool{
 pending=[NSMutableArray array];
 TVWiFi *link=[TVWiFi new];
 NSData *packet=[NSData data];
 for(int i=0;i<3;i++)assert([link write:packet]);
 void (^finish)(nw_error_t)=pending.firstObject;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_global_queue(0,0),^{
  assert(link.waiting);
  finish(nil);
 });
 assert([link write:packet]);
 assert(!link.waiting&&!link.failed&&pending.count==4);
 puts("One-second stall recovered");
 assert(![link write:packet]);
 assert(link.failed&&!link.waiting&&pending.count==4);
 puts("Persistent stall stopped safely");
}}
