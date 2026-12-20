{ config, pkgs, ... }:
let
	wgIf = "wg-mullvad";
	table = "200";

	addresses = [
		"10.64.151.65/32"
		"fc00:bbbb:bbbb:bb01::1:9740/128"
	];
	peer = {
		publicKey = "FMNXnFgDHNTrT9o49U8bb3Z8J90LZzVJPpRzKtJM9W8=";
		endpoint = "146.70.165.2:51820";
	};

	ip = "${pkgs.iproute2}/bin/ip";
in {
	age.secrets.tailscale.file = ../../secrets/tailscale.age;
	age.secrets.mullvad-exit.file = ../../secrets/mullvad-exit.age;

	networking.wireguard.interfaces.${wgIf} = {
		ips = addresses;
		privateKeyFile = config.age.secrets.mullvad-exit.path;
		allowedIPsAsRoutes = false;
		peers = [{
			inherit (peer) publicKey endpoint;
			allowedIPs = [ "0.0.0.0/0" "::/0" ];
			persistentKeepalive = 25;
		}];
		postSetup = ''
			${ip}    route replace default dev ${wgIf} table ${table}
			${ip} -6 route replace default dev ${wgIf} table ${table}
		'';
	};

	systemd.services.mullvad-exit-rules = {
		description = "Policy routing for the Mullvad exit node";
		wantedBy = [ "multi-user.target" ];
		after = [ "network.target" ];
		path = [ pkgs.iproute2 ];
		serviceConfig = {
			Type = "oneshot";
			RemainAfterExit = true;
		};
		script = ''
			for v in -4 -6; do
				ip $v rule del priority 5300 2>/dev/null || true
				ip $v rule del priority 5301 2>/dev/null || true
				ip $v rule add priority 5300 iif tailscale0 lookup ${table}
				ip $v rule add priority 5301 iif tailscale0 blackhole
			done
		'';
		preStop = ''
			for v in -4 -6; do
				ip $v rule del priority 5300 2>/dev/null || true
				ip $v rule del priority 5301 2>/dev/null || true
			done
		'';
	};

	services.tailscale = {
		enable = true;
		authKeyFile = config.age.secrets.tailscale.path;
		extraUpFlags = [ "--login-server=https://headscale.cstring.dev" ];
		useRoutingFeatures = "server";
		extraSetFlags = [ "--advertise-exit-node" ];
	};
}
