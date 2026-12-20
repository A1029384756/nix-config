let
  key = f: builtins.replaceStrings [ "\n" ] [ "" ] (builtins.readFile f);

	haydengray  = key ../keys/agenix.pub;
	vista       = key ../keys/vista.pub;
	vista-vps   = key ../keys/vista-vps.pub;
	minibubbles = key ../keys/minibubbles.pub;

	shared-keys      = vista-keys ++ vista-vps-keys ++ minibubbles-keys;
	vista-keys       = [ haydengray vista ];
	vista-vps-keys   = [ haydengray vista-vps ];
	minibubbles-keys = [ haydengray minibubbles ];
in
{
	# shared
	"tailscale.age".publicKeys = shared-keys;
	# vista
  "nextcloud_admin.age".publicKeys = vista-keys;
  "nextcloud_whiteboard.age".publicKeys = vista-keys;
	"onlyoffice.age".publicKeys = vista-keys;
  "vaultwarden.age".publicKeys = vista-keys;
  "pocket-id.age".publicKeys = vista-keys;
  "headscale.age".publicKeys = vista-keys;
	"headscale-dns.age".publicKeys = vista-keys;
	"restic-repo.age".publicKeys = vista-keys;
	"restic-password.age".publicKeys = vista-keys;
	"restic-env.age".publicKeys = vista-keys;
	"caddy.age".publicKeys = vista-keys;
	"valheim.age".publicKeys = vista-keys;
	"searxng.age".publicKeys = vista-keys;
	"forgejo-mail.age".publicKeys = vista-keys;
	"forgejo-runner-vista.age".publicKeys = vista-keys;
	# vista-vps
  "wedding_site.age".publicKeys = vista-vps-keys;
	"mullvad-exit.age".publicKeys = vista-vps-keys;
	# minibubbles
	"forgejo-runner-minibubbles.age".publicKeys = minibubbles-keys;
}
