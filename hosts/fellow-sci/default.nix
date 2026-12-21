{
  imports = [
    ../../darwin/profiles/workstation.nix
    ../../darwin/modules/development.nix
    ../../darwin/modules/comin.nix
  ];

  system.stateVersion = 5;
  users.users.sciyoshi.uid = 501;

  services.comin.hostname = "fellow-sci";

  # Colima openshell's shared VM address.
  homelab.development.colimaAddress = "192.168.64.3";
}
