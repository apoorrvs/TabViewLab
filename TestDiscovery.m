#import <Cocoa/Cocoa.h>
#import <dns_sd.h>
#import <net/if.h>
#import "Discovery.h"

static BOOL waitFor(NSTextField *status, NSString *prefix){
 NSDate *limit=[NSDate dateWithTimeIntervalSinceNow:6];
 while(![status.stringValue hasPrefix:prefix] && limit.timeIntervalSinceNow>0)
  [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
 NSLog(@"%@",status.stringValue);
 return [status.stringValue hasPrefix:prefix];
}

static BOOL check(BOOL adaptive){
 TVDiscovery *d=[TVDiscovery new];
 d.button=[NSButton new];d.status=[NSTextField labelWithString:@""];
 [d toggle:nil];
 DNSServiceRef test=NULL;
 // TXT-aware browsing requires an actual interface. Keep the test on loopback.
 uint32_t loopback=if_nametoindex("lo0");
 if(!loopback||DNSServiceRegister(&test,0,loopback,"TabView-9AB2","_tabview._tcp","local.",NULL,htons(55123),adaptive?8:0,adaptive?"\007size1=1":NULL,NULL,NULL))return NO;
 BOOL found=waitFor(d.status,@"TabView-9AB2 found") && d.adaptive==adaptive;
 DNSServiceRefDeallocate(test);
 BOOL gone=waitFor(d.status,@"Searching");
 [d.timer fire];
 BOOL done=!d.browser&&!d.timer&&[d.status.stringValue isEqual:@"Search ended"];
 NSLog(@"found=%d removed=%d timeout=%d",found,gone,done);
 return found&&gone&&done;
}
int main(void){@autoreleasepool{
 [NSApplication sharedApplication];
 return check(NO)&&check(YES)?0:2;
}}
