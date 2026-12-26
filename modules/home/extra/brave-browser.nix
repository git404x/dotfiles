{ pkgs, ... }:

{
  programs.brave-browser = {
    enable = true;
    package = pkgs.brave-origin;
    extensions = [
      { id = "cjpalhdlnbpafiamejdnhcphjbkeiagm"; } # uBlock Origin
      { id = "nngceckbapebfimnlniiiahkandclblb"; } # Bitwarden
    ];
    commandLineArgs = [
      "--enable-features=WaylandWindowDecorations"
      "--enable-wayland-ime"
      "--gtk-version=4"
      "--disable-search-engine-collection"
      "--disable-sync"
      "--no-pings"
      "--disable-features=WebRtcAllowInputVolumeAdjustment,AutofillAddressEnabled,AutofillCreditCardEnabled"
      "--no-default-browser-check"
    ];
  };
}
