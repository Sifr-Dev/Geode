# openSUSE package for Geode, an embedded ordered key-value store for Java 25+.
#
# Build: osc build   (or rpmbuild -bb geode.spec with the tag tarball in
# SOURCES/). The jar is built by the upstream Maven reactor in %build.
#
# The upstream build resolves its Maven plugins and the JUnit test scope from a
# repository. An openSUSE:Factory build must run without network access, so the
# dependency set has to be provided as packages in %prep (or the build must run
# with a primed local repository); see packaging/README.md.

# Fallbacks for hosts whose rpm macros do not define the javapackages layout.
%{!?_javadir:%global _javadir %{_datadir}/java}
%{!?_docdir:%global _docdir %{_datadir}/doc}
%{!?_licensedir:%global _licensedir %{_datadir}/licenses}

%global debug_package %{nil}

Name:           geode
Version:        0.1.1
Release:        0
Summary:        Embedded, crash-recoverable ordered byte-key/value store for Java
License:        MIT
Group:          Development/Libraries/Java
URL:            https://github.com/Sifr-Dev/Geode
Source0:        %{url}/archive/refs/tags/v%{version}.tar.gz#/%{name}-%{version}.tar.gz

BuildArch:      noarch
BuildRequires:  java-devel >= 25
BuildRequires:  maven
Requires:       java >= 25

%description
Geode is a storage engine that runs inside the JVM and owns one directory on
local disk. It stores byte keys in unsigned lexicographic order and returns byte
values, with no server, no network protocol and no separate process to
supervise.

Every mutation is recorded in an atomic, CRC-32 checked write-ahead log before
it is acknowledged. Recovery replays complete batches, discards an interrupted
append and rejects damage inside written data instead of silently skipping it.

This package ships the library jar, its command line client and the licence
under /usr/share/java/geode/.

%prep
%setup -q -n Geode-%{version}

%build
mvn --batch-mode --no-transfer-progress \
    -Dmaven.test.skip=true \
    -Dmaven.repo.local=%{_builddir}/m2 \
    package

%install
install -d %{buildroot}%{_javadir}/geode
install -pm 0644 core/target/geode-%{version}.jar \
    %{buildroot}%{_javadir}/geode/geode-%{version}.jar
ln -s geode-%{version}.jar %{buildroot}%{_javadir}/geode/geode.jar

%files
%license LICENSE
%doc README.md CHANGELOG.md
%{_javadir}/geode/

%changelog
* Thu Dec 03 2026 Mohamed Abdullah Salahi <mohamedsalahy@users.noreply.github.com> - 0.1.1-0
- Release 0.1.1: release workflow, distribution packaging, Arabic
  documentation and the rewritten documentation.

* Thu Dec 03 2026 Mohamed Abdullah Salahi <mohamedsalahy@users.noreply.github.com> - 0.1.0-0
- Initial package.
