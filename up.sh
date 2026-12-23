#!/usr/bin/env bash
# Colab にランタイムを作り、Strata を起動して、手元に WebUI / API をつなぐ。
# 途中で失敗しても、もう一度実行すれば済んだ手順は飛ばして続きから進む。
source "$(dirname "$0")/lib/common.sh"

parse_flags() {
    local a
    for a in "$@"; do
        case "$a" in
            --retry) RETRY_UNTIL_ASSIGNED=1 ;;
            --no-retry) RETRY_UNTIL_ASSIGNED=0 ;;
        esac
    done
}

main() {
    parse_flags "$@"
    validate_runtime_config
    require_cmds colab ssh curl ss

    log "$(msg units_left)"
    colab usage 2>/dev/null | sed 's/^/    /' || true

    # 1. ランタイム作成・SSH 接続・GPU 確認
    ensure_runtime

    # 2. Strata のセットアップと起動。VM 上の tmux で動かす
    log "$(msg preparing)"
    remote_start 0

    # 3. 起動完了を待つ。落ちたら Colab 側のセットアップを自動でやり直す
    log "$(msg waiting_start)"
    wait_healthy
    log "$(msg started)"

    # 4. トンネル → ブラウザ
    run_tunnel_foreground
}

main "$@"
