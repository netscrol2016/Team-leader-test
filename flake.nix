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
      installer = pkgs.fetchurl {
        url = "https://github.com/nix-community/nixos-images/releases/download/nixos-26.05/nixos-kexec-installer-noninteractive-x86_64-linux.tar.gz";
        sha256 = "6accdc47af6fe9e3c2f1b18035cdee87d58c87c05f130e2fe63134b4884216bc";
      };
      machine = site: name: nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit site; };
        modules = [
          disko.nixosModules.disko
          ./common.nix
          ./${name}.nix
          { networking.hostName = name; }
        ];
      };
      systems = site: nixpkgs.lib.genAttrs [ "gitlab" "backup" ] (machine site);
      targets = systems {};
      strictInstaller = pkgs.nixos-anywhere.overrideAttrs {
        postPatch = ''
          substituteInPlace src/nixos-anywhere.sh \
            --replace-fail 'UserKnownHostsFile=/dev/null' 'UserKnownHostsFile=$PAIR_KNOWN_HOSTS' \
            --replace-fail 'StrictHostKeyChecking=no' 'StrictHostKeyChecking=yes'
        '';
      };
    in {
      nixosConfigurations = targets // {
        controller = nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = { inherit targets installer; };
          modules = [ ./controller.nix ];
        };
      };
      lib.pair = site:
        let
          pair = systems site;
          files = name:
            let build = pair.${name}.config.system.build;
            in [
              { name = "${name}/system"; path = build.toplevel; }
              { name = "${name}/disko"; path = build.diskoScript; }
            ];
        in pkgs.linkFarm "pair-install" (files "backup" ++ files "gitlab" ++ [
          { name = "installer.tar.gz"; path = installer; }
          { name = "nixos-anywhere"; path = "${strictInstaller}/bin/nixos-anywhere"; }
        ]);
      devShells.${system} = {
        pair = pkgs.mkShellNoCC {
          packages = with pkgs; [ age openssh git curl jq ];
        };
        default = pkgs.mkShellNoCC {
          packages = with pkgs; [ age qemu cdrkit openssh git curl jq shellcheck ];
        };
      };
    };
}
