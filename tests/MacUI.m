// Local AppKit regression checks. No device, screen capture or permission prompts.
#define main TabViewProgram
#import "../main.m"
#undef main
#include <assert.h>

@interface PreviewController:Controller
@end
@implementation PreviewController
-(void)refreshPermissions{[self permissionState:NO touch:NO];}
@end

static void reachable(NSControl *control){
 NSView *root=control.window.contentView;
 NSPoint point=[control convertPoint:NSMakePoint(NSMidX(control.bounds),NSMidY(control.bounds)) toView:root.superview];
 NSView *hit=[root hitTest:point];
 if(hit!=control&&![hit isDescendantOf:control]){
  NSLog(@"Unreachable control %@ under %@",control,hit);abort();
 }
}
static void click(NSButton *button){
 reachable(button);assert(button.enabled);
 [button performClick:nil];
}
int main(void){@autoreleasepool{
 [NSApplication sharedApplication];
 PreviewController *c=[PreviewController new];c.sock=-1;
 c.win=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,756,536) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskFullSizeContentView backing:NSBackingStoreBuffered defer:NO];
 c.win.title=@"TabView Adaptive";
 c.discovery=[TVDiscovery new];c.discovery.window=c.win;
 __weak PreviewController *owner=c;
 c.discovery.changed=^{[owner updateWirelessActions];};
 [c buildWindow];[c refreshPermissions];[c showHint];[c choosePage:c.sections[TVUSB]];
 [c.win.contentView layoutSubtreeIfNeeded];
 assert(c.page==TVUSB&&!c.displayPane.hidden&&!c.button.hidden);
 assert(!c.setupAlert.hidden&&[c.button.title isEqual:@"Set Up Display"]);
 reachable(c.button);reachable(c.orientation);
 c.orientation.selectedSegment=1;[c orientationChanged:c.orientation];
 assert(c.art.portrait);
 click(c.sections[TVWireless]);
 assert(c.button.hidden&&c.discovery.wifiButton.hidden&&!c.art.portrait);
 assert(c.discovery.button.keyEquivalent.length);reachable(c.discovery.button);
 assert(!c.discovery.wifiButton.enabled&&c.discovery.wifiButton.target==c.discovery);
 click(c.discovery.button);
 assert(c.discovery.browser&&!c.discovery.button.keyEquivalent.length);
 click(c.discovery.button);
 assert(!c.discovery.browser&&c.discovery.button.keyEquivalent.length);
 c.discovery.endpoint=nw_endpoint_create_bonjour_service("TabView-1234","_tabview._tcp","local.");
 [c updateWirelessActions];
 assert(!c.discovery.wifiButton.hidden&&!c.discovery.button.keyEquivalent.length);
 reachable(c.discovery.button);reachable(c.discovery.wifiButton);reachable(c.discovery.pairButton);
 assert(!c.button.keyEquivalent.length);
 NSMenu *view=[NSApp.mainMenu itemWithTitle:@"View"].submenu;
 assert([view itemAtIndex:TVPermissions].target==c);
 [view performActionForItemAtIndex:TVPermissions];
 reachable(c.videoButton);reachable(c.touchButton);
 assert(c.displayPane.hidden&&!c.permissionPane.hidden);
 assert(!c.discovery.wifiButton.keyEquivalent.length);
 [c permissionState:YES touch:NO];assert(c.setupAlert.hidden&&!c.videoButton.enabled&&c.touchButton.enabled);
 click(c.sections[TVDevices]);reachable(c.forgetButton);
 click(c.sections[TVGuide]);assert(!c.guidePane.hidden);
 click(c.sections[TVUSB]);assert(c.art.portrait&&c.orientation.selectedSegment==1);
 assert([c.button.title isEqual:@"Start Display"]);
 c.screen=[NSObject new];c.activeSize=@"1080 × 2400";[c updateDisplay];
 assert(!c.orientation.enabled&&!c.sections[TVWireless].enabled&&!c.button.hidden);
 assert(!c.button.keyEquivalent.length);
 c.sessionLive=YES;[c updateDisplay];
 assert(c.art.connected&&[c.sizeText.stringValue isEqual:c.activeSize]);
 [c choosePage:c.sections[TVWireless]];assert(c.page==TVUSB);
 click(c.sections[TVGuide]);assert(!c.quickStop.hidden);click(c.quickStop);
 assert(!c.screen&&c.quickStop.hidden&&c.orientation.enabled&&c.sections[TVWireless].enabled);
 click(c.sections[TVWireless]);
 c.screen=[NSObject new];[c updateDisplay];
 assert(!c.button.hidden&&c.discovery.wifiButton.hidden&&c.nearbyRow.hidden);
 reachable(c.button);reachable(c.panelButton);click(c.button);
 assert(c.button.hidden&&!c.nearbyRow.hidden);
 puts("Mac interface checks passed.");
}}
