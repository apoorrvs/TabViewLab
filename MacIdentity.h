#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>

// Only a missing item permits creation. A locked or denied key must not rotate.
static SecKeyRef TVSigningKey(void) CF_RETURNS_RETAINED;
static SecKeyRef TVSigningKey(void){
 NSString *name=[NSBundle.mainBundle.bundleIdentifier stringByAppendingString:@".pairing.v1"];
 if(!name)return NULL;
 NSData *tag=[name dataUsingEncoding:NSUTF8StringEncoding];
 NSDictionary *query=@{(id)kSecClass:(id)kSecClassKey,
  (id)kSecAttrKeyType:(id)kSecAttrKeyTypeECSECPrimeRandom,
  (id)kSecAttrKeyClass:(id)kSecAttrKeyClassPrivate,
  (id)kSecAttrApplicationTag:tag,(id)kSecReturnRef:@YES};
 CFTypeRef found=NULL;
 OSStatus status=SecItemCopyMatching((__bridge CFDictionaryRef)query,&found);
 if(status==errSecSuccess)return (SecKeyRef)found;
 if(status!=errSecItemNotFound)return NULL;
 NSDictionary *attributes=@{(id)kSecAttrKeyType:(id)kSecAttrKeyTypeECSECPrimeRandom,
  (id)kSecAttrKeySizeInBits:@256,
  (id)kSecPrivateKeyAttrs:@{(id)kSecAttrIsPermanent:@YES,(id)kSecAttrIsExtractable:@NO,
   (id)kSecAttrApplicationTag:tag,(id)kSecAttrLabel:name}};
 return SecKeyCreateRandomKey((__bridge CFDictionaryRef)attributes,NULL);
}

static NSString *TVMacFingerprint(void){
 SecKeyRef key=TVSigningKey();
 if(!key)return nil;
 SecKeyRef pub=SecKeyCopyPublicKey(key);
 uint8_t random[32];
 BOOL ready=SecRandomCopyBytes(kSecRandomDefault,sizeof random,random)==errSecSuccess;
 NSData *nonce=ready?[NSData dataWithBytes:random length:sizeof random]:nil;
 SecKeyAlgorithm alg=kSecKeyAlgorithmECDSASignatureMessageX962SHA256;
 CFDataRef sig=nonce?SecKeyCreateSignature(key,alg,(__bridge CFDataRef)nonce,NULL):NULL;
 CFRelease(key);
 BOOL ok=pub&&sig&&SecKeyVerifySignature(pub,alg,(__bridge CFDataRef)nonce,sig,NULL);
 if(sig)CFRelease(sig);
 NSData *point=ok?CFBridgingRelease(SecKeyCopyExternalRepresentation(pub,NULL)):nil;
 if(pub)CFRelease(pub);
 if(point.length!=65)return nil;
 // P-256 SubjectPublicKeyInfo header followed by the uncompressed public point.
 // Matches the encoding used by Android PublicKey.getEncoded().
 const uint8_t prefix[]={0x30,0x59,0x30,0x13,0x06,0x07,0x2a,0x86,0x48,0xce,0x3d,0x02,0x01,
   0x06,0x08,0x2a,0x86,0x48,0xce,0x3d,0x03,0x01,0x07,0x03,0x42,0x00};
 NSMutableData *spki=[NSMutableData dataWithBytes:prefix length:sizeof prefix];
 [spki appendData:point];
 unsigned char digest[CC_SHA256_DIGEST_LENGTH];
 CC_SHA256(spki.bytes,(CC_LONG)spki.length,digest);
 NSMutableString *label=[NSMutableString string];
 for(int i=0;i<16;i++)[label appendFormat:@"%@%02X",i&&i%2==0?@" ":@"",digest[i]];
 return label;
}
