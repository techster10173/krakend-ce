# NixOS VM test: boot a machine with the module, start the service, and assert
# the gateway answers on its built-in health endpoint.
#
# Curried on the module so it can be imported without the flake's `self` in scope:
#   pkgs.testers.nixosTest (import ./nix/tests/krakend.nix self.nixosModules.default)
module:
{ lib, ... }:
{
  name = "krakend";

  nodes.machine =
    { pkgs, ... }:
    {
      imports = [ module ];

      environment.systemPackages = [ pkgs.curl ];

      services.krakend = {
        enable = true;
        openFirewall = true;
        port = 8080;
      };
    };

  testScript = ''
    machine.wait_for_unit("krakend.service")
    machine.wait_for_open_port(8080)

    # Built-in health endpoint must report status ok.
    machine.succeed("curl -sf http://localhost:8080/__health")
    machine.succeed(
        "curl -s http://localhost:8080/__health | grep -q '\"status\":\"ok\"'"
    )
  '';
}
