package local.tabview.a9;

import java.security.*;
import java.security.spec.X509EncodedKeySpec;

// Caller supplies an already trusted key. A signature alone cannot establish trust.
final class PeerProof {
 static boolean verify(byte[] trustedSpki, byte[] message, byte[] proof){
  if(trustedSpki==null||trustedSpki.length!=91||message==null||proof==null||proof.length>72)return false;
  // DER SubjectPublicKeyInfo prefix for an uncompressed P-256 point.
  byte[] prefix={0x30,0x59,0x30,0x13,0x06,0x07,0x2a,(byte)0x86,0x48,(byte)0xce,0x3d,0x02,0x01,
    0x06,0x08,0x2a,(byte)0x86,0x48,(byte)0xce,0x3d,0x03,0x01,0x07,0x03,0x42,0x00,0x04};
  for(int i=0;i<prefix.length;i++)if(trustedSpki[i]!=prefix[i])return false;
  try{
   PublicKey key=KeyFactory.getInstance("EC").generatePublic(new X509EncodedKeySpec(trustedSpki));
   Signature verifier=Signature.getInstance("SHA256withECDSA");
   verifier.initVerify(key);
   verifier.update(message);
   return verifier.verify(proof);
  }catch(GeneralSecurityException|IllegalArgumentException e){return false;}
 }
}
