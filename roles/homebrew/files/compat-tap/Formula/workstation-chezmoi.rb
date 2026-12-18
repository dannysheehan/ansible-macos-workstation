# Upstream binaries pinned from https://github.com/twpayne/chezmoi/releases/tag/v2.74.1
# SHA-256 values are GitHub release asset digests, verified by Homebrew on download.
class WorkstationChezmoi < Formula
  desc "Manage dotfiles (upstream macOS binaries)"
  homepage "https://github.com/twpayne/chezmoi"
  version "2.74.1"
  license "MIT"

  depends_on :macos

  on_arm do
    url "https://github.com/twpayne/chezmoi/releases/download/v2.74.1/chezmoi_2.74.1_darwin_arm64.tar.gz"
    sha256 "fbc7b86c7b36eb0448e2a99a616b6d32f022d1f3895076ad44f4c5d65a77fe60"
  end

  on_intel do
    url "https://github.com/twpayne/chezmoi/releases/download/v2.74.1/chezmoi_2.74.1_darwin_amd64.tar.gz"
    sha256 "b2229c6ff9eb7d1f10d098aac94241da652dd7df989c7ef35df6777dbe00d397"
  end

  conflicts_with "chezmoi", because: "both install the same executables"

  def install
    bin.install "chezmoi"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/chezmoi --version")
  end
end
