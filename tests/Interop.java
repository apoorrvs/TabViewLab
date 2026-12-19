package local.tabview.a9;
import java.nio.file.*;
import java.security.*;
import java.security.spec.ECGenParameterSpec;

public class Interop {
 public static void main(String[] args)throws Exception{
  KeyPairGenerator gen=KeyPairGenerator.getInstance("EC");
  gen.initialize(new ECGenParameterSpec("secp256r1"));
  KeyPair pair=gen.generateKeyPair();
  byte[] key=pair.getPublic().getEncoded();
  byte[] mac=Files.readAllBytes(Paths.get("mac.pub"));
  byte[] data=Files.readAllBytes(Paths.get("nonce"));
  byte[] sig=Files.readAllBytes(Paths.get("mac.sig"));
  if(!PeerProof.verify(mac,data,sig)||PeerProof.verify(key,data,sig))throw new AssertionError();
  data[0]^=1;
  if(PeerProof.verify(mac,data,sig))throw new AssertionError();
  data[0]^=1;
  Signature signer=Signature.getInstance("SHA256withECDSA");
  signer.initSign(pair.getPrivate());signer.update(data);
  Files.write(Paths.get("java.pub"),key);
  Files.write(Paths.get("java.sig"),signer.sign());
 }
}
