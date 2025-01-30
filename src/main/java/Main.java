// Geode prototype entry point (the storage engine).
public class Main {
    public static void main(String[] args) {
        if (args.length > 0 && args[0].equals("--version")) {
            System.out.println("Geode 0.1.0-proto");
        } else {
            System.out.println("Geode: prototype ready");
        }
    }
}
