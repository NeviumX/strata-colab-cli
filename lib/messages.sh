#!/usr/bin/env bash
# スクリプトが表示する文章を日本語と英語でまとめたファイル。
# `msg キー 引数...` で、選ばれた言語の文章を返す。文章は printf の書式で、%s に引数が入る。改行は付かない。
# 文章に % を書くときは %% にする。
#
# 言語は次の順で決める。
#   1. STRATA_LANG が ja か en ならそれに従う
#   2. LC_ALL / LC_MESSAGES / LANG が ja で始まれば日本語、ほかの言語が指定されていれば英語
#   3. C や POSIX のように言語の指定がなく、WSL 上で動いているときは Windows の表示言語に合わせる
#   4. どれにも当てはまらなければ英語
# MSG_LANG がすでに決まっているときは判定しない。Colab VM 側にはこの値を渡している。

_detect_msg_lang() {
    local v ui
    case "${STRATA_LANG:-}" in
        ja|en) echo "$STRATA_LANG"; return ;;
    esac
    for v in "${LC_ALL:-}" "${LC_MESSAGES:-}" "${LANG:-}"; do
        [[ -n "$v" ]] || continue
        case "$v" in
            ja*) echo ja; return ;;
            C|C.*|POSIX|POSIX.*) break ;;
            *) echo en; return ;;
        esac
    done
    if [[ -n "${WSL_DISTRO_NAME:-}" ]] && command -v powershell.exe >/dev/null 2>&1; then
        ui="$(cd /mnt/c 2>/dev/null; powershell.exe -NoProfile -NonInteractive -Command \
            '[Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName' 2>/dev/null | tr -d '\r\n ')"
        if [[ "$ui" == ja ]]; then echo ja; return; fi
    fi
    echo en
}
MSG_LANG="${MSG_LANG:-$(_detect_msg_lang)}"

declare -A _MSG_JA=() _MSG_EN=()
# 文章を登録する: _m キー 日本語 英語
_m() { _MSG_JA[$1]="$2"; _MSG_EN[$1]="$3"; }

msg() {
    local key="$1" fmt
    shift
    if [[ "$MSG_LANG" == ja ]]; then fmt="${_MSG_JA[$key]-}"; else fmt="${_MSG_EN[$key]-}"; fi
    [[ -n "$fmt" ]] || fmt="[$key]"
    # shellcheck disable=SC2059
    printf "$fmt" "$@"
}

# ===== 共通 =====
_m cmd_missing \
    "%s が見つかりません。先に ./setup-wsl.sh を実行してください。" \
    "%s not found. Run ./setup-wsl.sh first."
_m bad_choice \
    "config.env の %s に無効な値 '%s' が指定されています。指定できる値は %s です（空欄にすると Strata のデフォルト値になります）。" \
    "Invalid value for %s in config.env: '%s'. Valid options: %s (leave empty for Strata's default)."
_m bad_positive_int \
    "config.env の %s の値 '%s' は 1 以上の整数を指定してください。" \
    "Invalid value for %s in config.env: '%s' (must be an integer >= 1)."
_m no_runtime_skip_ssh \
    "ランタイム %s が見つからないため、SSH 接続をスキップします。" \
    "Runtime %s does not exist; skipping SSH."
_m runtime_missing_start \
    "ランタイム %s がありません。start.bat または ./up.sh で起動してください。" \
    "Runtime %s does not exist. Start it with start.bat or ./up.sh."
_m ssh_no_response \
    "SSH の応答がありません。" \
    "No response over SSH."
_m ssh_busy_429 \
    "別の colab ssh セッションがこのランタイムに接続中です。手動の colab ssh を終了してください（%s/6 回目）。" \
    "Another colab ssh session is connected to this runtime. Close any manual colab ssh session (attempt %s/6)."
_m ssh_waiting \
    "SSH 接続を待機しています（%s/6 回目）。" \
    "Waiting for SSH connection (attempt %s/6)."
_m ssh_failed \
    "SSH 接続に失敗しました。ssh_config を見直し、./ssh.sh -v true で詳細を確認してください。" \
    "Failed to connect over SSH. Check ssh_config and run ./ssh.sh -v true for details."
_m ssh_failed_429 \
    "SSH 接続に失敗しました。別の colab ssh セッションが接続中の場合は終了してください（HTTP 429 エラーの原因になります）。" \
    "Failed to connect over SSH. If another colab ssh session is active, close it (this causes HTTP 429 errors)."

# ===== 起動待ちと復旧 =====
_m why_port_in_use \
    "ポート %s が使用中のため Strata を起動できませんでした" \
    "Strata could not start because port %s is already in use"
_m why_setup_exited \
    "setup.sh が途中で終了しました" \
    "setup.sh exited before Strata was ready"
_m why_not_running \
    "Colab 側で Strata が動作していません" \
    "Strata is not running on Colab"
_m retry_setup \
    "%s。Colab 側のセットアップを再試行します（%s/%s 回目）。" \
    "%s. Retrying setup on Colab (attempt %s/%s)."
_m retry_exhausted \
    "%s。%s 回再試行しましたが起動しませんでした。./logs.sh でログを確認してください。" \
    "%s. Strata failed to start after %s retries. Check the logs with ./logs.sh."
_m start_timeout \
    "%s 分経過しても起動しませんでした。./logs.sh でログを確認してください。" \
    "Strata did not start within %s minutes. Check the logs with ./logs.sh."
_m strata_unresponsive_redo \
    "Colab 上の Strata が応答しません。セットアップを再実行します。" \
    "Strata on Colab is not responding. Re-running setup."

# ===== トンネルと監視 =====
_m tunnel_already \
    "トンネルは別のウィンドウで既に開いています。" \
    "A tunnel is already active in another window."
_m local_port_busy \
    "ローカルポート %s は別のプログラムが使用中です。config.env の LOCAL_PORT を変更してください。" \
    "Local port %s is already in use by another program. Change LOCAL_PORT in config.env."
_m tunnel_closed \
    "トンネルを閉じました。ランタイムが稼働中のままでは課金が続くため、不要であれば stop.bat または ./down.sh で停止してください。" \
    "Tunnel closed. The runtime will continue to incur charges until stopped; run stop.bat or ./down.sh to stop it."
_m tunnel_failed \
    "トンネルの確立に失敗しました。" \
    "Failed to open the tunnel."
_m tunnel_unreachable \
    "トンネル経由で Strata に接続できません。" \
    "Cannot reach Strata through the tunnel."
_m ready \
    "準備ができました。" \
    "Ready."
_m tunnel_hold \
    "このウィンドウを開いている間、トンネルを維持します。Ctrl+C で切断します。" \
    "The tunnel remains active while this window is open. Press Ctrl+C to disconnect."
_m runtime_stopped \
    "ランタイム %s が停止しました。" \
    "Runtime %s has stopped."
_m tunnel_stuck \
    "Colab 側の Strata は稼働中ですが、トンネルが応答しません。再接続します。" \
    "Strata is running on Colab, but the tunnel is unresponsive. Reconnecting."
_m relink_retry_later \
    "トンネルの再接続に失敗しました。次回の確認時に再試行します。" \
    "Failed to reconnect the tunnel. Will retry on the next check."
_m strata_down_recovering \
    "Colab 側の Strata が応答しません。復旧を試みます。" \
    "Strata on Colab is not responding. Attempting recovery."
_m recovered \
    "Strata が復旧しました。" \
    "Strata has recovered."

# ===== 接続先の表示 =====
_m ep_webui      "WebUI              : %s" "WebUI          : %s"
_m ep_openai     "OpenAI 互換 API    : %s" "OpenAI API     : %s"
_m ep_anthropic  "Anthropic 互換 API : %s" "Anthropic API  : %s"
_m ep_apikey     "API キー           : %s" "API key        : %s"
_m ep_apikey_unset \
    "未設定（任意の文字列を指定可能）" \
    "not set (any string is accepted)"

# ===== up.sh =====
_m units_left \
    "残りのコンピューティングユニット:" \
    "Remaining compute units:"
_m runtime_exists \
    "ランタイム %s は作成済みです。" \
    "Runtime %s already exists."
_m runtime_creating \
    "ランタイムを作成します: %s" \
    "Creating runtime: %s"
_m runtime_create_failed \
    "ランタイムの作成に失敗しました（GPU=%s）。空きが出るまで自動リトライする場合は config.local.env に RETRY_UNTIL_ASSIGNED=1 を設定するか、--retry を付けて実行してください。" \
    "Failed to create runtime (GPU=%s). Set RETRY_UNTIL_ASSIGNED=1 in config.local.env or pass --retry to keep retrying until a GPU is available."
_m runtime_retry_wait \
    "GPU (%s) のランタイムを確保できませんでした（試行 #%s）。%s 秒後に再試行します（Ctrl+C で中止）。" \
    "Could not allocate GPU (%s) runtime (attempt #%s). Retrying in %s seconds (press Ctrl+C to abort)."
_m runtime_assigned_after_retry \
    "試行 #%s でランタイムを確保しました。" \
    "Runtime allocated on attempt #%s."
_m gpu_mismatch_retrying \
    "割り当て GPU が条件と一致しないため、ランタイムを停止して %s 秒後に再確保します。" \
    "Stopping mismatched runtime and retrying in %s seconds."
_m ssh_connecting \
    "SSH で接続します。" \
    "Connecting via SSH."
_m gpu_line \
    "GPU: %s" \
    "GPU: %s"
_m gpu_unknown \
    "取得できませんでした" \
    "unknown"
_m gpu_mismatch \
    "指定した GPU（%s）と一致しません。" \
    "GPU does not match expected (%s)."
_m gpu_continue_prompt \
    "このまま続けますか？ [y/N] " \
    "Continue anyway? [y/N] "
_m stopping_to_save \
    "コンピューティングユニットを節約するため、ランタイムを停止します。" \
    "Stopping runtime to save compute units."
_m gpu_aborted \
    "中止しました。時間をおいて再実行するか、config.env の GPU 設定を変更してください。" \
    "Aborted. Try again later or change GPU in config.env."
_m preparing \
    "Strata を準備します。" \
    "Preparing Strata."
_m waiting_start \
    "起動完了を待機しています。初回はモデルのダウンロードに 20〜30 分ほどかかります。" \
    "Waiting for Strata to start. The first run downloads the model and takes about 20-30 minutes."
_m started \
    "Strata が起動しました。" \
    "Strata has started."

# ===== restart.sh =====
_m rs_closing_window \
    "古い設定での自動復旧を防ぐため、既存ウィンドウのトンネルを閉じます。" \
    "Closing the existing tunnel window so it does not recover Strata with the old settings."
_m rs_restarting \
    "設定を再読み込みし、Colab 上の Strata を再起動します（ランタイムとダウンロード済みのモデルは維持されます）。" \
    "Reloading settings and restarting Strata on Colab (the runtime and downloaded models will be preserved)."
_m rs_waiting \
    "起動完了を待機しています。モデルがダウンロード済みであれば数分で完了します（MODEL を変更した場合は新たにダウンロードされます）。" \
    "Waiting for Strata to start. This takes a few minutes if the model is already cached; changing MODEL will trigger a new download."

# ===== down.sh =====
_m closing_tunnel \
    "トンネルを閉じます。" \
    "Closing the tunnel."
_m stopping_runtime \
    "ランタイム %s を停止します。" \
    "Stopping runtime %s."
_m runtime_already_gone \
    "ランタイム %s は見つかりませんでした（既に停止しています）。" \
    "Runtime %s not found (already stopped)."
_m usage_after_stop \
    "利用状況（Active assignments: 0 であれば停止済みです）:" \
    "Current usage (Active assignments: 0 confirms all runtimes are stopped):"

# ===== status.sh =====
_m st_runtime      "== ランタイム: %s ==" "== Runtime: %s =="
_m st_vm           "== Colab VM ==" "== Colab VM =="
_m st_ssh_fail     "SSH で接続できません" "Cannot connect over SSH"
_m st_strata_up    "Strata: 稼働中" "Strata: running"
_m st_strata_down \
    "Strata: 停止中または起動処理中（./logs.sh で確認できます）" \
    "Strata: stopped or starting (check with ./logs.sh)"
_m st_none         "なし" "None"
_m st_tunnel       "== ローカルトンネル: localhost:%s ==" "== Local tunnel: localhost:%s =="
_m st_connected    "接続中" "Connected"
_m st_disconnected "未接続" "Not connected"
_m st_units        "== コンピューティングユニット ==" "== Compute units =="

# ===== setup-wsl.sh =====
_m sw_apt          "== apt パッケージ: ssh, curl, iproute2 ==" "== apt packages: ssh, curl, iproute2 =="
_m sw_uv           "== uv ==" "== uv =="
_m sw_colab        "== Colab CLI ==" "== Colab CLI =="
_m sw_key          "== SSH 鍵（colab ssh が VM へ送信する公開鍵）==" "== SSH key (sent to the VM by colab ssh) =="
_m sw_key_exists   "既存の ~/.ssh/id_ed25519 を使用します。" "Using existing ~/.ssh/id_ed25519."
_m sw_done \
    "\nセットアップが完了しました。次の手順に進んでください:\n  1. colab usage を実行して Google アカウントを認証します（認証済みの場合は不要です）。\n     ブラウザが自動で開かない場合は、表示された URL を Windows のブラウザで開いてください。\n  2. 必要に応じて config.env を編集します。\n  3. start.bat をダブルクリックするか、./up.sh を実行して起動します。\n" \
    "\nSetup complete. Next steps:\n  1. Run 'colab usage' to sign in to your Google account (skip if already signed in).\n     If a browser does not open automatically, open the displayed URL in your Windows browser.\n  2. Edit config.env if needed.\n  3. Double-click start.bat or run ./up.sh to start.\n"

# ===== Colab VM 側: remote-setup.sh =====
_m r_already_running \
    "Strata は既に起動しています。" \
    "Strata is already running."
_m r_redo \
    "セットアップを再実行します。" \
    "Re-running setup."
_m r_restart \
    "稼働中の Strata を停止し、新しい設定で起動し直します。" \
    "Stopping Strata and restarting with the new settings."
_m r_prev_exited \
    "前回の setup.sh が終了しているため、再起動します。" \
    "Previous setup.sh has exited. Restarting."
_m r_port_fail_restart \
    "ポート %s が使用中のため起動に失敗しました。再起動します。" \
    "Startup failed because port %s is already in use. Restarting."
_m r_in_progress \
    "セットアップまたは起動処理が進行中です。完了を待機します。" \
    "Setup or startup is already in progress. Waiting for it to finish."
_m r_installing \
    "%s をインストールします。" \
    "Installing %s."
_m r_stop_old \
    "前回の Strata プロセスを停止します: %s" \
    "Stopping leftover Strata processes: %s"
_m r_port_other \
    "ポート %s は Strata 以外のプロセスが使用中のため、安全のため停止せずに中止します:" \
    "Port %s is in use by a non-Strata process. Aborting without stopping it:"
_m r_port_other_hint \
    "config.env の REMOTE_PORT を別のポート番号に変更してから再実行してください。" \
    "Change REMOTE_PORT in config.env to a different port and try again."
_m r_cloning \
    "Strata をクローンします: %s" \
    "Cloning Strata: %s"
_m r_py_install \
    "venv に対応した Python が見つからないため、python3-venv をインストールします。" \
    "No Python with venv support found. Installing python3-venv."
_m r_py_missing \
    "venv に対応した Python 3.10 以上が見つかりませんでした。" \
    "Python 3.10+ with venv support not found."
_m r_py \
    "Strata 用 Python: %s (%s)" \
    "Python for Strata: %s (%s)"
_m r_port_fixed \
    "%s のポート設定を %s から %s に変更します。" \
    "Updating port in %s from %s to %s."
_m r_started \
    "setup.sh を起動しました（モデル: %s / コンテキスト: %s / ポート: %s）。" \
    "Started setup.sh (model: %s, context: %s, port: %s)."

# ===== Colab VM 側: 公式以外のモデル =====
_m r_hf_install \
    "Hugging Face ダウンロードツールをセットアップします。" \
    "Setting up Hugging Face download tool."
_m r_custom_inspect \
    "%s (%s) が Strata に対応しているか確認します（ヘッダーのみ読み取り、ダウンロードはまだ行いません）。" \
    "Checking Strata compatibility for %s (%s) (reading headers only; nothing downloaded yet)."
_m r_custom_unsupported \
    "%s (%s) は Strata で実行できない形式です。config.env の MODEL_REPO / MODEL / MODEL_FILES を確認してください。" \
    "%s (%s) is not supported by Strata. Check MODEL_REPO, MODEL, and MODEL_FILES in config.env."
_m r_custom_inspect_unknown \
    "Strata による互換性チェックが完了しませんでした（終了コード: %s）。このまま続行します。" \
    "Strata compatibility check did not complete (exit code %s). Continuing anyway."
_m r_custom_nofiles \
    "%s にパターン '%s' と一致するファイルが見つかりません。MODEL_FILES を確認してください。" \
    "%s contains no files matching '%s'. Check MODEL_FILES."
_m r_custom_multidir \
    "'%s' に一致するファイルが複数のフォルダにまたがっています。MODEL_FILES で 1 つのフォルダに絞り込んでください。" \
    "Files matching '%s' span multiple directories. Narrow MODEL_FILES to a single directory."
_m r_custom_disk \
    "ディスク容量が不足しています（必要: %s GB / 空き: %s GB）。" \
    "Insufficient disk space (%s GB required, %s GB available)."
_m r_custom_lookup_failed \
    "%s の情報を取得できませんでした。リポジトリ名と MODEL_REVISION を確認してください（非公開リポジトリの場合は HF_TOKEN も必要です）。" \
    "Failed to fetch metadata for %s. Check the repository name and MODEL_REVISION (private repositories also require HF_TOKEN)."
_m r_custom_ready \
    "%s のファイルはすべてダウンロード済みです。" \
    "All files from %s are already downloaded."
_m r_custom_plan \
    "%s から %s 個のファイルを %s にダウンロードします（残り %s GB / 空き容量 %s GB）。" \
    "Downloading %s (%s files) to %s (%s GB remaining, %s GB free)."
