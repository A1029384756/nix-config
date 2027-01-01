{ config, lib, pkgs, user, ... }:
let
	port = 8090;
	home = "/Users/${user}";

	modelsYaml = pkgs.writeText "modelship-models.yaml" (lib.generators.toYAML {} {
		models = [
			{
				name = "qwen";
				model = "lmstudio-community/Qwen3-4B-Instruct-2507-GGUF:*Q4_K_M.gguf";
				usecase = "generate";
				loader = "llama_server";
				num_cpus = 4;
				num_gpus = 1;
				llama_server_config = {
					threads = 4;
					n_ctx = 16384;
				};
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
	launchd.daemons.modelship = {
		environment.HOME = home;
		script = ''
			export PATH="$HOME/.local/bin:$PATH"

			if [ ! -x "$HOME/.local/bin/mship" ]; then
				${lib.getExe pkgs.uv} tool install mship
			fi
			if [ ! -f "$HOME/.modelship/env" ]; then
				mship bootstrap --metal
			fi

			exec mship start --config ${modelsYaml} --openai-api-port ${toString port}
		'';
		serviceConfig = {
			UserName = user;
			RunAtLoad = true;
			KeepAlive.SuccessfulExit = false;
			StandardOutPath = "${home}/Library/Logs/modelship.log";
			StandardErrorPath = "${home}/Library/Logs/modelship.err.log";
		};
	};
}