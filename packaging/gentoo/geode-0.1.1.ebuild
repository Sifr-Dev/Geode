# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

# The library has no runtime dependencies: the jar is the only artefact and it
# needs nothing beyond the JDK it was compiled against. Because of that the
# ebuild compiles core/src/main/java directly instead of running the Maven
# reactor, which keeps `emerge` network-free and reproducible.

inherit java-pkg-2

DESCRIPTION="Embedded, crash-recoverable ordered byte-key/value store for Java"
HOMEPAGE="https://github.com/Sifr-Dev/Geode"
SRC_URI="https://github.com/Sifr-Dev/Geode/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"

LICENSE="MIT"
SLOT="0"
KEYWORDS="~amd64"
IUSE=""

DEPEND=">=virtual/jdk-25"
RDEPEND=">=virtual/jre-25"

S="${WORKDIR}/Geode-${PV}"

src_compile() {
	local classes="${WORKDIR}/classes"

	mkdir -p "${classes}" || die
	find core/src/main/java -name '*.java' >"${WORKDIR}/sources" || die
	javac --release 25 -encoding UTF-8 -d "${classes}" @"${WORKDIR}/sources" || die

	jar --create --file "${WORKDIR}/${P}.jar" \
		--main-class dev.sifr.geode.cli.Main \
		-C "${classes}" . || die
}

src_install() {
	insinto "/usr/share/java/${PN}"
	doins "${WORKDIR}/${P}.jar"
	dosym "${P}.jar" "/usr/share/java/${PN}/${PN}.jar"

	insinto "/usr/share/licenses/${PN}"
	doins LICENSE

	dodoc README.md CHANGELOG.md
}
