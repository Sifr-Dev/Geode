# Nix channel for Geode.
#
# Build:          nix-build packaging/nix
# In a shell:     nix-shell -p 'callPackage ./packaging/nix { }'
#
# The library is built from source by the upstream Maven reactor.
# maven.buildMavenPackage pins the resolved dependency closure with mvnHash, so
# the derivation itself builds offline; only the fixed-output dependency
# derivation touches the network.
{
  lib,
  fetchFromGitHub,
  jdk25,
  makeWrapper,
  maven,
}:

maven.buildMavenPackage (finalAttrs: {
  pname = "geode";
  version = "0.1.1";

  src = fetchFromGitHub {
    owner = "Sifr-Dev";
    repo = "Geode";
    tag = "v${finalAttrs.version}";
    hash = "sha256-G9Ub61s8/rvzsSQ9JSb90CRM9zskbvmt+MAqVB3AxSY=";
  };

  # Hash of the Maven dependency closure, resolved by nixpkgs' Maven 3.9
  # build helper. Refresh it after a dependency or Maven bump with
  #
  #   nix-build packaging/nix 2>&1 | grep 'got:'
  mvnHash = "sha256-aD2YbLIxvnM6hRRmG8bMHf9xc47OrCfwNI2y2SJCtQU=";

  mvnJdk = jdk25;
  mvnParameters = "-Dmaven.test.skip=true";

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/java/geode $out/bin
    install -m 0644 core/target/geode-${finalAttrs.version}.jar \
      $out/share/java/geode/geode-${finalAttrs.version}.jar
    ln -s geode-${finalAttrs.version}.jar $out/share/java/geode/geode.jar
    install -m 0644 LICENSE README.md $out/share/java/geode/

    makeWrapper ${jdk25}/bin/java $out/bin/geode \
      --add-flags "-jar $out/share/java/geode/geode.jar"

    runHook postInstall
  '';

  meta = {
    description = "Embedded, crash-recoverable ordered byte-key/value store for Java";
    homepage = "https://github.com/Sifr-Dev/Geode";
    license = lib.licenses.mit;
    mainProgram = "geode";
    platforms = lib.platforms.unix;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
})
