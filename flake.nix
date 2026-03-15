{
  description = "Amlogic S905X4 USB flash tool (ADNL) for VONTAR X5 Android TV box";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
  };

  outputs =
    { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; config.allowUnfree = true; };

      # Fetch flash tools from GitHub (the zip contains adnl binaries for S905X4)
      flash-tools-repo = pkgs.fetchFromGitHub {
        owner = "PowderLinux";
        repo = "Amlogic-Flash-Tools-Backup";
        rev = "5da7da827efed7e6a651fdfdddaeef0fe8e860fc";
        hash = "sha256-njJStWz7Hj4mfyw8SIK97DUzcaSDUYjJ5gCNvi6XgZU=";
      };

      # Extract the S905X4 zip from the repo
      flash-tools-src = pkgs.stdenv.mkDerivation {
        pname = "amlogic-flash-tools-src";
        version = "2022-03-09";
        src = flash-tools-repo;
        nativeBuildInputs = [ pkgs.unzip ];
        dontBuild = true;
        installPhase = ''
          unzip aml-flash-tool-s905x4.zip -d $out
        '';
      };

      amlogic-flash-tool = pkgs.stdenv.mkDerivation {
        pname = "amlogic-flash-tool";
        version = "1.2";

        src = flash-tools-src;
        sourceRoot = ".";

        nativeBuildInputs = [
          pkgs.autoPatchelfHook
          pkgs.makeWrapper
        ];

        buildInputs = [
          pkgs.systemd # libudev.so.1 (for adnl_burn_pkg)
          pkgs.glibc # libc, libdl, libpthread, libm
        ];

        dontBuild = true;
        dontStrip = true;

        installPhase = ''
          runHook preInstall

          local toolsDir
          toolsDir=$(find . -name "aml-flash-tool-master" -type d | head -1)

          # Create output directories
          mkdir -p $out/libexec/tools/adnl/usb_flow
          mkdir -p $out/libexec/tools/datas
          mkdir -p $out/share/scripts
          mkdir -p $out/bin

          # Copy adnl binary + bundled shared libraries
          cp $toolsDir/tools/adnl/adnl_burn_pkg $out/libexec/tools/adnl/
          cp $toolsDir/tools/adnl/usb_flow/*.so  $out/libexec/tools/adnl/usb_flow/
          chmod +x $out/libexec/tools/adnl/adnl_burn_pkg

          # Copy data files (needed by some flash operations)
          cp $toolsDir/tools/datas/*.bin  $out/libexec/tools/datas/ 2>/dev/null || true
          cp $toolsDir/tools/datas/*.dump $out/libexec/tools/datas/ 2>/dev/null || true

          # Copy and patch the wrapper script
          cp $toolsDir/adnl_flash_tool.sh $out/share/scripts/adnl_flash_tool.sh
          chmod +x $out/share/scripts/adnl_flash_tool.sh

          # Patch ADNL_TOOL path (script resolves relative to $0, broken after install)
          sed -i "s|ADNL_TOOL=\"\$(dirname \"\$(readlink -fm \"\$0\")\")/tools/adnl/adnl_burn_pkg\"|ADNL_TOOL=\"$out/libexec/tools/adnl/adnl_burn_pkg\"|" \
            $out/share/scripts/adnl_flash_tool.sh

          # Patch lsusb grep (Nix's lsusb omits punctuation: "Amlogic Inc" vs "Amlogic, Inc.")
          sed -i 's|grep -q "Amlogic, Inc."|grep -qi "Amlogic"|' \
            $out/share/scripts/adnl_flash_tool.sh

          # Create wrapper with required PATH
          makeWrapper $out/share/scripts/adnl_flash_tool.sh $out/bin/adnl-flash-tool \
            --set LUA_CPATH "$out/libexec/tools/adnl/usb_flow/?.so;;" \
            --prefix PATH : ${pkgs.lib.makeBinPath [
              pkgs.usbutils
              pkgs.coreutils
            ]}

          runHook postInstall
        '';

        preFixup = ''
          # Let autoPatchelf find bundled liblua53.so (needed by libaml_usb_flow.so, libaulextend.so)
          addAutoPatchelfSearchPath "$out/libexec/tools/adnl/usb_flow"
        '';

        meta = {
          description = "Amlogic ADNL USB flash tool for S905X4 SoC (VONTAR X5)";
          platforms = [ "x86_64-linux" ];
          license = pkgs.lib.licenses.unfree;
        };
      };

      udev-rules = pkgs.writeTextDir "lib/udev/rules.d/70-amlogic-usb.rules" ''
        # Amlogic USB burn mode (S905X4 / VONTAR X5)
        SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="1b8e", ATTR{idProduct}=="c003", MODE:="0666"
        SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="1b8e", ATTR{idProduct}=="c004", MODE:="0666"
      '';

      install-udev-rules-drv = pkgs.writeShellApplication {
        name = "install-udev-rules";
        runtimeInputs = [ pkgs.systemd ];
        text = ''
          echo "Installing Amlogic USB udev rules..."
          sudo cp "${udev-rules}/lib/udev/rules.d/70-amlogic-usb.rules" "/etc/udev/rules.d/70-amlogic-usb.rules"
          sudo udevadm control --reload-rules
          sudo udevadm trigger
          echo "Done! Amlogic USB devices (1b8e:c003, 1b8e:c004) now accessible without sudo."
        '';
      };

    in
    {
      packages.${system} = {
        default = amlogic-flash-tool;
        inherit udev-rules;
      };

      apps.${system} = {
        default = {
          type = "app";
          program = "${amlogic-flash-tool}/bin/adnl-flash-tool";
        };
        adnl-flash-tool = {
          type = "app";
          program = "${amlogic-flash-tool}/bin/adnl-flash-tool";
        };
        install-udev-rules = {
          type = "app";
          program = "${install-udev-rules-drv}/bin/install-udev-rules";
        };
      };
    };
}
