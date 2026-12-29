{ config, pkgs, ... }:
let
	port = 8080;
	modelDir = "/mnt/data/models/qwen4-35b-a3b";
in {
	services.llama-cpp = {
		enable = true;
		package = pkgs.llama-cpp-vulkan;
		settings = {
			inherit port;
			model = "${modelDir}/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf";
			ctx-size = 131072;
			ubatch-size = 2048;
			spec-type = "draft-mtp";
			spec-draft-n-max = 2;
			temp = 1.0;
			top-p = 0.95;
			top-k = 20;
		};
	};

	internal_service.llama-cpp = {
		host = "llama.vista.cstring.dev";
		inherit port;
		ip = config.vista.tailnetIp;
	};
}
