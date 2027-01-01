{ config, pkgs, ... }:
let
	port = 8000;
	backendPort = 8001;
	idleTimeout = "10min";
	modelDir = "/mnt/data/models/xe-serve";
	model = "/models/Qwen4-35B-A3B-exl3-3.65";
	ple = "/models/Qwen4-35B-A3B-PLE";
in {
	virtualisation.quadlet = let
		inherit (config.virtualisation.quadlet) volumes;
	in {
		containers.xe-serve = {
			autoStart = false;
			unitConfig.StopWhenUnneeded = true;
			containerConfig = {
				image = "ghcr.io/sergiiob/xe-serve:v0.20.1";
				devices = [ "/dev/dri" ];
				addGroups = [ (toString config.users.groups.render.gid) ];
				ulimits = [ "memlock=-1:-1" ];
				publishPorts = [ "127.0.0.1:${toString backendPort}:8000" ];
				volumes = [
					"${modelDir}:/models:ro"
					"${volumes.xeServeCache.ref}:/home/xe/.cache/xe-serve"
				];
				environments.XE_HC_G32 = "0";
				exec = [
					"serve"
					"--host" "0.0.0.0"
					"--port" "8000"
					"--served-model-name" "qwen4-35b-a3b"
					"--model" model
					"--ngram-table" "${ple}/ngram_lm4_row128.bin"
					"--mtp-weights" "${ple}/qwen4_mtp_1207_xebit4.safetensors"
					"--mtp-k" "2"
					"--moe-cache-slots" "auto"
					"--moe-host-gb" "14"
					"--moe-hot-profile" "/home/xe/.cache/xe-serve/qwen4.xeh1"
					"--kv-quant" "int8"
					"--max-seq" "131072"
					"--prefix-cache"
					"--vision-residency" "cpu"
				];
			};
			serviceConfig = {
				Restart = "on-failure";
				TimeoutStartSec = 900;
				ExecStartPost = pkgs.writeShellScript "xe-serve-wait-ready" ''
					until ${pkgs.curl}/bin/curl -sf -m 5 -o /dev/null http://127.0.0.1:${toString backendPort}/health; do
						kill -0 "$MAINPID" 2>/dev/null || exit 1
						sleep 1
					done
				'';
			};
		};
		volumes.xeServeCache = {};
	};

	systemd.sockets.xe-serve-proxy = {
		wantedBy = [ "sockets.target" ];
		listenStreams = [ "127.0.0.1:${toString port}" ];
	};
	systemd.services.xe-serve-proxy = {
		requires = [ "xe-serve.service" "xe-serve-proxy.socket" ];
		after = [ "xe-serve.service" "xe-serve-proxy.socket" ];
		serviceConfig = {
			ExecStart = "${config.systemd.package}/lib/systemd/systemd-socket-proxyd --exit-idle-time=${idleTimeout} 127.0.0.1:${toString backendPort}";
			DynamicUser = true;
		};
	};

	internal-service.xe-serve = {
		host = "xe.vista.cstring.dev";
		inherit port;
		ip = config.vista.tailnetIp;
	};
}
