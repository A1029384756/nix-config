{ config, inputs, user, pkgs, modulesPath, ... }:
{
	imports =
		[
			(modulesPath + "/profiles/qemu-guest.nix")
			inputs.agenix.nixosModules.default 
			./disko-config.nix
			./foundry.nix
			./caddy.nix
			./wedding_site.nix
		];

	nixpkgs.config.allowUnfree = true;
	nix = {
		settings = {
			experimental-features = [
				"nix-command"
				"flakes"
			];
			trusted-users = [ user ];
			substituters = [
				"https://cache.nixos.org"
				"https://nix-community.cachix.org"
			];
			trusted-public-keys = [
				"nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
			];
		};
		gc = {
			automatic = true;
			updates = "weekly";
			options = "--delete-older-than 14d";
		};
	};

	services.openssh = {
		enable = true;
		settings = {
			PasswordAuthentication = false;
			KbdInteractiveAuthentication = false;
			PermitRootLogin = "no";
		};
	};
	users.users.${user} = {
		isNormalUser = true;
		openssh.authorizedKeys.keys = [
			"ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIC/ZbPqfUBjnhwW859snOnvqmuvaVtfNq5kuSpn/zOmV haydengray@fedora"
		];
		openssh.authorizedKeys.keyFiles = [ ../../keys/vista-ssh.pub ];
		extraGroups = [ "wheel" ];
		initialHashedPassword = "$y$j9T$2DyEjQxPoIjTkt8zCoWl.0$3mHxH.fqkCgu53xa0vannyu4Cue3Q7xL4CrUhMxREKC"; # Password.123
		shell = pkgs.fish;
	};
	programs.fish.enable = true;

	system.stateVersion = "24.11";
	nixpkgs.hostPlatform = "x86_64-linux";
	hardware.enableRedistributableFirmware = true;
	time.timeZone = "UTC";

	networking.hostName = "vista-vps";
	networking.useDHCP = true;

	boot.kernelParams = [ "net.ifnames=0" ];
	boot.loader.grub = {
		efiSupport = true;
		efiInstallAsRemovable = true;
	};

	security.sudo = {
		enable = true;
		wheelNeedsPassword = false;
	};

	age.identityPaths = [ "/var/lib/agenix/host.key" ];
	age.secrets.tailscale.file = ../../secrets/tailscale.age;
	services = {
		fail2ban.enable = true;
		tailscale = {
			enable = true;
			authKeyFile = config.age.secrets.tailscale.path;
			extraUpFlags = [
				"--login-server=https://headscale.cstring.dev"
			];
		};
		rex.loginServer = {
			enable = true;
			accounts.${user}.principals = [ "tailscale:${user}@cstring.dev" ];
			tailscaleServe.enable = true;
		};
	};
}
