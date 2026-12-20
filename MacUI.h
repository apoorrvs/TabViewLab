#pragma once
#import "DisplayArt.h"

// The window has a fixed content size. All frames below are in AppKit points.
typedef NS_ENUM(NSInteger, TVPage) { TVUSB, TVWireless, TVPermissions, TVDevices, TVGuide };
static NSColor *TVSecondary(void){return NSColor.secondaryLabelColor;}
static NSTextField *TVText(NSView *parent,NSRect frame,NSString *value,CGFloat size,NSFontWeight weight){
 NSTextField *text=[NSTextField wrappingLabelWithString:value];
 text.frame=frame;text.font=[NSFont systemFontOfSize:size weight:weight];
 text.textColor=NSColor.labelColor;
 [parent addSubview:text];return text;
}
static NSTextField *TVNote(NSView *parent,NSRect frame,NSString *value){
 NSTextField *v=TVText(parent,frame,value,13,NSFontWeightRegular);v.textColor=TVSecondary();return v;
}
static NSImage *TVSymbol(NSString *name,CGFloat size){
 NSImageSymbolConfiguration *config=[NSImageSymbolConfiguration configurationWithPointSize:size weight:NSFontWeightRegular];
 return [[NSImage imageWithSystemSymbolName:name accessibilityDescription:nil] imageWithSymbolConfiguration:config];
}
// Give narrow symbols such as the USB plug the same leading column as Wi-Fi.
static NSImage *TVSidebarIcon(NSString *name){
 NSImage *symbol=TVSymbol(name,15);
 NSImage *icon=[NSImage imageWithSize:NSMakeSize(25,21) flipped:NO drawingHandler:^BOOL(NSRect bounds){
  NSSize sz=symbol.size;
  [symbol drawAtPoint:NSMakePoint(round((20-sz.width)/2),round((21-sz.height)/2))
             fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
  return YES;
 }];
 icon.template=YES;return icon;
}
static NSImageView *TVGlyph(NSView *parent,NSString *symbol,NSRect frame){
 NSImageView *v=[NSImageView imageViewWithImage:TVSymbol(symbol,16)];
 v.frame=frame;v.contentTintColor=NSColor.controlAccentColor;
 [parent addSubview:v];return v;
}
static NSButton *TVAction(NSView *parent,NSRect frame,NSString *title,id target,SEL action){
 NSButton *button=[NSButton buttonWithTitle:title target:target action:action];
 button.frame=frame;
 [parent addSubview:button];return button;
}
static NSBox *TVBox(NSView *parent,NSRect frame,CGFloat radius){
 NSBox *box=[[NSBox alloc]initWithFrame:frame];
 box.boxType=NSBoxCustom;box.titlePosition=NSNoTitle;box.contentViewMargins=NSZeroSize;
 box.borderWidth=1;box.cornerRadius=radius;box.borderColor=NSColor.separatorColor;
 box.fillColor=NSColor.controlBackgroundColor;
 [parent addSubview:box];return box;
}
static void TVRule(NSView *parent,CGFloat x,CGFloat y,CGFloat w){
 NSBox *line=[[NSBox alloc]initWithFrame:NSMakeRect(x,y,w,1)];
 line.boxType=NSBoxSeparator;[parent addSubview:line];
}
static void TVRow(NSView *parent,CGFloat y,NSString *symbol,NSString *title){
 TVGlyph(parent,symbol,NSMakeRect(15,y-11,23,22));
 TVText(parent,NSMakeRect(48,y-11,260,21),title,13,NSFontWeightMedium);
}
static NSView *TVPane(NSView *parent){
 NSView *v=[[NSView alloc]initWithFrame:parent.bounds];[parent addSubview:v];return v;
}
@interface TVDetailView : NSView
@end
@implementation TVDetailView
-(void)drawRect:(NSRect)dirtyRect{
 [NSColor.windowBackgroundColor setFill];NSRectFill(self.bounds);
}
@end

@interface Controller ()
@property TVPage page,transport;
@property NSArray<NSButton *> *sections;
@property NSBox *selection;
@property NSTextField *heading,*stateText,*sizeText,*grantText,*touchText,*pairedText,*permissionNote;
@property NSImageView *stateDot,*setupAlert;
@property TVDisplayArt *art;
@property NSView *displayPane,*permissionPane,*devicePane,*guidePane,*nearbyRow,*orientationRow;
@property NSButton *quickStop;
@property NSTextField *landscapeOnly;
@property NSInteger usbOrientation;
@property BOOL sessionLive;
@property NSString *activeSize;
-(void)start:(id)sender;
-(void)togglePanel:(id)sender;
-(void)video:(id)sender;
-(void)touchAccess:(id)sender;
-(void)showIdentity:(NSButton*)sender;
-(void)refreshPermissions;
-(void)stop;
@end

@implementation Controller (MacUI)
-(void)installMenus{
 NSMenu *menu=[NSMenu new];
 NSMenu *(^add)(NSString *)=^NSMenu *(NSString *title){
  NSMenu *items=[[NSMenu alloc]initWithTitle:title];
  [menu addItemWithTitle:title action:nil keyEquivalent:@""].submenu=items;
  return items;
 };
 NSMenu *app=add(self.win.title);
 [app addItemWithTitle:[@"About " stringByAppendingString:self.win.title] action:@selector(orderFrontStandardAboutPanel:) keyEquivalent:@""];
 [app addItem:NSMenuItem.separatorItem];
 [app addItemWithTitle:@"Hide TabView" action:@selector(hide:) keyEquivalent:@"h"];
 [app addItemWithTitle:@"Quit TabView" action:@selector(terminate:) keyEquivalent:@"q"];
 NSMenu *view=add(@"View");
 for(NSButton *section in self.sections){
  NSMenuItem *item=[view addItemWithTitle:section.title action:@selector(choosePage:) keyEquivalent:@[@"1",@"2",@",",@"3",@"?"][section.tag]];
  item.target=self;item.tag=section.tag;
 }
 NSMenu *window=add(@"Window");
 [window addItemWithTitle:@"Minimise" action:@selector(performMiniaturize:) keyEquivalent:@"m"];
 [window addItemWithTitle:@"Close" action:@selector(performClose:) keyEquivalent:@"w"];
 NSApp.windowsMenu=window;NSApp.mainMenu=menu;
}
-(void)sidebar:(NSView *)root{
 NSVisualEffectView *side=[[NSVisualEffectView alloc]initWithFrame:NSMakeRect(0,0,204,536)];
 side.material=NSVisualEffectMaterialSidebar;side.blendingMode=NSVisualEffectBlendingModeBehindWindow;
 [root addSubview:side];
 NSBox *edge=[[NSBox alloc]initWithFrame:NSMakeRect(203,0,1,536)];edge.boxType=NSBoxSeparator;[root addSubview:edge];
 NSImageView *icon=[NSImageView imageViewWithImage:NSApp.applicationIconImage];
 icon.frame=NSMakeRect(14,438,52,52);icon.imageScaling=NSImageScaleProportionallyUpOrDown;[side addSubview:icon];
 TVText(side,NSMakeRect(72,462,120,23),@"TabView",18,NSFontWeightBold);
 NSString *edition=[self.win.title isEqual:@"TabView"]?@"Mac display":[self.win.title substringFromIndex:8];
 TVNote(side,NSMakeRect(72,443,120,19),edition);
 for(int i=0;i<2;i++){
  NSTextField *heading=TVText(side,NSMakeRect(22,i?281:395,160,18),i?@"Settings":@"Connection",12,NSFontWeightSemibold);
  heading.textColor=TVSecondary();
 }
 self.selection=TVBox(side,NSMakeRect(11,354,182,35),10);
 self.selection.borderWidth=0;self.selection.fillColor=NSColor.controlAccentColor;
 NSMutableArray *buttons=[NSMutableArray array];
 NSArray *titles=@[@"USB cable",@"Wi-Fi",@"Permissions",@"Pairing",@"Quick guide"];
 NSArray *symbols=@[@"cable.connector",@"wifi",@"hand.raised",@"link",@"questionmark.circle"];
 CGFloat ys[]={354,316,240,202,16};
 for(NSInteger i=0;i<titles.count;i++){
  NSButton *b=TVAction(side,NSMakeRect(22,ys[i],167,35),titles[i],self,@selector(choosePage:));
  b.tag=i;b.bordered=NO;b.alignment=NSTextAlignmentLeft;
  b.image=TVSidebarIcon(symbols[i]);b.imagePosition=NSImageLeading;b.font=[NSFont systemFontOfSize:14 weight:NSFontWeightMedium];
  b.accessibilityLabel=titles[i];[buttons addObject:b];
 }
 self.sections=buttons;
 self.setupAlert=TVGlyph(side,@"exclamationmark.circle.fill",NSMakeRect(162,248,18,18));
 self.setupAlert.toolTip=@"Screen Recording is required";
 self.quickStop=TVAction(side,NSMakeRect(16,64,171,34),@"Stop Display",self,@selector(start:));
 self.quickStop.image=TVSymbol(@"stop.fill",11);self.quickStop.imagePosition=NSImageLeading;
}
-(void)displayControls:(NSView *)pane{
 self.art=[[TVDisplayArt alloc]initWithFrame:NSMakeRect(51,301,450,164)];[pane addSubview:self.art];
 NSView *rows=TVBox(pane,NSMakeRect(32,141,488,149),14).contentView;
 TVRule(rows,48,98,436);TVRule(rows,48,49,436);
 self.orientationRow=[[NSView alloc]initWithFrame:NSMakeRect(0,99,485,47)];[rows addSubview:self.orientationRow];
 TVRow(self.orientationRow,24,@"rotate.right",@"Orientation");
 self.orientation=[NSSegmentedControl segmentedControlWithLabels:@[@"Landscape",@"Portrait"] trackingMode:NSSegmentSwitchTrackingSelectOne target:self action:@selector(orientationChanged:)];
 self.orientation.frame=NSMakeRect(262,9,211,31);self.orientation.selectedSegment=0;
 self.orientation.segmentStyle=NSSegmentStyleRounded;self.orientation.accessibilityLabel=@"Display orientation";
 [self.orientationRow addSubview:self.orientation];
 self.nearbyRow=[[NSView alloc]initWithFrame:NSMakeRect(0,99,485,47)];[rows addSubview:self.nearbyRow];
 TVGlyph(self.nearbyRow,@"wifi",NSMakeRect(15,12,23,22));
 self.discovery.status=TVText(self.nearbyRow,NSMakeRect(48,12,270,21),@"Nearby devices",13,NSFontWeightMedium);
 self.landscapeOnly=TVNote(self.nearbyRow,NSMakeRect(322,12,148,21),@"Landscape");
 self.landscapeOnly.alignment=NSTextAlignmentRight;
 self.discovery.button=TVAction(pane,NSMakeRect(352,55,172,44),@"Find Devices",self.discovery,@selector(toggle:));
 TVRow(rows,74,@"aspectratio",@"Resolution");
 self.sizeText=TVNote(rows,NSMakeRect(213,63,257,21),@"Automatic");self.sizeText.alignment=NSTextAlignmentRight;
 TVRow(rows,25,@"laptopcomputer",@"Mac display");
 self.panelButton=TVAction(rows,NSMakeRect(337,9,138,32),@"Turn Off",self,@selector(togglePanel:));
 self.panelButton.enabled=NO;
 self.panelButton.toolTip=@"Turn off the built-in screen while streaming. The keyboard and trackpad stay active.";
 self.panelButton.accessibilityLabel=@"Turn off Mac display";
 self.label=TVNote(pane,NSMakeRect(33,17,302,76),@"");
 self.label.selectable=YES;
 self.button=TVAction(pane,NSMakeRect(352,55,172,44),@"Start Display",self,@selector(start:));
 self.button.controlSize=NSControlSizeLarge;
 self.discovery.wifiButton=TVAction(pane,NSMakeRect(352,69,172,44),@"Connect",self.discovery,@selector(pair:));
 self.discovery.wifiButton.controlSize=NSControlSizeLarge;self.discovery.wifiButton.enabled=NO;
 self.discovery.pairButton=TVAction(pane,NSMakeRect(359,37,160,28),@"Pair Only",self.discovery,@selector(pair:));
 self.discovery.pairButton.enabled=NO;
}
-(void)settingsControls{
 NSView *p=self.permissionPane;
 TVNote(p,NSMakeRect(33,393,479,58),@"Choose what your Android device can do on this Mac. Only allow access for devices you trust.");
 NSView *box=TVBox(p,NSMakeRect(32,198,488,200),14).contentView;
 TVRule(box,48,99,436);
 TVRow(box,172,@"rectangle.inset.filled.and.person.filled",@"Screen Recording");
 TVRow(box,73,@"hand.tap",@"Accessibility");
 self.grantText=TVNote(box,NSMakeRect(48,107,286,49),@"");
 self.touchText=TVNote(box,NSMakeRect(48,7,286,49),@"");
 self.videoButton=TVAction(box,NSMakeRect(343,133,129,33),@"Allow",self,@selector(video:));
 self.touchButton=TVAction(box,NSMakeRect(343,33,129,33),@"Allow",self,@selector(touchAccess:));
 self.videoButton.accessibilityLabel=@"Allow Screen Recording";self.touchButton.accessibilityLabel=@"Allow Accessibility";
 self.permissionNote=TVNote(p,NSMakeRect(34,87,476,87),@"If macOS asks you to quit and reopen TabView, do so to apply the change.");
 p=self.devicePane;
 TVNote(p,NSMakeRect(33,393,480,58),@"Pair over Wi-Fi to remember a trusted Android device. USB works separately.");
 box=TVBox(p,NSMakeRect(32,198,488,200),14).contentView;
 TVRule(box,48,99,436);
 TVRow(box,172,@"ipad",@"Paired device");
 self.pairedText=TVNote(box,NSMakeRect(48,105,284,50),@"");
 self.forgetButton=TVAction(box,NSMakeRect(341,132,133,34),@"Forget…",self.discovery,@selector(forget:));
 self.forgetButton.hasDestructiveAction=YES;
 TVRow(box,73,@"key",@"Mac identity");
 TVNote(box,NSMakeRect(48,7,279,49),@"Check the fingerprint that identifies this Mac during pairing.");
 TVAction(box,NSMakeRect(341,33,133,34),@"Show Identity",self,@selector(showIdentity:));
 TVNote(p,NSMakeRect(34,87,477,87),@"On the first connection, compare all six code groups on both screens before you approve. To switch devices, forget the previous pairing on both.");
}
-(void)guideControls{
 NSView *p=self.guidePane;
 NSArray *titles=@[@"Connect by USB",@"Connect by Wi-Fi",@"Control your Mac",@"Type with the lid closed"];
 NSArray *symbols=@[@"cable.connector",@"wifi",@"hand.tap",@"keyboard"];
 NSArray *tips=@[
  @"Enable USB debugging on Android. Connect a data cable, select USB cable here and click Start Display. Approve only your own Mac.",
  @"Use the same trusted network. On Android, select Wi-Fi and show the device. Click Find Devices here, then Connect. Wi-Fi uses landscape.",
  @"Allow Accessibility. Tap to click, swipe to scroll, or hold a window title for half a second and drag. Pinch to zoom in supported apps.",
  @"Keep your Mac on power. Tap a text field to open the Android keyboard. A physical keyboard keeps it hidden."];
 NSView *box=TVBox(p,NSMakeRect(32,42,488,411),14).contentView;
 for(int i=0;i<4;i++){
  CGFloat y=383-102*i;
  TVRow(box,y,symbols[i],titles[i]);
  TVNote(box,NSMakeRect(48,y-68,421,53),tips[i]);
  if(i<3)TVRule(box,48,y-77,436);
 }
}
-(void)buildWindow{
 self.win.titleVisibility=NSWindowTitleHidden;self.win.titlebarAppearsTransparent=YES;
 self.win.movableByWindowBackground=YES;
 self.win.titlebarSeparatorStyle=NSTitlebarSeparatorStyleNone;
 NSView *root=self.win.contentView;
 [self sidebar:root];
 NSView *detail=[[TVDetailView alloc]initWithFrame:NSMakeRect(204,0,552,536)];detail.clipsToBounds=YES;[root addSubview:detail];
 self.heading=TVText(detail,NSMakeRect(33,467,320,35),@"",24,NSFontWeightBold);
 self.stateText=TVNote(detail,NSMakeRect(340,472,179,22),@"");
 self.stateText.alignment=NSTextAlignmentRight;
 self.stateDot=TVGlyph(detail,@"circle.fill",NSMakeRect(350,478,10,10));
 self.stateDot.imageScaling=NSImageScaleProportionallyDown;
 self.displayPane=TVPane(detail);self.permissionPane=TVPane(detail);
 self.devicePane=TVPane(detail);self.guidePane=TVPane(detail);
 [self displayControls:self.displayPane];[self settingsControls];[self guideControls];
 [self installMenus];
}
-(void)orientationChanged:(id)sender{
 self.usbOrientation=self.orientation.selectedSegment;
 self.art.portrait=self.usbOrientation==1;
}
-(void)updatePairing{
 BOOL paired=[NSUserDefaults.standardUserDefaults dataForKey:@"tabletPin"]!=nil;
 self.pairedText.stringValue=paired?@"One device is saved on this Mac.":@"No device saved. Choose Wi-Fi to pair.";
 self.forgetButton.enabled=paired&&!self.screen&&!self.discovery.attempt;
}
-(void)permissionState:(BOOL)video touch:(BOOL)touch{
 self.videoButton.title=video?@"Allowed":@"Allow…";
 self.touchButton.title=touch?@"Allowed":@"Allow…";
 self.videoButton.enabled=!video;self.touchButton.enabled=!touch;
 self.grantText.stringValue=@"Required to show the second desktop on your Android device.";
 self.touchText.stringValue=@"Optional. Let the device control your Mac with gestures and typing.";
 self.setupAlert.hidden=video;
 if(!self.screen)self.button.title=video?@"Start Display":@"Set Up Display";
 if(!video)self.permissionNote.stringValue=@"Allow Screen Recording first. Reopen TabView if macOS asks.";
 else if(!touch)self.permissionNote.stringValue=@"You can start the display now. For touch and typing, allow Accessibility.";
 if(video&&touch)self.permissionNote.stringValue=@"Both permissions are enabled. Choose USB cable or Wi-Fi to connect.";
}
-(void)updateWirelessActions{
 BOOL idle=self.transport==TVWireless&&!self.screen;
 BOOL visible=idle&&self.page==TVWireless;
 BOOL found=self.discovery.endpoint!=nil;
 BOOL busy=self.discovery.browser||self.discovery.attempt;
 NSButton *search=self.discovery.button;
 search.hidden=!idle;
 self.landscapeOnly.hidden=found;
 search.controlSize=found?NSControlSizeRegular:NSControlSizeLarge;
 search.frame=found?NSMakeRect(360,247,148,32):self.button.frame;
 search.keyEquivalent=visible&&!found&&!busy?@"\r":@"";
 self.discovery.wifiButton.hidden=self.discovery.pairButton.hidden=!idle||!found;
 self.discovery.wifiButton.keyEquivalent=visible&&found?@"\r":@"";
 [self updatePairing];
}
-(void)updateDisplay{
 BOOL wifi=self.transport==TVWireless,active=self.screen!=nil,live=active&&self.sessionLive;
 BOOL visible=self.page==TVUSB||self.page==TVWireless;
 self.displayPane.hidden=!visible;
 self.permissionPane.hidden=self.page!=TVPermissions;
 self.devicePane.hidden=self.page!=TVDevices;
 self.guidePane.hidden=self.page!=TVGuide;
 self.heading.stringValue=@[@"USB display",@"Wi-Fi display",@"Permissions",@"Pairing",@"Quick guide"][self.page];
 self.stateText.hidden=self.stateDot.hidden=!visible&&!active;
 self.stateText.stringValue=live?@"Connected":active?@"Connecting…":@"Not connected";
 CGFloat length=ceil(self.stateText.intrinsicContentSize.width);
 [self.stateDot setFrameOrigin:NSMakePoint(519-length-16,478)];
 self.stateDot.contentTintColor=live?NSColor.systemGreenColor:active?NSColor.systemOrangeColor:NSColor.tertiaryLabelColor;
 self.quickStop.hidden=!active||visible;
 self.art.connected=live;self.art.wireless=wifi;self.art.portrait=!wifi&&self.usbOrientation==1;
 self.sections[TVUSB].enabled=!active||!wifi;
 self.sections[TVWireless].enabled=!active||wifi;
 self.orientation.enabled=!active&&!wifi;
 self.orientation.selectedSegment=wifi?0:self.usbOrientation;
 self.orientationRow.hidden=wifi&&!active;
 self.nearbyRow.hidden=!self.orientationRow.hidden;
 self.sizeText.stringValue=live&&self.activeSize.length?self.activeSize:@"Automatic";
 self.button.hidden=wifi&&!active;
 self.button.title=active?@"Stop Display":self.videoButton.enabled?@"Set Up Display":@"Start Display";
 self.button.keyEquivalent=visible&&!self.button.hidden&&!active?@"\r":@"";
 [self updateWirelessActions];
}
-(void)showHint{
 if(self.screen)return;
 self.label.stringValue=self.transport==TVWireless?
  @"On Android, choose Wi-Fi and show your device on the same network.":
  @"Connect your Android device with a USB data cable and enable USB debugging.";
}
-(void)choosePage:(id)sender{
 TVPage next=[sender tag];
 if(next==TVUSB||next==TVWireless){
  if(self.screen&&next!=self.transport)return;
  if(next!=self.transport){
   [self.discovery stop:@"Nearby devices"];
   self.transport=next;
   [self showHint];
  }
 }
 self.page=next;
 [self.selection setFrameOrigin:NSMakePoint(11,self.sections[next].frame.origin.y)];
 for(NSButton *button in self.sections){
  BOOL selected=button.tag==next;
  NSColor *color=selected?NSColor.whiteColor:NSColor.labelColor;
  button.contentTintColor=selected?color:NSColor.controlAccentColor;
  button.attributedTitle=[[NSAttributedString alloc]initWithString:button.title attributes:@{
   NSForegroundColorAttributeName:color,NSFontAttributeName:[NSFont systemFontOfSize:14 weight:selected?NSFontWeightSemibold:NSFontWeightRegular]}];
  [button setAccessibilitySelected:selected];
 }
 self.setupAlert.contentTintColor=next==TVPermissions?NSColor.whiteColor:NSColor.systemOrangeColor;
 if(next==TVPermissions)[self refreshPermissions];
 [self updateDisplay];
}
@end
