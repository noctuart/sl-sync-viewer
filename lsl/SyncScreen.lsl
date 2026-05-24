// ============================================================
// SyncScreen v1.0
// デプロイ後に SERVER_URL を書き換えてください
// ============================================================

string SERVER_URL = "https://sl-sync-viewer.onrender.com";
string SESSION_ID = "";
integer MENU_CH;
integer listenHandle;

sendCmd(string cmd, string dataJson) {
    llHTTPRequest(
        SERVER_URL + "/api/command",
        [HTTP_METHOD,   "POST",
         HTTP_MIMETYPE, "application/json",
         HTTP_VERIFY_CERT, FALSE],
        "{\"session\":\"" + SESSION_ID +
        "\",\"cmd\":\""   + cmd        +
        "\",\"data\":"    + dataJson   + "}"
    );
}

showMenu(key who) {
    llDialog(who,
        "SyncViewer\nセッション: " + SESSION_ID,
        ["▶ 再生", "⏸ 停止", "🔊 音量+", "🔉 音量-", "URL入力", "🔄 更新"],
        MENU_CH);
}

default {
    state_entry() {
        // オブジェクトキーからセッションIDを生成（8文字）
        SESSION_ID = llGetSubString((string)llGetKey(), 0, 7);

        // リッスンチャンネルをキーから生成（衝突回避）
        MENU_CH = (integer)("0x" + llGetSubString((string)llGetKey(), 0, 6)) * -1;
        if (MENU_CH > 0) MENU_CH = -MENU_CH;

        listenHandle = llListen(MENU_CH, "", NULL_KEY, "");

        // MoaP 設定
        llSetPrimMediaParams(0, [
            PRIM_MEDIA_CURRENT_URL,    SERVER_URL + "/viewer/" + SESSION_ID,
            PRIM_MEDIA_AUTO_PLAY,      TRUE,
            PRIM_MEDIA_CONTROLS,       PRIM_MEDIA_CONTROLS_NONE,
            PRIM_MEDIA_WIDTH_PIXELS,   1920,
            PRIM_MEDIA_HEIGHT_PIXELS,  1080,
            PRIM_MEDIA_PERMS_INTERACT, PRIM_MEDIA_PERM_ANYONE,
            PRIM_MEDIA_PERMS_CONTROL,  PRIM_MEDIA_PERM_OWNER
        ]);

        llSay(0, "[SyncViewer] 起動完了 — セッション: " + SESSION_ID);
        llSay(0, "[SyncViewer] 視聴URL: " + SERVER_URL + "/viewer/" + SESSION_ID);
    }

    touch_start(integer n) {
        showMenu(llDetectedKey(0));
    }

    listen(integer ch, string name, key id, string msg) {
        if (msg == "▶ 再生") {
            sendCmd("play", "{}");

        } else if (msg == "⏸ 停止") {
            sendCmd("pause", "{}");

        } else if (msg == "🔊 音量+") {
            sendCmd("volume_up", "{}");

        } else if (msg == "🔉 音量-") {
            sendCmd("volume_down", "{}");

        } else if (msg == "URL入力") {
            llTextBox(id, "YouTube URL またはウェブサイト URL を入力:", MENU_CH);

        } else if (msg == "🔄 更新") {
            // MoaP を再読み込み（ビューワーが固まったとき用）
            llSetPrimMediaParams(0, [
                PRIM_MEDIA_CURRENT_URL, SERVER_URL + "/viewer/" + SESSION_ID
            ]);

        } else if (llSubStringIndex(msg, "http") == 0) {
            // llTextBox で入力された URL
            sendCmd("load_url", "{\"url\":\"" + msg + "\"}");
            llSay(0, "[SyncViewer] URL変更: " + msg);
        }
    }

    http_response(key req_id, integer status, list meta, string body) {
        if (status != 200) {
            llSay(0, "[SyncViewer] HTTP エラー " + (string)status);
        }
    }

    on_rez(integer param) {
        llResetScript();
    }
}
