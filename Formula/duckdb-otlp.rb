class DuckdbOtlp < Formula
  desc "Stream, store, and query OpenTelemetry (OTLP) data in DuckDB"
  homepage "https://smithclay.github.io/duckdb-otlp/"
  license "MIT"

  livecheck do
    url :stable
    strategy :github_latest
  end

  on_macos do
    on_arm do
      url "https://github.com/smithclay/duckdb-otlp/releases/download/v0.10.0/duckdb-otlp-v0.10.0-darwin-arm64.tar.gz"
      sha256 "21b635538061a5089cfaae0240253be7443f6ae89b8a5da7d04eb4e987e80c16"
    end
    on_intel do
      url "https://github.com/smithclay/duckdb-otlp/releases/download/v0.10.0/duckdb-otlp-v0.10.0-darwin-amd64.tar.gz"
      sha256 "3b183f3ff5cbee98701f2c6274102e2656603065850b004b71b5d4f920e964fa"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/smithclay/duckdb-otlp/releases/download/v0.10.0/duckdb-otlp-v0.10.0-linux-arm64.tar.gz"
      sha256 "6dc84681d69fb534351966e2bc1d24ee13b545fbb302cd7c3aa3f11d44dd2906"
    end
    on_intel do
      url "https://github.com/smithclay/duckdb-otlp/releases/download/v0.10.0/duckdb-otlp-v0.10.0-linux-amd64.tar.gz"
      sha256 "df84e08a9774dd106da5c11847544090babff6e992bc961f90b002ebb06c6ef2"
    end
  end

  def install
    bin.install "duckdb-otlp"
  end

  # Defaults only: duckdb-otlp has no config file, and `brew services` rewrites the
  # plist on every restart, so anything set here is all a managed service can get.
  # Those defaults are the safe ones -- loopback-only listeners, and the data
  # directory left at the CLI's default so the catalog is where the caveats say.
  service do
    run [opt_bin/"duckdb-otlp", "serve"]
    keep_alive true
    restart_delay 5
    working_dir var
    log_path var/"log/duckdb-otlp.log"
    error_log_path var/"log/duckdb-otlp.log"
    environment_variables PATH: std_service_path_env
  end

  def caveats
    <<~EOS
      `brew services start duckdb-otlp` runs `duckdb-otlp serve` with its defaults:
      OTLP/HTTP on 127.0.0.1:4318 and OTLP/gRPC on 127.0.0.1:4317, streaming into a
      local DuckLake under ~/.local/share/duckdb-otlp. Bound to loopback with no
      token, authentication is disabled automatically.

      Point an OpenTelemetry exporter at http://127.0.0.1:4318/v1/{logs,traces,metrics}.

      duckdb-otlp only receives. Query what it stored with the `duckdb` CLI
      (`brew install duckdb`). The running service holds the catalog's write lock,
      so stop it first, or run the server yourself with `--quack PORT` and query
      it over Quack instead:

        brew services stop duckdb-otlp
        duckdb -c "ATTACH 'ducklake:$HOME/.local/share/duckdb-otlp/ducklake/catalog.duckdb' AS otel (READ_ONLY);
                   FROM otel.otlp_logs LIMIT 10"

      Service logs: #{var}/log/duckdb-otlp.log

      To change the mode, ports, bind host or token, run the server yourself rather
      than through `brew services`:

        duckdb-otlp serve --mode parquet --http 4418 --grpc 0

      Start the service without sudo: as a root daemon the data directory would
      resolve under root's home instead of yours.
    EOS
  end

  test do
    assert_match "duckdb-otlp", shell_output("#{bin}/duckdb-otlp version")

    # `validate` resolves every path and plans the catalog SQL without binding a
    # port or touching the network, so it exercises the binary hermetically.
    output = shell_output("#{bin}/duckdb-otlp validate --data-dir #{testpath}/data")
    assert_match "Mode: local-ducklake", output
    assert_match "OTLP http: otlp:127.0.0.1:4318", output
  end
end
