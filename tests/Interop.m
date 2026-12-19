#import <Foundation/Foundation.h>
#import "MacIdentity.h"

int main(int argc,char **argv){@autoreleasepool{
 if(argc==1){
  NSDictionary *opts=@{(id)kSecAttrKeyType:(id)kSecAttrKeyTypeECSECPrimeRandom,(id)kSecAttrKeySizeInBits:@256};
  SecKeyRef key=SecKeyCreateRandomKey((__bridge CFDictionaryRef)opts,NULL);
  assert(key);
  SecKeyRef pub=SecKeyCopyPublicKey(key);
  NSMutableData *spki=[NSMutableData dataWithBytes:TVP256Header length:sizeof TVP256Header];
  [spki appendData:CFBridgingRelease(SecKeyCopyExternalRepresentation(pub,NULL))];
  NSMutableData *nonce=[NSMutableData dataWithLength:32];
  assert(SecRandomCopyBytes(kSecRandomDefault,32,nonce.mutableBytes)==0);
  NSData *sig=CFBridgingRelease(SecKeyCreateSignature(key,kSecKeyAlgorithmECDSASignatureMessageX962SHA256,(__bridge CFDataRef)nonce,NULL));
  CFRelease(pub);CFRelease(key);
  assert([spki writeToFile:@"mac.pub" atomically:YES]);
  assert([nonce writeToFile:@"nonce" atomically:YES]);
  assert([sig writeToFile:@"mac.sig" atomically:YES]);
 }else{
  NSData *java=[NSData dataWithContentsOfFile:@"java.pub"];
  NSData *sig=[NSData dataWithContentsOfFile:@"java.sig"];
  NSMutableData *data=[NSMutableData dataWithContentsOfFile:@"nonce"];
  assert(TVVerifyPeer(java,data,sig));
  assert(!TVVerifyPeer([NSData dataWithContentsOfFile:@"mac.pub"],data,sig));
  ((uint8_t *)data.mutableBytes)[0]^=1;
  assert(!TVVerifyPeer(java,data,sig));
 }
 return 0;
}}
