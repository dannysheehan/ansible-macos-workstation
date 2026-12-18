# Upstream binaries pinned from https://github.com/ajeetdsouza/zoxide/releases/tag/v0.10.0
# SHA-256 values are GitHub release asset digests, verified by Homebrew on download.
class WorkstationZoxide < Formula
  desc "Directory navigation (upstream macOS binaries)"
  homepage "https://github.com/ajeetdsouza/zoxide"
  version "0.10.0"
  license "MIT"

  depends_on :macos

  on_arm do
    url "https://github.com/ajeetdsouza/zoxide/releases/download/v0.10.0/zoxide-0.10.0-aarch64-apple-darwin.tar.gz"
    sha256 "b55ae6f2f5f23d0a6ccb3bd4eeb2af9c7e0a6556e5255c82100e40305129bbb0"
  end

  on_intel do
    url "https://github.com/ajeetdsouza/zoxide/releases/download/v0.10.0/zoxide-0.10.0-x86_64-apple-darwin.tar.gz"
    sha256 "18ab7ae2633ad6e2ab79a4e665cbba1e95b7c872d44523326efb793202451dad"
  end

  conflicts_with "zoxide", because: "both install the same executables"

  def install
    bin.install "zoxide"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/zoxide --version")
  end
end
