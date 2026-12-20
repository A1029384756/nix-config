{ config, lib, pkgs, ... }:
let
	exits = {
		# north america
		"us-nyc-wg-501" = "new-york";
		"us-lax-wg-002" = "los-angeles";
		"us-chi-wg-101" = "chicago";
		"us-mia-wg-001" = "miami";
		"ca-tor-wg-001" = "toronto";
		# south america
		"br-sao-wg-201" = "sao-paulo";
		# europe
		"gb-lon-wg-001" = "london";
		"de-fra-wg-001" = "frankfurt";
		"nl-ams-wg-004" = "amsterdam";
		"fr-par-wg-001" = "paris";
		"ch-zrh-wg-001" = "zurich";
		"se-sto-wg-001" = "stockholm";
		# asia-pacific
		"jp-tyo-wg-002" = "tokyo";
		"sg-sin-wg-001" = "singapore";
		"au-syd-wg-001" = "sydney";
	};

	servers = lib.importJSON ./mullvad-servers.json;
	serverNames = lib.attrNames servers;

	wgAddress4 = "10.64.151.65/32";
	wgAddress6 = "fc00:bbbb:bbbb:bb01::1:9740/128";
	mullvadDns = "10.64.0.1";
	loginServer = "https://headscale.cstring.dev";
	table = "200";

	resolvConf = pkgs.writeText "mullvad-exit-resolv.conf" ''
		nameserver ${mullvadDns}
	'';

	ip = "${pkgs.iproute2}/bin/ip";
	ts = config.services.tailscale.package;

	mkExit = name: label:
		let
			server = servers.${name} or (throw "unknown Mullvad server '${name}'");
			short = builtins.replaceStrings [ "-wg-" ] [ "-" ] name;
			ns = "mv-${short}";
			veth = "vm-${short}";
			wgTmp = "mw-${short}";

			idx = lib.lists.findFirstIndex (n: n == name) null serverNames;
			base = idx * 4;
			octets = "10.200.${toString (base / 256)}";
			hostIp = "${octets}.${toString (lib.mod base 256 + 1)}";
			nsIp = "${octets}.${toString (lib.mod base 256 + 2)}";

			sockDir = "/run/tailscale-mullvad/${short}";
			sock = "${sockDir}/tailscaled.sock";
			netUnit = "mullvad-netns-${short}";
			tsUnit = "tailscaled-mullvad-${short}";
			upUnit = "tailscaled-mullvad-${short}-up";
		in {
			"${netUnit}" = {
				description = "Network namespace and Mullvad tunnel for exit ${name}";
				wantedBy = [ "multi-user.target" ];
				after = [ "network-online.target" ];
				wants = [ "network-online.target" ];
				path = [ pkgs.iproute2 pkgs.wireguard-tools pkgs.procps ];
				serviceConfig = {
					Type = "oneshot";
					RemainAfterExit = true;
				};
				script = ''
					set -eu
					ip netns del ${ns} 2>/dev/null || true
					ip link del ${veth} 2>/dev/null || true
					ip link del ${wgTmp} 2>/dev/null || true

					ip netns add ${ns}
					ip -n ${ns} link set lo up
					ip netns exec ${ns} sysctl -qw \
						net.ipv4.ip_forward=1 \
						net.ipv6.conf.all.forwarding=1 \
						net.ipv4.conf.all.rp_filter=2

					ip link add ${veth} type veth peer name veth0 netns ${ns}
					ip addr add ${hostIp}/30 dev ${veth}
					ip link set ${veth} up
					ip -n ${ns} addr add ${nsIp}/30 dev veth0
					ip -n ${ns} link set veth0 up
					ip -n ${ns} route add default via ${hostIp}

					ip link add ${wgTmp} type wireguard
					wg set ${wgTmp} \
						private-key ${config.age.secrets.mullvad-exit.path} \
						peer ${server.publicKey} \
						endpoint ${server.endpoint} \
						allowed-ips 0.0.0.0/0,::/0 \
						persistent-keepalive 25
					ip link set ${wgTmp} netns ${ns}
					ip -n ${ns} link set ${wgTmp} name wg0
					ip -n ${ns} addr add ${wgAddress4} dev wg0
					ip -n ${ns} addr add ${wgAddress6} dev wg0
					ip -n ${ns} link set wg0 mtu 1420 up

					ip -n ${ns} route add ${mullvadDns}/32 dev wg0

					ip -n ${ns} -4 route add default dev wg0 table ${table}
					ip -n ${ns} -6 route add default dev wg0 table ${table}
					for v in -4 -6; do
						ip -n ${ns} $v rule add priority 5300 iif tailscale0 lookup ${table}
						ip -n ${ns} $v rule add priority 5301 iif tailscale0 blackhole
					done
				'';
				preStop = ''
					ip netns del ${ns} || true
					ip link del ${veth} 2>/dev/null || true
				'';
			};

			"${tsUnit}" = {
				description = "Tailscale exit node via Mullvad ${name}";
				wantedBy = [ "multi-user.target" ];
				bindsTo = [ "${netUnit}.service" ];
				after = [ "${netUnit}.service" ];
				restartTriggers = [ server.publicKey server.endpoint ];
				path = [ pkgs.iproute2 pkgs.iptables pkgs.procps pkgs.getent pkgs.kmod ];
				serviceConfig = {
					NetworkNamespacePath = "/run/netns/${ns}";
					BindReadOnlyPaths = [ "${resolvConf}:/etc/resolv.conf" ];
					StateDirectory = "tailscale-mullvad/${short}";
					RuntimeDirectory = "tailscale-mullvad/${short}";
					CacheDirectory = "tailscale-mullvad/${short}";
					Environment = [ "TS_NO_LOGS_NO_SUPPORT=true" ];
					ExecStart = lib.escapeShellArgs [
						"${ts}/bin/tailscaled"
						"--statedir=/var/lib/tailscale-mullvad/${short}"
						"--socket=${sock}"
						"--tun=tailscale0"
						"--port=41641"
					];
					ExecStopPost = "${ts}/bin/tailscaled --cleanup --statedir=/var/lib/tailscale-mullvad/${short} --socket=${sock}";
					Restart = "on-failure";
					RestartSec = 5;
				};
			};

			"${upUnit}" = {
				description = "Log in Tailscale exit node mullvad-${name}";
				wantedBy = [ "${tsUnit}.service" ];
				bindsTo = [ "${tsUnit}.service" ];
				after = [ "${tsUnit}.service" ];
				path = [ ts pkgs.jq ];
				unitConfig.StartLimitIntervalSec = 0;
				serviceConfig = {
					Type = "oneshot";
					RemainAfterExit = true;
					Restart = "on-failure";
					RestartSec = 30;
				};
				script = ''
					set -u
					t() { tailscale --socket=${sock} "$@"; }
					for _ in $(seq 100); do [ -S ${sock} ] && break; sleep 0.1; done
					flags=(--hostname=mullvad-${label} --advertise-exit-node --accept-dns=false)
					for _ in $(seq 120); do
						state=$(t status --json --peers=false | jq -r .BackendState) || state=""
						case "$state" in
							NeedsLogin|NeedsMachineAuth|Stopped)
								t up --reset --login-server=${loginServer} \
									--auth-key="$(cat ${config.age.secrets.tailscale.path})" \
									--timeout=60s "''${flags[@]}" || exit 1
								;;
							Running)
								t set "''${flags[@]}"; exit $?
								;;
						esac
						sleep 1
					done
					exit 1
				'';
			};
		};
in {
	assertions = [{
		assertion = lib.allUnique (lib.attrValues exits);
		message = "two Mullvad exits in vista-vps tailscale.nix share a name";
	}];

	age.secrets.tailscale.file = ../../secrets/tailscale.age;
	age.secrets.mullvad-exit.file = ../../secrets/mullvad-exit.age;

	systemd.services = lib.mergeAttrsList (lib.mapAttrsToList mkExit exits);

	networking.nat = {
		enable = true;
		externalInterface = "eth0";
		internalIPs = [ "10.200.0.0/16" ];
	};

	services.tailscale = {
		enable = true;
		authKeyFile = config.age.secrets.tailscale.path;
		extraUpFlags = [ "--login-server=${loginServer}" ];
		extraSetFlags = [ "--advertise-exit-node=false" ];
	};
}
