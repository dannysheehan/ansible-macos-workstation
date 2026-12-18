# Upstream binaries pinned from https://github.com/cli/cli/releases/tag/v2.105.0
# SHA-256 values are GitHub release asset digests, verified by Homebrew on download.
class WorkstationGh < Formula
  desc "GitHub command-line interface (upstream macOS binaries)"
  homepage "https://github.com/cli/cli"
  version "2.105.0"
  license "MIT"

  depends_on :macos

  on_arm do
    url "https://github.com/cli/cli/releases/download/v2.105.0/gh_2.105.0_macOS_arm64.zip"
    sha256 "2a5d03103ae444927383b93d9ffd65579a26e2eb900ce1cf11f55258d5319ded"
  end

  on_intel do
    url "https://github.com/cli/cli/releases/download/v2.105.0/gh_2.105.0_macOS_amd64.zip"
    sha256 "23602cbccbbdc6285a8520745b714cb927ce2ca621779373c2a20cd8e33fda66"
  end

  conflicts_with "gh", because: "both install the same executables"

  def install
    bin.install "bin/gh"
    man1.install Dir["share/man/man1/*"]
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/gh --version")
  end
end
