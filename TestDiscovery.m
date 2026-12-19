#import <Cocoa/Cocoa.h>
#import <dns_sd.h>
#import "Discovery.h"

static BOOL waitFor(NSTextField *status, NSString *prefix){
 NSDate *limit=[NSDate dateWithTimeIntervalSinceNow:6];
 while(![status.stringValue hasPrefix:prefix] && limit.timeIntervalSinceNow>0)
  [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
 NSLog(@"%@",status.stringValue);
 return [status.stringValue hasPrefix:prefix];
}

int main(void){@autoreleasepool{
 [NSApplication sharedApplication];
 TVDiscovery *d=[TVDiscovery new];
 d.button=[NSButton new];d.status=[NSTextField labelWithString:@""];
 [d toggle:nil];
 DNSServiceRef test=NULL;
 if(DNSServiceRegister(&test,0,kDNSServiceInterfaceIndexLocalOnly,"TabView-9AB2","_tabview._udp","local.",NULL,htons(55123),0,NULL,NULL,NULL))return 1;
 BOOL found=waitFor(d.status,@"TabView-9AB2 found");
 DNSServiceRefDeallocate(test);
 BOOL gone=waitFor(d.status,@"Searching");
 [d.timer fire];
 BOOL done=!d.browser&&!d.timer&&[d.status.stringValue isEqual:@"Search ended"];
 NSLog(@"found=%d removed=%d timeout=%d",found,gone,done);
 return found&&gone&&done?0:2;
}}
