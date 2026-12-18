# Package choices and checksum follow Homebrew's gpg-suite-no-mail cask:
# https://github.com/Homebrew/homebrew-cask/blob/HEAD/Casks/g/gpg-suite-no-mail.rb
# The vendor's current releases.gpgtools.com host replaces the unavailable .org host.
cask "workstation-gpg-suite-no-mail" do
  version "2023.3"
  sha256 "57468a4adc55d954ead4fe1f88b07eac1b70ada40fcbc810765fd521ef21eef1"

  url "https://releases.gpgtools.com/GPG_Suite-#{version}.dmg"
  name "GPG Suite (without GPG Mail, compatibility package)"
  desc "GnuPG and key management tools compatible with macOS Ventura"
  homepage "https://gpgtools.com/"

  depends_on macos: :ventura
  conflicts_with cask: ["gpg-suite", "gpg-suite-no-mail", "gpg-suite-pinentry", "gpg-suite@nightly"]

  # Match upstream's no-Mail installation: deselect all seven Mail packages.
  pkg "Install.pkg", choices: (1..19).map { |number|
    {
      "choiceIdentifier" => "installer_choice_#{number}",
      "choiceAttribute" => "selected",
      "attributeSetting" => (4..10).cover?(number) ? 0 : 1,
    }
  }

  uninstall script: {
    executable: "#{staged_path}/Uninstall.app/Contents/Resources/GPG Suite Uninstaller.app/Contents/Resources/uninstall.sh",
    sudo: true,
  }

  caveats do
    files_in_usr_local
  end
end
