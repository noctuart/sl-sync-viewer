// ============================================================
// SyncButton.lsl — デザイン版
// プリムの「説明」にコマンドを入れてください:
//   volume_up   → 音量+ （オレンジ）
//   volume_down → 音量- （ブルー）
//   play        → 再生  （グリーン）
//   pause       → 停止  （レッド）
// ※必ず画面プリムにリンクしてから使う
// ============================================================

string SERVER_URL = "https://sl-sync-viewer.onrender.com";

vector cmdColor(string cmd) {
    if (cmd == "volume_up")   return <1.0, 0.55, 0.0>;
    if (cmd == "volume_down") return <0.25, 0.65, 1.0>;
    if (cmd == "play")        return <0.2,  0.9,  0.35>;
    if (cmd == "pause")       return <1.0,  0.3,  0.25>;
    return <0.75, 0.75, 0.75>;
}

string cmdLabel(string cmd) {
    if (cmd == "volume_up")   return "▲\nVOL";
    if (cmd == "volume_down") return "▼\nVOL";
    if (cmd == "play")        return "▶";
    if (cmd == "pause")       return "| |";
    return cmd;
}

setIdle(vector col) {
    llSetColor(col * 0.25, ALL_SIDES);
    llSetPrimitiveParams([PRIM_GLOW, ALL_SIDES, 0.05]);
}

setActive(vector col) {
    llSetColor(col, ALL_SIDES);
    llSetPrimitiveParams([PRIM_GLOW, ALL_SIDES, 0.55]);
}

default {
    state_entry() {
        string cmd = llGetObjectDesc();
        vector col = cmdColor(cmd);

        // 円盤型に整形
        llSetScale(<0.35, 0.35, 0.06>);
        llSetPrimitiveParams([
            PRIM_TYPE, PRIM_TYPE_CYLINDER,
            0, <0.0, 1.0, 0.0>, 0.0, ZERO_VECTOR, <1.0, 1.0, 0.0>, ZERO_VECTOR
        ]);

        // 外観
        llSetPrimitiveParams([PRIM_FULLBRIGHT, ALL_SIDES, TRUE]);
        setIdle(col);

        // ラベル表示
        if (cmd != "") {
            llSetText(cmdLabel(cmd), col, 1.0);
        } else {
            llSetText("説明にコマンドを\n設定してください", <1,0,0>, 1.0);
        }

        llSetClickAction(CLICK_ACTION_TOUCH);
    }

    touch_start(integer n) {
        string cmd = llGetObjectDesc();
        if (cmd == "") return;

        vector col = cmdColor(cmd);
        string sessionId = llGetSubString((string)llGetLinkKey(LINK_ROOT), 0, 7);

        // サーバーにコマンド送信
        llHTTPRequest(
            SERVER_URL + "/api/command",
            [HTTP_METHOD,   "POST",
             HTTP_MIMETYPE, "application/json",
             HTTP_VERIFY_CERT, FALSE],
            "{\"session\":\"" + sessionId +
            "\",\"cmd\":\""   + cmd +
            "\",\"data\":{}}"
        );

        // 押し込みアニメーション（拡大→発光→戻る）
        llSetScale(<0.38, 0.38, 0.05>);
        setActive(col);
        llSleep(0.15);
        llSetScale(<0.35, 0.35, 0.06>);
        setIdle(col);
    }

    // リンク変更時に外観を再適用
    changed(integer change) {
        if (change & CHANGED_LINK) llResetScript();
    }
}
