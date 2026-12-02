{ inputs, ... }:
{
	imports = [ inputs.agenix.nixosModules.default ];
	age.identityPaths = [ "/var/lib/agenix/host.key" ];
}
