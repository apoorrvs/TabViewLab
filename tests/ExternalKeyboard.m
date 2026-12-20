#import <Foundation/Foundation.h>
#import "../ExternalKeyboard.h"
int main(void){@autoreleasepool{
 assert(keyboardTransport(@"USB",@NO));
 assert(keyboardTransport(@"Bluetooth",nil));
 assert(keyboardTransport(@"Bluetooth Low Energy",@NO));
 assert(!keyboardTransport(@"USB",@YES));
 assert(!keyboardTransport(@"SPI",@YES));
 assert(!keyboardTransport(@"Virtual",nil));
 NSLog(@"External keyboard present: %d",externalKeyboardPresent());
}}
