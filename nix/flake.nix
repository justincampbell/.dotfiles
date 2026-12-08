{
  description = "Global tools for the dotfiles";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs = { nixpkgs, ... }:
    let
      system = "aarch64-darwin";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      packages.${system}.default = pkgs.buildEnv {
        name = "dotfiles";
        paths = with pkgs; [
          go
          nix-direnv
          nodejs
        ];
      };
    };
}
