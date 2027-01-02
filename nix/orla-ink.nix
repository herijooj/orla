{
  stdenv,
  pkg-config,
  glib,
  writepad,
}:
stdenv.mkDerivation {
  pname = "orla-ink";
  version = "0.1.0";
  src = ../backend/orla-ink;
  passthru.sample = "${writepad.src}/Linux/writepadreco/sample_strokes.csv";
  nativeBuildInputs = [pkg-config];
  buildInputs = [glib writepad];
  buildPhase = ''
    $CXX -std=c++17 -Wall -Wextra -I${writepad}/include/writepad \
      -DDICT_DIR='"${writepad}/share/writepad"' main.cpp -o orla-ink \
      -lwritepad $(pkg-config --cflags --libs glib-2.0)
  '';
  doCheck = true;
  checkPhase = ''
    $CXX -std=c++17 test.cpp -o test-utf8 $(pkg-config --cflags --libs glib-2.0)
    ./test-utf8
    # First handwritten line from the pinned upstream Linux example.
    head -n 376 ${writepad.src}/Linux/writepadreco/sample_strokes.csv > line.csv
    ./orla-ink en-US < line.csv | grep -i 'this.*pen'
    ./orla-ink en-US 20 < line.csv > /dev/null
    ./orla-ink en-US 100 < line.csv > /dev/null
    ./orla-ink pt-BR < line.csv > pt.txt
    ./orla-ink < line.csv | cmp - pt.txt
    if ./orla-ink pt-PT < line.csv; then exit 1; fi
    for height in 19 101 2.5 50x +50 ""; do
      if ./orla-ink en-US "$height" < line.csv > /dev/null 2>&1; then exit 1; fi
    done
    if echo 'invalid' | ./orla-ink; then exit 1; fi
    if ./orla-ink < /dev/null; then exit 1; fi
  '';
  installPhase = ''
    install -Dm755 orla-ink "$out/bin/orla-ink"
  '';
}
