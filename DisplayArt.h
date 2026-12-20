#pragma once
#import <Cocoa/Cocoa.h>

// Artwork is drawn in points so it stays sharp at different backing scales.
@interface TVDisplayArt : NSView
@property(nonatomic) BOOL portrait,connected,wireless;
@end

@implementation TVDisplayArt
-(BOOL)isFlipped{return NO;}
-(void)setPortrait:(BOOL)value{if(_portrait!=value){_portrait=value;self.needsDisplay=YES;}}
-(void)setWireless:(BOOL)value{if(_wireless!=value){_wireless=value;self.needsDisplay=YES;}}
-(void)setConnected:(BOOL)value{if(_connected!=value){_connected=value;self.needsDisplay=YES;}}

static NSColor *TVInk(unsigned rgb){
 return [NSColor colorWithSRGBRed:(rgb>>16)/255.0 green:((rgb>>8)&255)/255.0 blue:(rgb&255)/255.0 alpha:1];
}
static NSBezierPath *TVRound(NSRect rect,CGFloat radius){
 return [NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius];
}
static void TVShade(NSBezierPath *path,CGFloat angle,NSArray<NSColor *> *colors){
 [[[NSGradient alloc]initWithColors:colors] drawInBezierPath:path angle:angle];
}
static void TVFill(NSBezierPath *path,unsigned rgb){
 [TVInk(rgb) setFill];[path fill];
}
static void TVGround(CGFloat centre,CGFloat width,BOOL dark){
 [NSGraphicsContext saveGraphicsState];
 NSAffineTransform *t=[NSAffineTransform transform];
 [t translateXBy:centre yBy:20];[t scaleXBy:width/2 yBy:11];[t concat];
 NSGradient *shadow=[[NSGradient alloc]initWithStartingColor:[NSColor.blackColor colorWithAlphaComponent:dark?.7:.28]
                                              endingColor:NSColor.clearColor];
 [shadow drawFromCenter:NSZeroPoint radius:0 toCenter:NSZeroPoint radius:1 options:0];
 [NSGraphicsContext restoreGraphicsState];
}

// Each folded ribbon has a bright leading edge and a deeper trailing edge.
static void TVWallpaper(NSRect screen,CGFloat radius,BOOL aqua){
 [NSGraphicsContext saveGraphicsState];
 [TVRound(screen,radius) addClip];
 NSAffineTransform *t=[NSAffineTransform transform];
 [t translateXBy:screen.origin.x yBy:screen.origin.y];
 if(screen.size.height>screen.size.width){
  [t translateXBy:screen.size.width yBy:0];[t rotateByDegrees:90];
  [t scaleXBy:screen.size.height/180 yBy:screen.size.width/110];
 }else [t scaleXBy:screen.size.width/180 yBy:screen.size.height/110];
 [t concat];
 TVShade([NSBezierPath bezierPathWithRect:NSMakeRect(0,0,180,110)],20,
  aqua?@[TVInk(0x0861ca),TVInk(0x15e1ee),TVInk(0xb6ffeb)]:
       @[TVInk(0x2c1dc9),TVInk(0x7579ff),TVInk(0xffabdd)]);
 // Adjacent cubic segments share a tangent at the centre of each crest.
 static const struct {CGFloat y[7],angle;unsigned violet[4],blue[4];} layers[]={
  {{114,128,40,82,124,103,78},68,{0x2615cb,0x5a2ce9,0x9253fe,0xf3b9ff},{0x0140b9,0x0073e3,0x009ec2,0x50fff0}},
  {{84,119,25,77,129,48,69},128,{0x271597,0x6031fb,0x8e5aff,0xef9fed},{0x042998,0x0463c7,0x039ec8,0x60ffff}},
  {{74,99,33,60,87,26,98},58,{0x2434d3,0x3515b6,0x6c24db,0xff91ce},{0x012a74,0x004cbb,0x0875bc,0x3eeacc}},
  {{44,97,7,54,101,18,60},100,{0x100c66,0x2920be,0x5058ff,0xc0d9ff},{0x012386,0x0067be,0x06d5d6,0xb5fff0}},
  {{21,99,-13,46,105,4,49},24,{0x508bff,0x0e4ff3,0x2825cb,0x8255fe},{0x91ffef,0x13c4ec,0x0054c0,0x078fff}},
  {{16,71,-28,31,90,0,49},61,{0x080f76,0x002db8,0x2494ff,0xc2fdff},{0x042270,0x0067bf,0x2be9ea,0xafffea}},
  {{-10,59,-38,20,78,-9,36},120,{0x0435af,0x043feb,0x2d83ff,0x7bdaff},{0x0147ba,0x0174cd,0x12c6f7,0x51fbe2}}
 };
 for(NSUInteger i=0;i<sizeof(layers)/sizeof(*layers);i++){
  const CGFloat *y=layers[i].y;
  const unsigned *c=aqua?layers[i].blue:layers[i].violet;
  NSBezierPath *p=[NSBezierPath bezierPath];
  [p moveToPoint:NSMakePoint(-2,y[0])];
  [p curveToPoint:NSMakePoint(94,y[3]) controlPoint1:NSMakePoint(46,y[1]) controlPoint2:NSMakePoint(66,y[2])];
  [p curveToPoint:NSMakePoint(182,y[6]) controlPoint1:NSMakePoint(122,y[4]) controlPoint2:NSMakePoint(148,y[5])];
  [p lineToPoint:NSMakePoint(182,-12)];[p lineToPoint:NSMakePoint(-2,-12)];[p closePath];
  TVShade(p,layers[i].angle,@[TVInk(c[0]),TVInk(c[1]),TVInk(c[2]),TVInk(c[3])]);
 }
 [NSGraphicsContext restoreGraphicsState];
}

static void TVLaptop(BOOL dark){
 TVGround(122,244,dark);
 TVShade(TVRound(NSMakeRect(29,25,186,119),8),8,@[TVInk(0x79818e),TVInk(0xeceff6),TVInk(0x858892)]);
 TVFill(TVRound(NSMakeRect(30,26,184,117),7),0x101117);
 TVWallpaper(NSMakeRect(33,31,178,109),4,NO);
 TVFill(TVRound(NSMakeRect(111,136,22,6),2),0x101117);
 TVFill([NSBezierPath bezierPathWithOvalInRect:NSMakeRect(121,137,2,2)],0x313341);
 NSBezierPath *base=TVRound(NSMakeRect(13,20,218,8),7);
 TVShade(base,90,@[TVInk(0x424852),TVInk(0x848993),TVInk(0xe3e6eb)]);
 TVShade(TVRound(NSMakeRect(13,24,218,4),1),0,
  @[TVInk(0x9da3ad),TVInk(0xd8dce4),TVInk(0xe4e7ef),TVInk(0xc2c9d3),TVInk(0x969ba6)]);
 TVShade(TVRound(NSMakeRect(102,25.5,40,2.5),1.2),90,@[TVInk(0xa2a8b3),TVInk(0x565e69)]);
}
static void TVTablet(CGFloat w,CGFloat h,BOOL dark){
 NSRect frame=NSMakeRect(294,20,w,h);
 TVGround(NSMidX(frame),w+28,dark);
 TVShade(TVRound(frame,10),60,@[TVInk(0x505562),TVInk(0xe2e5ee),TVInk(0x808796)]);
 TVFill(TVRound(NSInsetRect(frame,1,1),9),0x11131b);
 TVWallpaper(NSInsetRect(frame,6,6),5,YES);
 TVFill([NSBezierPath bezierPathWithOvalInRect:NSMakeRect(NSMidX(frame)-1,NSMaxY(frame)-4,2,2)],0x343c51);
}
-(void)drawRect:(NSRect)dirty{
 NSRect b=self.bounds;
 CGFloat scale=MIN(b.size.width/450,b.size.height/164);
 if(scale<=0)return;
 BOOL dark=[[self.effectiveAppearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua,NSAppearanceNameDarkAqua]] isEqual:NSAppearanceNameDarkAqua];
 [NSGraphicsContext saveGraphicsState];
 NSAffineTransform *t=[NSAffineTransform transform];
 CGFloat w=self.portrait?84:143,h=self.portrait?134:96;
 [t translateXBy:NSMidX(b)-(307+w)*scale/2 yBy:NSMidY(b)-82*scale];
 [t scaleBy:scale];[t concat];
 TVLaptop(dark);
 TVTablet(w,h,dark);
 NSColor *ink=self.connected?NSColor.systemGreenColor:NSColor.secondaryLabelColor;
 [ink setStroke];
 NSBezierPath *line=[NSBezierPath bezierPath];
 [line moveToPoint:NSMakePoint(222,76)];[line lineToPoint:NSMakePoint(239,76)];
 [line moveToPoint:NSMakePoint(270,76)];[line lineToPoint:NSMakePoint(287,76)];
 line.lineWidth=1.5;line.lineCapStyle=NSLineCapStyleRound;
 if(!self.connected)[line setLineDash:(CGFloat[]){1,4} count:2 phase:0];
 [line stroke];
 NSImage *icon=[NSImage imageWithSystemSymbolName:self.wireless?@"wifi":@"cable.connector.horizontal" accessibilityDescription:nil];
 if(!icon)icon=[NSImage imageWithSystemSymbolName:@"link" accessibilityDescription:nil];
 icon=[icon imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPaletteColors:@[ink]]];
 CGFloat factor=MIN(23/icon.size.width,18/icon.size.height);
 NSSize size=NSMakeSize(icon.size.width*factor,icon.size.height*factor);
 [icon drawInRect:NSMakeRect(254.5-size.width/2,76-size.height/2,size.width,size.height)];
 [NSGraphicsContext restoreGraphicsState];
}
@end
