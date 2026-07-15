{
  lib,
  # go.mod requires Go >= 1.25.3; pin rather than track the nixpkgs default.
  buildGo126Module,
  stdenv,
  version,
  src,
}:

buildGo126Module {
  pname = "krakend";
  inherit version;

  src = lib.cleanSource src;

  vendorHash = "sha256-JF6w/T9BiZjhXpsd0diYqsMbUvh0g9O53ons/iOxiO0=";

  subPackages = [ "cmd/krakend-ce" ];

  ldflags = [
    "-s"
    "-w"
    "-X github.com/luraproject/lura/v2/core.KrakendVersion=${version}"
    "-X github.com/luraproject/lura/v2/core.GlibcVersion=nix-${stdenv.hostPlatform.system}"
  ];

  # The `tests` package spins up a full gateway with network/plugins and is not a
  # hermetic unit-test suite; skip it during the sandboxed build.
  doCheck = false;

  # buildGoModule names the binary after the last path element of the subPackage
  # (krakend-ce); rename to the conventional `krakend`.
  postInstall = ''
    mv $out/bin/krakend-ce $out/bin/krakend
  '';

  meta = {
    description = "High performance, open source API Gateway";
    longDescription = ''
      KrakenD-CE is the community distribution of the KrakenD API Gateway:
      a stateless, high-performance gateway that aggregates, filters,
      transforms and secures your APIs.

      Documentation: https://www.krakend.io/docs/overview/
    '';
    homepage = "https://www.krakend.io";
    downloadPage = "https://www.krakend.io/docs/overview/";
    license = lib.licenses.asl20;
    mainProgram = "krakend";
    platforms = lib.platforms.unix;
  };
}
