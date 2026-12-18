# Upstream binaries pinned from https://github.com/neovim/neovim/releases/tag/v0.12.6
# SHA-256 values are GitHub release asset digests, verified by Homebrew on download.
class WorkstationNeovim < Formula
  desc "Extensible text editor (upstream macOS binaries)"
  homepage "https://github.com/neovim/neovim"
  version "0.12.6"
  license "Apache-2.0"

  depends_on :macos

  on_arm do
    url "https://github.com/neovim/neovim/releases/download/v0.12.6/nvim-macos-arm64.tar.gz"
    sha256 "1dbd148222b051ba6c307c4d17a318ed083df018a4f6a5a0ce46955ffc9ab87b"
  end

  on_intel do
    url "https://github.com/neovim/neovim/releases/download/v0.12.6/nvim-macos-x86_64.tar.gz"
    sha256 "481424f1dbc85f637d57e47d27d042aa9c883e5a4fe9ee64fc4ee9573b221998"
  end

  conflicts_with "neovim", because: "both install the same executables"

  def install
    libexec.install Dir["*"]
    bin.install_symlink libexec/"bin/nvim"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/nvim --version")
  end
end
