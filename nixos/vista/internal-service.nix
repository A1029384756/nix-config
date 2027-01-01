{ config, lib, ... }: let
	cfg = config.internal-service;
	inherit (lib)
		mapAttrs'
		mapAttrsToList
		mkOption
		nameValuePair
		types
		;
in {
	options.internal-service = mkOption {
		default = {};
		description = "services only reachable on tailnet";
		type = types.attrsOf ( types.submodule ({ name, ... }: {
			options = {
				host = mkOption { type = types.str; };
				port = mkOption { type = types.port; };
				ip   = mkOption { type = types.str; };
				target = mkOption {
					type = types.str;
					default = "localhost";
					description = "where caddy reverse-proxies to; set to a tailnet IP when the service runs on another machine";
				};
			};
		}));
	};

	config = {
		services.caddy.virtualHosts = mapAttrs' (_: s:
			nameValuePair s.host {
				extraConfig = ''
					bind ${s.ip}
					reverse_proxy ${s.target}:${toString s.port}
				'';
		}) cfg;
		services.headscale.settings.dns.extra_records = mapAttrsToList (_: s: {
			name = s.host;
			type = "A";
			value = s.ip;
		}) cfg;
	};
}
