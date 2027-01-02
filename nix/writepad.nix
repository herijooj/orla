{
  lib,
  stdenv,
  fetchFromGitHub,
}:

stdenv.mkDerivation {
  pname = "writepad";
  version = "unstable-2022-05-01";

  src = fetchFromGitHub {
    owner = "phatware";
    repo = "WritePad-Handwriting-Recognition-Engine";
    rev = "d6cd5b032d679e739e427a6d03d03a6219b0dcaf";
    hash = "sha256-meIsfFR291LTEcxuCGJd98Y8Mq5gw6LsScdPt1LkFJY=";
  };

  strictDeps = true;
  enableParallelBuilding = true;

  postPatch = ''
    substituteInPlace Linux/makefile --replace-fail '@ar -r' '@$(AR) -r'
  '';

  preBuild = ''
    # Upstream's parallel build does not order the directory targets.
    mkdir -p Linux/{Release,Lib}
    makeFlagsArray+=("CPP=$CXX" "AR=$AR")
  '';
  makeFlags = [
    "-C"
    "Linux"
  ];

  installPhase = ''
    runHook preInstall
    install -Dm644 Linux/Lib/libWritePadLib.a "$out/lib/libwritepad.a"
    install -Dm644 -t "$out/include/writepad" Linux/include/*.h
    install -Dm644 -t "$out/share/writepad" Dictionaries/{Brazilian,English}.dct
    runHook postInstall
  '';

  meta = {
    description = "WritePad handwriting recognition engine static library";
    homepage = "https://github.com/phatware/WritePad-Handwriting-Recognition-Engine";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
  };
}
