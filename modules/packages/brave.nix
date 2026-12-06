{ ... }: let
  chromeExtensionClientURL = "https://clients2.google.com/service/update2/crx";

  darkReaderID = "eimadpbcbfnmbkopoojfekhnkhdbieeh";
  jsonViewerID = "ondecobpcidaehknoegeapmclapnkgcl";
  laceWalletID = "gafhhkghbfjjkeiendhlofajokpaflmk";
  protonPassID = "ghmbeldphafepmbegfdlkpapadhbakde";
in {
  # A managed policy is system-wide (Linux Brave reads only /etc/brave/...), so these
  # force-installed extensions apply to EVERY user incl. contracts. Accepted: Brave profiles
  # are per-user, so e.g. the Lace wallet on a contract is an empty wallet, not a leak of
  # personal keys/funds (see docs/AUDIT.md L7).
  environment = {
    etc."brave/policies/managed/policies.json".text = builtins.toJSON {
      BraveRewardsDisabled = true;
      BraveTalkDisabled = true;
      # Always continue the last session on startup. Makes Brave reopen its own
      # windows + tabs when the sway session restore relaunches it once (see
      # home/programs/sway-session.nix), with no crash-restore prompt.
      RestoreOnStartup = 1;
      ExtensionInstallForcelist = [
        "${darkReaderID};${chromeExtensionClientURL}"
        "${jsonViewerID};${chromeExtensionClientURL}"
        "${laceWalletID};${chromeExtensionClientURL}"
        "${protonPassID};${chromeExtensionClientURL}"
      ];
      ExtensionSettings = {
        "${darkReaderID}" = {
          installation_mode = "normal_installed";
          toolbar_pin = "force_pinned";
          update_url = chromeExtensionClientURL;
        };
        "${laceWalletID}" = {
          installation_mode = "normal_installed";
          toolbar_pin = "force_pinned";
          update_url = chromeExtensionClientURL;
        };
        "${protonPassID}" = {
          installation_mode = "normal_installed";
          toolbar_pin = "force_pinned";
          update_url = chromeExtensionClientURL;
        };
      };
    };
  };
}
