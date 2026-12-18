# Upstream binaries pinned from https://github.com/junegunn/fzf/releases/tag/v0.75.0
# SHA-256 values are GitHub release asset digests, verified by Homebrew on download.
class WorkstationFzf < Formula
  desc "Command-line fuzzy finder (upstream macOS binaries)"
  homepage "https://github.com/junegunn/fzf"
  version "0.75.0"
  license "MIT"

  depends_on :macos

  on_arm do
    url "https://github.com/junegunn/fzf/releases/download/v0.75.0/fzf-0.75.0-darwin_arm64.tar.gz"
    sha256 "1e76698eb481436e42119bea6aa6e2bd9552ff090789d769c286e3c3a4e0ded6"
  end

  on_intel do
    url "https://github.com/junegunn/fzf/releases/download/v0.75.0/fzf-0.75.0-darwin_amd64.tar.gz"
    sha256 "8fa67fa874468b8e73ecad2df82cc110026f45d10605128aaac6b191262d2844"
  end

  conflicts_with "fzf", because: "both install the same executables"

  def install
    bin.install "fzf"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/fzf --version")
  end
end
