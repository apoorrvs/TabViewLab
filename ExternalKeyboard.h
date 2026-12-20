#import <IOKit/IOKitLib.h>

static BOOL keyboardTransport(NSString *transport,NSNumber *builtIn){
 return !builtIn.boolValue && ([transport isEqual:@"USB"] || [transport hasPrefix:@"Bluetooth"]);
}

// Query device metadata only. Do not open keyboards or observe key events.
static BOOL externalKeyboardPresent(void){
 NSMutableDictionary *match=CFBridgingRelease(IOServiceMatching("IOHIDDevice"));
 if(!match)return NO;
 match[@"IOPropertyMatch"]=@{@"PrimaryUsagePage":@1,@"PrimaryUsage":@6};
 io_iterator_t devices;
 if(IOServiceGetMatchingServices(kIOMainPortDefault,(__bridge_retained CFDictionaryRef)match,&devices)!=KERN_SUCCESS)return NO;
 BOOL found=NO;
 io_service_t device;
 while(!found&&(device=IOIteratorNext(devices))){
  NSString *transport=CFBridgingRelease(IORegistryEntryCreateCFProperty(device,CFSTR("Transport"),NULL,0));
  NSNumber *internal=CFBridgingRelease(IORegistryEntryCreateCFProperty(device,CFSTR("Built-In"),NULL,0));
  found=keyboardTransport(transport,internal);
  IOObjectRelease(device);
 }
 IOObjectRelease(devices);
 return found;
}
