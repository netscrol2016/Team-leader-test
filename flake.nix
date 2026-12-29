{
  inputs = {
    nixpkgs.url = "tarball+https://codeload.github.com/NixOS/nixpkgs/tar.gz/505a3d0ea1cff0c36bfe65abd7497257969d9071";
    disko = {
      url = "tarball+https://codeload.github.com/nix-community/disko/tar.gz/a4a30114d91417e1cb2e211418eb8a952cbfd760";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, disko, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      machine = name: nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          disko.nixosModules.disko
          ./common.nix
          ./${name}.nix
          { networking.hostName = name; }
        ];
      };
      targets = nixpkgs.lib.genAttrs [ "gitlab" "backup" ] machine;
    in {
      nixosConfigurations = targets // {
        controller = nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = { inherit targets; };
          modules = [ ./controller.nix ];
        };
      };
      devShells.${system}.default = pkgs.mkShellNoCC {
        packages = with pkgs; [
          age qemu cdrkit openssh git curl jq shellcheck
        ];
      };
    };
}
