#import <Cocoa/Cocoa.h>
#import <dlfcn.h>

// Only change the built-in display, and only for this app's lifetime.
static BOOL panelEnabled(CGDirectDisplayID panel,BOOL enabled){
 typedef CGError (*Configure)(CGDisplayConfigRef,CGDirectDisplayID,bool);
 static Configure configure;
 static dispatch_once_t once;
 dispatch_once(&once,^{
  void *lib=dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",RTLD_LAZY);
  if(lib)configure=(Configure)dlsym(lib,"SLSConfigureDisplayEnabled");
 });
 if(!configure||!panel)return NO;
 CGDisplayConfigRef config=NULL;
 if(CGBeginDisplayConfiguration(&config)!=kCGErrorSuccess)return NO;
 if(configure(config,panel,enabled)!=kCGErrorSuccess){CGCancelDisplayConfiguration(config);return NO;}
 return CGCompleteDisplayConfiguration(config,kCGConfigureForAppOnly)==kCGErrorSuccess;
}
