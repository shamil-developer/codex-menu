class CodexMenu < Formula
  desc "Show Codex usage limits and reset times in the macOS menu bar"
  homepage "https://github.com/shamil-developer/codex-menu"
  url "https://github.com/shamil-developer/codex-menu/archive/refs/tags/v1.0.0.tar.gz"
  sha256 "899754f82a6b91b2495efa6715dea8cdcaf8595e10dfccc87ea4c47a7b8f03cc"
  license "MIT"

  depends_on macos: :ventura

  def install
    # Only installed builds should request login registration on first launch.
    system "/usr/bin/plutil", "-insert", "CodexMenuHomebrew", "-bool", "YES", "Resources/Info.plist"
    system "./build.sh"
    libexec.install "dist/Codex Menu.app"

    app = opt_libexec/"Codex Menu.app"
    (bin/"codex-menu").write <<~SH
      #!/bin/sh
      if [ "$#" -gt 0 ]; then
        exec "#{app}/Contents/MacOS/CodexMenu" "$@"
      fi
      exec /usr/bin/open "#{app}"
    SH
    chmod 0o755, bin/"codex-menu"
  end

  test do
    app = libexec/"Codex Menu.app"
    system "/usr/bin/codesign", "--verify", "--strict", app
    assert_equal "Settings", shell_output("#{bin}/codex-menu --language-test -AppleLanguages '(en)'").strip
  end
end
