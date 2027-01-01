{ config, ... }: {
	internal-service.modelship = {
		host = "voice.minibubbles.cstring.dev";
		port = 8090;
		ip = config.vista.tailnetIp;
		target = "100.64.0.9";
	};
}