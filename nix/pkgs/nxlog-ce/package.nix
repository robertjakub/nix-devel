{
  lib,
  stdenv,
  fetchFromGitLab,
  autoreconfHook,
  perl,
  bison,
  flex,
  pkg-config,
  apr,
  pcre2,
  openssl,
  expat,
  zlib,
  libdbi,
  libcap,
  libiconv,
  systemdLibs,
  xcc,
}:
let
  # Perl with XML::Simple, used by src/utils/codegen.pl.
  codegenPerl = perl.withPackages (p: [ p.XMLSimple ]);
in
stdenv.mkDerivation (finalAttrs: {
  pname = "nxlog-ce";
  version = "3.2.2329";

  src = fetchFromGitLab {
    owner = "nxlog-public";
    repo = "nxlog-ce";
    rev = "be7eb77aa98ee8c6871dc1646da978aea337b5e6";
    hash = "sha256-qoPpVxpSDUlzqpg2AzHWG5UMDaXU1JdNpX8Y4GWRi5o=";
  };

  # Upstream sources use the PCRE1 API. pcre2-fixes.patch adds pcre-compat/pcre.h,
  # a shim mapping the PCRE1 calls onto PCRE2, and switches the compiled-pattern
  # byte-copies to refcounted pcre2 copies. build-fixes.patch carries the
  # build-system changes needed for the link to succeed.
  patches = [
    ./pcre2-fixes.patch
    ./build-fixes.patch
  ];

  # Newer clang defaults to C23, where true/false are keywords and clash with
  # the upstream "enum boolean { false, true }" in src/common/types.h.
  env.NIX_CFLAGS_COMPILE = "-std=gnu17";

  nativeBuildInputs = [
    autoreconfHook
    pkg-config
    bison # provides yacc for src/common/expr-grammar.y
    flex
    xcc # generates src/modules/processor/pattern/patterndb_parser.c from .xcc
  ];

  # codegen.pl needs XML::Simple. Its Makefile rule runs it with "-", so a
  # failure is silently ignored and the .c file is never produced.
  # codegen.pl uses "#!/usr/bin/perl", which does not exist in the sandbox.
  postPatch = ''
    patchShebangs src/utils/codegen.pl
    substituteInPlace src/utils/codegen.pl --replace-fail "#!/usr/bin/perl" "#!${codegenPerl}/bin/perl"
  '';

  # macros.m4 (AC_C_ADD_FLAG, AC_ENABLE_FEATURE) is only loaded by aclocal when
  # it is named acinclude.m4 or passed with -I; autoreconfHook does neither.
  preAutoreconf = ''
    cp macros.m4 acinclude.m4
  '';

  # configure.in calls "$PCRECONFIG --libs", which pcre2-config does not accept
  # (it has --libs8). Wrap it so the PCRE1-style call keeps working.
  # The shim header lives in pcre-compat/ inside the source tree.
  preConfigure = ''
    cat > "$TMPDIR/pcre-config" <<EOF
    #!/bin/sh
    if [ "\$1" = "--libs" ]; then
      exec ${pcre2.dev}/bin/pcre2-config --libs8
    fi
    exec ${pcre2.dev}/bin/pcre2-config "\$@"
    EOF
    chmod +x "$TMPDIR/pcre-config"
    export PCRECONFIG="$TMPDIR/pcre-config"
    export CPPFLAGS="-I$PWD/pcre-compat ''${CPPFLAGS:-}"
  '';

  buildInputs = [
    apr
    pcre2
    openssl
    expat
    zlib
    libdbi
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    libcap
    systemdLibs
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    libiconv
  ];

  # libtool writes a .la text file next to every module. The loader needs only
  # the .so, and dlopen fails on the .la files, so drop them.
  postFixup = ''
    find $out/libexec/nxlog -name '*.la' -delete
  '';

  # The upstream tree ships its own configure.in and VERSION; regenerate via autoreconf.
  configureFlags = [
    "--sysconfdir=/etc"
    "--localstatedir=/var"
  ];

  meta = {
    description = "NXLog Community Edition: multi-platform log collector";
    homepage = "https://nxlog.co/products/nxlog-community-edition";
    changelog = "https://gitlab.com/nxlog-public/nxlog-ce/-/blob/master/ChangeLog.txt";
    license = {
      fullName = "NXLOG Public License v1.0";
      url = "https://gitlab.com/nxlog-public/nxlog-ce/-/blob/master/LICENSE";
      free = true;
    };
    platforms = lib.platforms.unix;
    mainProgram = "nxlog";
  };
})
