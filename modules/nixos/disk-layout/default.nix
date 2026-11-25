# The partition layout of a host whose whole system lives on one drive: an EFI
# system partition and btrfs subvolumes, without a swap partition.
{
  config,
  inputs,
  lib,
  ...
}:

let
  mountOptions = [
    "compress=zstd"
    "noatime"
  ];
in
{
  imports = [ inputs.disko.nixosModules.disko ];

  options.diskLayout.device = lib.mkOption {
    type = lib.types.str;
    example = "/dev/disk/by-id/nvme-WDC_WDS100T2B0C-00PXH0_21155T484612";
    description = "The drive to partition. Installing with disko erases all of it.";
  };

  config = {
    disko.devices.disk.main = {
      type = "disk";
      inherit (config.diskLayout) device;
      content = {
        type = "gpt";
        partitions = {
          ESP = {
            type = "EF00";
            # Room for many generations, each with its own kernel and an
            # initrd as large as the NVIDIA driver makes it.
            size = "2G";
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
              mountOptions = [ "umask=0077" ];
            };
          };
          root = {
            size = "100%";
            content = {
              type = "btrfs";
              # Separate subvolumes let /home be snapshotted without pulling in
              # the Nix store, which is rebuildable and not worth keeping.
              subvolumes = {
                "@root" = {
                  mountpoint = "/";
                  inherit mountOptions;
                };
                "@home" = {
                  mountpoint = "/home";
                  inherit mountOptions;
                };
                "@nix" = {
                  mountpoint = "/nix";
                  inherit mountOptions;
                };
                "@log" = {
                  mountpoint = "/var/log";
                  inherit mountOptions;
                };
              };
            };
          };
        };
      };
    };

    # Keep early-boot messages in the persistent journal.
    fileSystems."/var/log".neededForBoot = true;

    # Re-read every block monthly so silent corruption shows up in the journal.
    services.btrfs.autoScrub = {
      enable = true;
      fileSystems = [ "/" ];
    };
  };
}
