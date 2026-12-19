#pragma once
#import <Cocoa/Cocoa.h>

// Owned by one USB session. Call on the main thread.
@interface TVDrag : NSObject {
    CGPoint _lastPoint;
    CGEventRef _releaseEvent;
}
@property (nonatomic, readonly) BOOL dragging;
- (void)handle:(uint32_t)action point:(CGPoint)point;
- (void)cancel;
@end

@implementation TVDrag
- (BOOL)dragging { return _releaseEvent != NULL; }

- (void)cancel {
    if (!_releaseEvent) return;
    CGEventSetLocation(_releaseEvent, _lastPoint);
    CGEventPost(kCGHIDEventTap, _releaseEvent);
    CFRelease(_releaseEvent);
    _releaseEvent = NULL;
}

- (void)handle:(uint32_t)action point:(CGPoint)point {
    if (action == 5) {
        [self cancel];
        // Reserve the button-up event before posting down, even on disconnect.
        CGEventRef down = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseDown, point, kCGMouseButtonLeft);
        if (!down) return;
        _releaseEvent = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseUp, point, kCGMouseButtonLeft);
        if (_releaseEvent) {
            _lastPoint = point;
            CGEventPost(kCGHIDEventTap, down);
        }
        CFRelease(down);
    } else if (action == 6 && self.dragging) {
        CGEventRef drag = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseDragged, point, kCGMouseButtonLeft);
        if (!drag) { [self cancel]; return; }
        _lastPoint = point;
        CGEventPost(kCGHIDEventTap, drag);
        CFRelease(drag);
    } else if (action == 7 && self.dragging) {
        _lastPoint = point;
        [self cancel];
    }
}

- (void)dealloc { [self cancel]; }
@end
