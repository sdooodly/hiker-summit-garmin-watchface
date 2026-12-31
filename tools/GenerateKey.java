import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.security.KeyPairGenerator;

/** Creates a Connect IQ developer key (RSA 4096, PKCS#8 DER). Never replaces an existing file. */
public class GenerateKey {
    public static void main(String[] args) throws Exception {
        KeyPairGenerator generator = KeyPairGenerator.getInstance("RSA");
        generator.initialize(4096);
        Files.write(Path.of(args[0]), generator.generateKeyPair().getPrivate().getEncoded(),
                StandardOpenOption.CREATE_NEW);
    }
}
