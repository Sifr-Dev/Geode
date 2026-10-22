# Packaging

Geode is a single, dependency-free jar plus a command line client. Every
channel here installs the same payload: the versioned jar, a `geode.jar`
symlink and the licence under `/usr/share/java/geode/`. The AUR is deliberately
not part of this tree.

Current version: **0.1.1**, tag `v0.1.1`
(<https://github.com/Sifr-Dev/Geode/releases/tag/v0.1.1>).

## Channels

| Channel  | Path                                    | Output                                     | State on this host |
| -------- | --------------------------------------- | ------------------------------------------ | ------------------ |
| Debian   | `packaging/debian/`                     | `geode_0.1.1-1_all.deb`                    | built, inspected, extracted, CLI smoke-tested |
| Fedora   | `packaging/fedora/geode.spec`           | `geode-0.1.1-1.noarch.rpm`                 | built, `rpm -qpl`/`-qpi` inspected, extracted, CLI smoke-tested |
| openSUSE | `packaging/opensuse/geode.spec`         | `geode-0.1.1-0.noarch.rpm`                 | built, inspected, extracted, CLI smoke-tested |
| Gentoo   | `packaging/gentoo/geode-0.1.1.ebuild`   | jar, built from the tag tarball with `javac` | recipe and Manifest verified by hand, not by `emerge` |
| Nix      | `packaging/nix/default.nix`             | `/nix/store/…-geode-0.1.1`                 | built with `maven.buildMavenPackage`, jar and CLI smoke-tested |

Installed layout:

```
/usr/share/java/geode/geode-0.1.1.jar
/usr/share/java/geode/geode.jar -> geode-0.1.1.jar
/usr/share/java/geode/LICENSE
/usr/share/java/geode/README.md
```

RPMs additionally install `README.md`, `CHANGELOG.md` under
`/usr/share/doc/geode-0.1.1/` and the licence under
`/usr/share/licenses/geode-0.1.1/` (the rpm default for `%doc`/`%license`).
The Nix package adds a `bin/geode` wrapper around `java -jar`.

The jar targets Java 25. There are no runtime dependencies beyond a JRE 25+.

## Rebuild

### Debian

```sh
packaging/debian/build-deb.sh          # writes dist/geode_0.1.1-1_all.deb
dpkg-deb -c dist/geode_0.1.1-1_all.deb
dpkg-deb -I dist/geode_0.1.1-1_all.deb
```

The script builds `core/target/geode-0.1.1.jar` with Maven when it is missing,
stages the tree, and lets `dpkg-gencontrol` fill in `Version`, `Architecture`
and `Installed-Size` from `packaging/debian/control` and
`packaging/debian/changelog`.

`packaging/debian/rules` is the debhelper equivalent for a tree that has
`debian/` at the top level. It is not used by the script.

### Fedora

```sh
curl -L -o ~/rpmbuild/SOURCES/geode-0.1.1.tar.gz \
  https://github.com/Sifr-Dev/Geode/archive/refs/tags/v0.1.1.tar.gz
cp packaging/fedora/geode.spec ~/rpmbuild/SPECS/
rpmbuild -bb ~/rpmbuild/SPECS/geode.spec
rpm -qpl ~/rpmbuild/RPMS/noarch/geode-0.1.1-1.noarch.rpm
```

### openSUSE

```sh
# same tarball, then
rpmbuild -bb packaging/opensuse/geode.spec
osc build            # once the spec is in an OBS package
```

### Gentoo

```sh
# in a local overlay:
mkdir -p dev-java/geode
cp packaging/gentoo/geode-0.1.1.ebuild packaging/gentoo/Manifest dev-java/geode/
ebuild dev-java/geode/geode-0.1.1.ebuild manifest
emerge dev-java/geode
```

The ebuild compiles `core/src/main/java` directly with `javac --release 25`
instead of running the Maven reactor, so `emerge` needs no network. The
`Manifest` pins the GitHub tag tarball.

### Nix

```sh
nix-build packaging/nix
nix-shell -p 'callPackage ./packaging/nix { }'
```

`mvnHash` pins the Maven dependency closure. Refresh it after a dependency or
Maven bump:

```sh
nix-build packaging/nix 2>&1 | grep 'got:'
```

## Verified, and what is not

Verified on this host (Arch Linux, JDK 27, Maven 3.10, rpm 6.0.1, dpkg 1.23.11):

- Debian: `dpkg-deb -c` and `dpkg-deb -I` show the expected tree and control
  fields (`geode 0.1.1-1`, `all`, MIT, `/usr/share/java/geode/`). The package
  was extracted and `java -jar …/geode-0.1.1.jar` and the `geode.jar` symlink
  both answered a `put`/`get`.
- Fedora and openSUSE: both specs built a real noarch rpm from the `v0.1.1` tag
  tarball. `rpm -qpl` lists the jar, symlink, docs and licence; the packages
  were unpacked with `rpm2cpio` and both jars ran a `put`/`get`.
- Gentoo: the ebuild's exact compile and jar commands were run against the
  `v0.1.1` tag tarball and produced a working jar with the CLI `Main-Class`;
  the `Manifest` BLAKE2B/SHA512/size were recomputed from that tarball and
  match.
- Nix: the expression evaluated and built against nixpkgs `nixos-unstable`
  with `maven.buildMavenPackage`; the output contains the jar, the symlink,
  the licence and the README, and the jar ran a `put`/`get`.

Not verified here, and why:

- `dpkg-buildpackage`/debhelper: debhelper is not installed on this host, so
  only the script path was exercised. `packaging/debian/rules` mirrors it and
  is the file to use once `debian/` lives at the repository root.
- Distro-clean RPM builds: `rpmbuild` ran with `--nodeps` because Arch has no
  `java-25-openjdk-devel` or `maven` rpm to satisfy `BuildRequires`. Both
  specs point out that a Koji/OBS build needs the Maven plugin and test
  dependencies available as packages, or a primed local repository.
- `emerge` itself: Portage is not installed on this host, so the ebuild was
  verified by executing its commands, not by a real merge.
- Nix on the system store: `/nix` is root-owned and `nix-daemon` is inactive,
  so the build used a rootless local store (`--store`), which is why the
  generated `bin/geode` wrapper points at `/nix/store` paths that only resolve
  in a normal multi-user installation.
- `dpkg -i` and `rpm -i` registration: the payloads were extracted, not
  installed into the host package database.

## Release notes

- `v0.1.0` predates the rename to Geode and its tarball contains the earlier
  `Strata` sources. Do not point packaging at it; `v0.1.1` is the first tag
  whose tarball matches this tree.
- When the version changes, update in one commit: the `Version:` fields and
  changelog entries here, the ebuild filename and `Manifest`, and the `src`
  and `mvnHash` hashes in `packaging/nix/default.nix`.
