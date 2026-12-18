# Upstream binaries pinned from https://github.com/starship/starship/releases/tag/v1.27.0
# SHA-256 values are GitHub release asset digests, verified by Homebrew on download.
class WorkstationStarship < Formula
  desc "Cross-shell prompt (upstream macOS binaries)"
  homepage "https://github.com/starship/starship"
  version "1.27.0"
  license "ISC"

  depends_on :macos

  on_arm do
    url "https://github.com/starship/starship/releases/download/v1.27.0/starship-aarch64-apple-darwin.tar.gz"
    sha256 "5362da8cb2928f98f3ce0ffda697cf0f8de70081db000dae316d6d3a404f6cf0"
  end

  on_intel do
    url "https://github.com/starship/starship/releases/download/v1.27.0/starship-x86_64-apple-darwin.tar.gz"
    sha256 "344e4d38787e0aa86dd522ae5462e6fb6da1227691f81a79ffed480a4563ccb3"
  end

  conflicts_with "starship", because: "both install the same executables"

  def install
    bin.install "starship"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/starship --version")
  end
end
