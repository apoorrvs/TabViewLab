// Draw the Dock and Finder sizes directly from the same 1024-unit artwork.
#import <Cocoa/Cocoa.h>

static NSColor *colour(unsigned rgb, CGFloat opacity){
 return [NSColor colorWithSRGBRed:(rgb>>16)/255.0 green:((rgb>>8)&255)/255.0
                            blue:(rgb&255)/255.0 alpha:opacity];
}

static NSBezierPath *panel(NSRect r,CGFloat radius){
 return [NSBezierPath bezierPathWithRoundedRect:r xRadius:radius yRadius:radius];
}

static void fill(NSBezierPath *shape, NSColor *c){
 [c setFill];[shape fill];
}

static void shade(NSBezierPath *shape, CGFloat blur, CGFloat drop, CGFloat strength){
 [NSGraphicsContext saveGraphicsState];
 NSShadow *shadow=[NSShadow new];
 shadow.shadowOffset=NSMakeSize(0,-drop);
 shadow.shadowColor=colour(0x000d39,strength);
 shadow.shadowBlurRadius=blur;
 [shadow set];
 fill(shape,colour(0x061445,1));
 [NSGraphicsContext restoreGraphicsState];
}

static void gradient(NSBezierPath *path,unsigned from,unsigned to, CGFloat angle){
 NSGradient *g=[[NSGradient alloc] initWithStartingColor:colour(from,1) endingColor:colour(to,1)];
 [g drawInBezierPath:path angle:angle];
}

static void glow(NSBezierPath *path, unsigned rgb, NSPoint centre, CGFloat alpha){
 NSGradient *g=[[NSGradient alloc] initWithStartingColor:colour(rgb,alpha) endingColor:colour(rgb,0)];
 [g drawInBezierPath:path relativeCenterPosition:centre];
}

// Continuous corners, inset 100 units from the icon canvas.
static NSBezierPath *tile(void){
 NSBezierPath *p=[NSBezierPath bezierPath];
 [p moveToPoint:NSMakePoint(512,100)];
 for(int i=0;i<4;i++){
  [p lineToPoint:NSMakePoint(624,100)];
  [p curveToPoint:NSMakePoint(924,400) controlPoint1:NSMakePoint(870,100) controlPoint2:NSMakePoint(924,154)];
  [p lineToPoint:NSMakePoint(924,512)];
  NSAffineTransform *t=[NSAffineTransform transform];
  [t translateXBy:0 yBy:1024];[t rotateByDegrees:-90];
  [p transformUsingAffineTransform:t];
 }
 [p closePath];return p;
}

static void silk(NSBezierPath *glass,NSRect r,BOOL aqua){
 [NSGraphicsContext saveGraphicsState];
 [glass addClip];
 gradient(glass,aqua?0x0059cd:0x3434ba,aqua?0x61fff3:0xe5bcff,75);
 NSAffineTransform *t=[NSAffineTransform transform];
 [t translateXBy:r.origin.x yBy:r.origin.y];
 [t scaleXBy:r.size.width/400. yBy:r.size.height/240.];[t concat];
 unsigned blues[]={0x38e9f8,0x009ae9,0x1857cd},violets[]={0xb36dff,0x7640f5,0x2f46e9};
 for(int i=0;i<3;i++){
  CGFloat h=200-55*i;
  NSBezierPath *p=[NSBezierPath bezierPath];
  [p moveToPoint:NSMakePoint(-5,h-25)];
  [p curveToPoint:NSMakePoint(410,h+24) controlPoint1:NSMakePoint(136,h+106) controlPoint2:NSMakePoint(235,h-185)];
  [p lineToPoint:NSMakePoint(410,-4)];[p lineToPoint:NSMakePoint(-5,-4)];[p closePath];
  gradient(p,aqua?blues[i]:violets[i],aqua?0x45fff0:0x719bff,25);
  [colour(0xffffff,.42) setStroke];p.lineWidth=2;[p stroke];
 }
 [NSGraphicsContext restoreGraphicsState];
}
static void drawIcon(int pixels){
 CGFloat s=pixels/1024.;
 NSBezierPath *base=tile();
 shade(base,16*s,7*s,.34);
 gradient(base,0x132b88,0x578fff,72);
 glow(base,0xb27bff,NSMakePoint(-.9,1),1);
 glow(base,0x00defd,NSMakePoint(.95,-.78),.9);
 [NSGraphicsContext saveGraphicsState];[base addClip];
 [colour(0xffffff,.5) setStroke];base.lineWidth=11;[base stroke];[NSGraphicsContext restoreGraphicsState];
 for(int i=0;i<2;i++){
  CGFloat rim=pixels<=40?55:36;
  NSRect f=i?NSMakeRect(378,246,458,336):NSMakeRect(188,415,512,363);
  NSBezierPath *shell=panel(f,80);
  shade(shell,36*s,20*s,.55);
  gradient(shell,i?0x95eaff:0xc7dfff,0xffffff,68);
  NSRect face=NSInsetRect(f,rim,rim);
  NSBezierPath *glass=panel(face,80-rim);
  silk(glass,face,i);
  [colour(0x110044,.23) setStroke];glass.lineWidth=4;[glass stroke];
  if(i&&pixels>=64)fill(panel(NSMakeRect(544,300,126,11),5.5),colour(0xffffff,.98));
 }
}

int main(int argc,char **argv){@autoreleasepool{
 if(argc!=2)return 1;
 for(int size=16;size<=512;size*=2){
  if(size==64)continue;
  for(int scale=1;scale<=2;scale++){@autoreleasepool{
   int pixels=size*scale;
   NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:pixels pixelsHigh:pixels
     bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
   [NSGraphicsContext saveGraphicsState];
   NSGraphicsContext.currentContext=[NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
   CGContextScaleCTM(NSGraphicsContext.currentContext.CGContext,pixels/1024.,pixels/1024.);
   drawIcon(pixels);
   [NSGraphicsContext restoreGraphicsState];
   NSString *path=[NSString stringWithFormat:@"%s/icon_%dx%d%@.png",argv[1],size,size,scale==2?@"@2x":@""];
   if(![[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:path atomically:YES])return 1;
  }}
 }
 return 0;
}}
