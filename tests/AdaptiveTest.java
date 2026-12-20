package local.tabview.a9;

import java.util.Arrays;
import java.util.function.BiPredicate;

/** Run on the JVM with android.jar. No Android methods or actual codecs required. */
public final class AdaptiveTest {
 private static final BiPredicate<Integer,Integer> ANY=(w,h)->true;
 private static void check(boolean ok,String message){
  if(!ok)throw new AssertionError(message);
 }
 private static void expect(int w,int h,BiPredicate<Integer,Integer> codec,int... expected){
  int[] result=Adaptive.fit(w,h,(x,y)->{
   check(Adaptive.valid(x,y)&&x<=w&&y<=h,"Invalid candidate "+x+"x"+y);
   return codec.test(x,y);
  });
  check(expected.length==0?result==null:Arrays.equals(result,expected),
    w+"x"+h+" expected "+Arrays.toString(expected)+", got "+Arrays.toString(result));
 }
 public static void main(String[] args){
  check(Adaptive.valid(1340,800)&&Adaptive.valid(640,1072),"Legacy A9 modes");
  check(Adaptive.valid(240,240)&&Adaptive.valid(4096,2160)&&Adaptive.valid(2160,4096),"Inclusive limits");
  check(!Adaptive.valid(238,600)&&!Adaptive.valid(600,238),"Minimum dimension");
  check(!Adaptive.valid(1339,800)&&!Adaptive.valid(800,1339),"Odd dimensions");
  check(!Adaptive.valid(4098,240)&&!Adaptive.valid(240,4098),"Maximum dimension");
  check(!Adaptive.valid(4096,2162)&&!Adaptive.valid(2162,4096),"Pixel budget");
  check(!Adaptive.valid(Integer.MAX_VALUE-1,2160)&&!Adaptive.valid(800,Integer.MIN_VALUE),"Overflow");

  expect(1340,800,ANY,1340,800);
  expect(800,1340,ANY,800,1340);
  expect(2048,1536,ANY,2048,1536);
  expect(1341,801,ANY,1340,800);
  expect(4096,4096,ANY,2974,2974);
  expect(8192,4320,ANY,4096,2160);
  expect(4320,8192,ANY,2160,4096);
  expect(0,0,ANY);
  expect(3000,239,ANY);
  expect(1280,720,(w,h)->false);

  // Some hardware limits coded height differently from width.
  BiPredicate<Integer,Integer> asymmetric=(w,h)->w<=1920&&h<=1080;
  expect(2560,1440,asymmetric,1920,1080);
  expect(1440,2560,asymmetric,608,1080);
  expect(1920,1080,(w,h)->w%16==0&&h%16==0,1904,1072);
  expect(3840,2160,(w,h)->w*h<=1280*720,1280,720);
  System.out.println("Adaptive sizing and validation passed.");
 }
}
