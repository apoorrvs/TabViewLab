#import "MacIdentity.h"
#import "WiFi.h"
#import <Network/Network.h>

@interface TVPair : NSObject
@property(nonatomic,strong) nw_connection_t conn;
@property(nonatomic,copy) void (^video)(TVWiFi *);
@property(nonatomic) int64_t bestRTT,offset;
@property(nonatomic) BOOL adaptive;
@property(nonatomic) NSUInteger frameWidth,frameHeight;
@property(nonatomic,weak) NSWindow *window;
@property(nonatomic,strong) NSAlert *alert;
@property(nonatomic,copy) void (^finish)(NSString *);
@property(nonatomic,strong) NSData *tablet;
@property(nonatomic,strong) NSData *pin;
@property(nonatomic,copy) NSString *code;
@property(nonatomic,weak) NSTextField *status;
@end
@implementation TVPair
-(void)end:(NSString *)message{
 if(!self.conn)return;
 nw_connection_cancel(self.conn);self.conn=nil;
 if(self.alert.window.sheetParent)[self.window endSheet:self.alert.window returnCode:NSModalResponseCancel];
 self.alert=nil;
 self.finish(message);
}
-(void)read:(uint32_t)count then:(void (^)(NSData *))block{
 nw_connection_receive(self.conn,count,count,^(dispatch_data_t data,nw_content_context_t ctx,bool done,nw_error_t error){
  if(!self.conn)return;
  if(!data||dispatch_data_get_size(data)!=count){[self end:@"Peer disconnected"];return;}
  block((NSData *)data);
 });
}
-(void)send:(NSData *)bytes then:(void (^)(void))block{
 dispatch_data_t buffer=dispatch_data_create(bytes.bytes,bytes.length,dispatch_get_main_queue(),^{(void)bytes;});
 nw_connection_send(self.conn,buffer,NW_CONNECTION_DEFAULT_MESSAGE_CONTEXT,true,^(nw_error_t error){
  if(!self.conn)return;
  if(error){[self end:@"Send failed"];return;}
  block();
 });
}
-(void)probe:(int)left{
 if(left==0){
  TVWiFi *link=[TVWiFi new];link.conn=self.conn;link.offset=self.offset;
  link.frameWidth=self.frameWidth;link.frameHeight=self.frameHeight;
  self.conn=nil;
  NSLog(@"TabView Wi-Fi minimum clock round trip %lld us",self.bestRTT);
  self.finish(@"Wi-Fi authenticated");
  self.video(link);
  return;
 }
 int64_t t=TVClockUS();
 [self send:[NSData dataWithBytes:"T" length:1] then:^{
  [self read:8 then:^(NSData *data){
   int64_t end=TVClockUS();
   uint64_t stamp;[data getBytes:&stamp length:8];
   int64_t remote=(int64_t)CFSwapInt64BigToHost(stamp);
   if(remote<0||remote>INT64_MAX/2){[self end:@"Bad clock sample"];return;}
   if(!self.bestRTT||end-t<self.bestRTT){
    self.bestRTT=end-t;self.offset=remote-(end+t)/2;
   }
   [self probe:left-1];
  }];
 }];
}
// Bonjour advertises protocol support only. Read actual dimensions over paired TLS.
-(void)requestSize{
 if(!self.adaptive){[self probe:10];return;}
 [self send:[NSData dataWithBytes:"U" length:1] then:^{
  [self read:8 then:^(NSData *data){
   uint32_t size[2];[data getBytes:size length:sizeof(size)];
   NSUInteger w=CFSwapInt32BigToHost(size[0]),h=CFSwapInt32BigToHost(size[1]);
   if(w<h||!TVValidSize(w,h)){[self end:@"Invalid display size"];return;}
   self.frameWidth=w;self.frameHeight=h;
   [self probe:10];
  }];
 }];
}
-(void)confirm{
 [self send:[NSData dataWithBytes:(self.video?"\5":"\2") length:1] then:^{
  [self read:1 then:^(NSData *ack){
   if(*(const uint8_t *)ack.bytes!=3){[self end:@"Verification failed"];return;}
   [NSUserDefaults.standardUserDefaults setObject:self.tablet forKey:@"tabletPin"];
   if(self.video){[self requestSize];return;}
   [self end:self.pin?@"Tablet verified":@"Tablet paired"];
  }];
 }];
}
-(void)approve{

 NSAlert *alert=[NSAlert new];self.alert=alert;
 alert.messageText=@"Pair with this tablet?";
 alert.informativeText=[@"Check every group on both screens.\n\n" stringByAppendingString:self.code];
 [alert addButtonWithTitle:@"Cancel"];[alert addButtonWithTitle:@"Codes match"];
 [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse choice){
  self.alert=nil;
  if(!self.conn)return;
  if(choice==NSAlertSecondButtonReturn)[self confirm];else [self end:@"Pairing cancelled"];
 }];
}
-(void)prove:(NSData *)nonce{
 if(!self.tablet){[self end:@"Missing tablet key"];return;}
 self.status.stringValue=@"Signing • check Keychain";
 NSData *tablet=self.tablet;
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
 SecKeyRef key=TVSigningKey();
 if(!key){dispatch_async(dispatch_get_main_queue(),^{[self end:@"Check Keychain access"];});return;}
 SecKeyRef pub=SecKeyCopyPublicKey(key);
 NSData *point=pub?CFBridgingRelease(SecKeyCopyExternalRepresentation(pub,NULL)):nil;
 if(pub)CFRelease(pub);
 if(point.length!=65){CFRelease(key);dispatch_async(dispatch_get_main_queue(),^{[self end:@"Invalid Mac key"];});return;}
 NSMutableData *spki=[NSMutableData dataWithBytes:TVP256Header length:sizeof TVP256Header];
 [spki appendData:point];
 NSMutableData *message=[[@"TabView/1/Mac" dataUsingEncoding:NSASCIIStringEncoding] mutableCopy];
 [message appendData:tablet];[message appendData:spki];[message appendData:nonce];
 NSData *sig=CFBridgingRelease(SecKeyCreateSignature(key,kSecKeyAlgorithmECDSASignatureMessageX962SHA256,(__bridge CFDataRef)message,NULL));
 CFRelease(key);
 dispatch_async(dispatch_get_main_queue(),^{
 if(!self.conn)return;
 self.status.stringValue=@"Waiting for tablet…";
 if(!sig.length||sig.length>72){[self end:@"Signing failed"];return;}
 uint8_t hash[32];CC_SHA256(message.bytes,(CC_LONG)message.length,hash);
 NSMutableString *code=[NSMutableString string];
 for(int i=0;i<12;i++)[code appendFormat:@"%@%02X",i&&i%2==0?@" ":@"",hash[i]];
 self.code=code;
 uint8_t length=(uint8_t)sig.length;
 [spki appendBytes:&length length:1];[spki appendData:sig];
 uint8_t known=self.pin?1:0;[spki appendBytes:&known length:1];
 [self send:spki then:^{
  [self read:1 then:^(NSData *reply){
   if(*(const uint8_t *)reply.bytes==4&&self.pin){[self confirm];return;}
   if(*(const uint8_t *)reply.bytes!=1){[self end:@"Verification failed"];return;}
   [self approve];
  }];
 }];
 });
 });
}
-(void)start:(nw_endpoint_t)endpoint{
 self.pin=[NSUserDefaults.standardUserDefaults dataForKey:@"tabletPin"];
 __weak TVPair *weak=self;
 nw_parameters_t params=nw_parameters_create_secure_tcp(^(nw_protocol_options_t options){
  sec_protocol_options_t tls=nw_tls_copy_sec_protocol_options(options);
  sec_protocol_options_set_min_tls_protocol_version(tls,tls_protocol_version_TLSv13);
  sec_protocol_options_set_verify_block(tls,^(sec_protocol_metadata_t metadata,sec_trust_t trust,sec_protocol_verify_complete_t complete){
   TVPair *pair=weak;
   SecTrustRef chain=sec_trust_copy_ref(trust);
   NSArray *certs=CFBridgingRelease(SecTrustCopyCertificateChain(chain));
   SecCertificateRef cert=(__bridge SecCertificateRef)certs.firstObject;
   SecKeyRef pub=cert?SecCertificateCopyKey(cert):NULL;
   CFRelease(chain);
   NSData *point=pub?CFBridgingRelease(SecKeyCopyExternalRepresentation(pub,NULL)):nil;
   if(pub)CFRelease(pub);
   if(!pair.conn||point.length!=65){complete(false);return;}
   NSMutableData *spki=[NSMutableData dataWithBytes:TVP256Header length:sizeof TVP256Header];
   [spki appendData:point];
   if(pair.pin&&![pair.pin isEqual:spki]){complete(false);[pair end:@"Tablet key changed"];return;}
   // First contact is provisional until the user compares both displays.
   pair.tablet=spki;complete(true);
  },dispatch_get_main_queue());
 },^(nw_protocol_options_t tcp){nw_tcp_options_set_no_delay(tcp,true);});
 self.conn=nw_connection_create(endpoint,params);
 nw_connection_set_queue(self.conn,dispatch_get_main_queue());
 nw_connection_set_state_changed_handler(self.conn,^(nw_connection_state_t state,nw_error_t error){
  TVPair *pair=weak;
  if(!pair.conn)return;
  if(state==nw_connection_state_failed)[pair end:@"Connection failed"];
  if(state==nw_connection_state_ready)[pair read:32 then:^(NSData *nonce){[pair prove:nonce];}];
 });
 nw_connection_start(self.conn);
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,120*NSEC_PER_SEC),dispatch_get_main_queue(),^{[weak end:@"Pairing timed out"];});
}
@end
