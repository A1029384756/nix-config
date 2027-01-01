{ config, lib, pkgs, ... }:
let
	port = 8090;
	modelDir = "/mnt/data/models/modelship";
	image = "ghcr.io/modelship-ai/modelship:latest-vulkan";
	modelsYaml = pkgs.writeText "modelship-models.yaml" (lib.generators.toYAML {} {
		models = [
			{
				name = "qwen";
				model = "lmstudio-community/Qwen3-4B-Instruct-2507-GGUF:*Q4_K_M.gguf";
				usecase = "generate";
				loader = "llama_server";
				num_cpus = 4;
				llama_server_config.threads = 4;
			}
			{
				name = "parakeet";
				model = "sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8";
				usecase = "transcription";
				loader = "sherpa_onnx";
				num_cpus = 2;
			}
			{
				name = "kokoro";
				model = "kokoro-en-v0_19";
				usecase = "tts";
				loader = "sherpa_onnx";
				num_cpus = 2;
			}
		];
		pipelines = [
			{
				name = "assistant";
				type = "realtime";
				realtime_config = {
					stt = "parakeet";
					llm = "qwen";
					tts = "kokoro";
					session_defaults.instructions = "You are a helpful voice assistant. Answer in one or two short sentences.";
				};
			}
		];
	});
in {
	virtualisation.quadlet.containers.modelship = {
		autoStart = true;
		containerConfig = {
			inherit image;
			devices = [ "/dev/dri" ];
			addGroups = [ (toString config.users.groups.render.gid) ];
			shmSize = "8g";
			publishPorts = [ "127.0.0.1:${toString port}:8000" ];
			volumes = [
				"${modelsYaml}:/models.yaml:ro"
				"${modelDir}:/data"
			];
			exec = [
				"start"
				"--config"
				"/models.yaml"
			];
		};
		serviceConfig = {
			Restart = "on-failure";
			TimeoutStartSec = 1800;
			ExecStartPre = pkgs.writeShellScript "modelship-init" ''
				install -d -m 0777 ${modelDir}
			'';
		};
	};

	internal-service.modelship = {
		host = "voice.vista.cstring.dev";
		inherit port;
		ip = config.vista.tailnetIp;
	};
}
