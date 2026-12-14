import com.inkmory.PdfHeadwords;
import java.nio.file.*;
import java.util.*;
public class PdfHeadwordsCheck {
 public static void main(String[] args) throws Exception {
  Set<String> sample=PdfHeadwords.extract("ability n. A2    abandon v. B2    about prep., adv. A1    absolute adj. B2\na, an indefinite article A1\naccording to prep. A2\nbank (river) n. B1");
  for(String w:List.of("ability","abandon","about","absolute","a","an","according to","bank")) if(!sample.contains(w))throw new AssertionError(w+" missing: "+sample);
  Set<String> words=PdfHeadwords.extract(Files.readString(Path.of(args[0])));
  if(words.size()<2800)throw new AssertionError("Too few Oxford headwords: "+words.size());
  Files.write(Path.of("build/oxford-headwords.txt"),words);
  System.out.println("PASS: multi-column fixture and Oxford headwords: "+words.size());
 }
}
