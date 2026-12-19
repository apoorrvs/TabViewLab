package local.tabview.a9;

import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import java.io.IOException;
import java.security.*;
import java.security.spec.ECGenParameterSpec;
import java.util.Locale;

final class TabletIdentity {
 private static final String ALIAS="tabview.pairing.tls.v2";

 // Only create a key when the user asks. Never silently replace an unusable key.
 static synchronized KeyStore.PrivateKeyEntry entry() throws GeneralSecurityException, IOException {
  KeyStore store=KeyStore.getInstance("AndroidKeyStore");
  store.load(null);
  if(!store.containsAlias(ALIAS)){
   KeyPairGenerator gen=KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC,"AndroidKeyStore");
   gen.initialize(new KeyGenParameterSpec.Builder(ALIAS,KeyProperties.PURPOSE_SIGN)
    .setAlgorithmParameterSpec(new ECGenParameterSpec("secp256r1"))
    .setDigests(KeyProperties.DIGEST_SHA256,KeyProperties.DIGEST_NONE).build());
   gen.generateKeyPair();
  }
  KeyStore.Entry entry=store.getEntry(ALIAS,null);
  if(!(entry instanceof KeyStore.PrivateKeyEntry))throw new KeyStoreException("Missing tablet key");
  return (KeyStore.PrivateKeyEntry)entry;
 }
 static String verifiedFingerprint() throws GeneralSecurityException, IOException {
  KeyStore.PrivateKeyEntry pair=entry();
  PublicKey pub=pair.getCertificate().getPublicKey();
  // Local possession check only. No network messages or remote signing requests.
  byte[] nonce=new byte[32];
  new SecureRandom().nextBytes(nonce);
  Signature signer=Signature.getInstance("SHA256withECDSA");
  signer.initSign(pair.getPrivateKey());
  signer.update(nonce);
  byte[] signature=signer.sign();
  if(!PeerProof.verify(pub.getEncoded(),nonce,signature))throw new SignatureException("Tablet key check failed");
  byte[] hash=MessageDigest.getInstance("SHA-256").digest(pub.getEncoded());
  StringBuilder label=new StringBuilder();
  for(int i=0;i<16;i++){
   if(i>0&&i%2==0)label.append(' ');
   label.append(String.format(Locale.ROOT,"%02X",hash[i]&255));
  }
  return label.toString();
 }
}
