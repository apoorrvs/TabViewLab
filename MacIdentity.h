#pragma once
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>

static const uint8_t TVP256Header[]={0x30,0x59,0x30,0x13,0x06,0x07,0x2a,0x86,0x48,0xce,0x3d,0x02,0x01,
   0x06,0x08,0x2a,0x86,0x48,0xce,0x3d,0x03,0x01,0x07,0x03,0x42,0x00};

// A valid proof does not establish trust in the supplied key.
static BOOL TVVerifyPeer(NSData *trustedSPKI, NSData *message, NSData *proof){
 if(trustedSPKI.length!=sizeof TVP256Header+65||!message||!proof.length||proof.length>72)return NO;
 if(memcmp(trustedSPKI.bytes,TVP256Header,sizeof TVP256Header))return NO;
 NSData *point=[trustedSPKI subdataWithRange:NSMakeRange(sizeof TVP256Header,65)];
 if(((const uint8_t *)point.bytes)[0]!=4)return NO;
 NSDictionary *attrs=@{(id)kSecAttrKeyType:(id)kSecAttrKeyTypeECSECPrimeRandom,
  (id)kSecAttrKeyClass:(id)kSecAttrKeyClassPublic,(id)kSecAttrKeySizeInBits:@256};
 SecKeyRef pub=SecKeyCreateWithData((__bridge CFDataRef)point,(__bridge CFDictionaryRef)attrs,NULL);
 if(!pub)return NO;
 BOOL ok=SecKeyVerifySignature(pub,kSecKeyAlgorithmECDSASignatureMessageX962SHA256,
  (__bridge CFDataRef)message,(__bridge CFDataRef)proof,NULL);
 CFRelease(pub);
 return ok;
}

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
 NSData *proof=CFBridgingRelease(sig);

 NSData *point=pub&&proof?CFBridgingRelease(SecKeyCopyExternalRepresentation(pub,NULL)):nil;
 if(pub)CFRelease(pub);
 if(point.length!=65)return nil;
 // P-256 SubjectPublicKeyInfo header followed by the uncompressed public point.
 // Matches the encoding used by Android PublicKey.getEncoded().
 NSMutableData *spki=[NSMutableData dataWithBytes:TVP256Header length:sizeof TVP256Header];
 [spki appendData:point];
 if(!TVVerifyPeer(spki,nonce,proof))return nil;
 unsigned char digest[CC_SHA256_DIGEST_LENGTH];
 CC_SHA256(spki.bytes,(CC_LONG)spki.length,digest);
 NSMutableString *label=[NSMutableString string];
 for(int i=0;i<16;i++)[label appendFormat:@"%@%02X",i&&i%2==0?@" ":@"",digest[i]];
 return label;
}
