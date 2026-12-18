# Upstream binaries pinned from https://github.com/astral-sh/uv/releases/tag/0.13.9
# SHA-256 values are GitHub release asset digests, verified by Homebrew on download.
class WorkstationUv < Formula
  desc "Python package and project manager (upstream macOS binaries)"
  homepage "https://github.com/astral-sh/uv"
  version "0.13.9"
  license any_of: ["MIT", "Apache-2.0"]

  depends_on :macos

  on_arm do
    url "https://github.com/astral-sh/uv/releases/download/0.13.9/uv-aarch64-apple-darwin.tar.gz"
    sha256 "5aeca67f2283f75235de40d0bd9c0a5bbc5fce23b6d48b3bf9fa1b2db08382ca"
  end

  on_intel do
    url "https://github.com/astral-sh/uv/releases/download/0.13.9/uv-x86_64-apple-darwin.tar.gz"
    sha256 "617a3211261b0fc739562f0071aa34e9739797c510208ede8e2977c30903d041"
  end

  conflicts_with "uv", because: "both install the same executables"

  def install
    bin.install "uv", "uvx"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/uv --version")
  end
end
