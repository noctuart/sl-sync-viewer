// ============================================================
// SyncScreen v1.1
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
        "SyncViewer  セッション: " + SESSION_ID,
        ["▶ 再生", "⏸ 停止", "🔊 音量+", "🔉 音量-", "URL入力", "🔄 更新"],
        MENU_CH);
}

applyMedia() {
    string viewerURL = SERVER_URL + "/viewer/" + SESSION_ID;
    integer numFaces = llGetNumberOfSides();
    integer i;
    for (i = 0; i < numFaces; i++) {
        llSetPrimMediaParams(i, [
            PRIM_MEDIA_CURRENT_URL,    viewerURL,
            PRIM_MEDIA_HOME_URL,       viewerURL,
            PRIM_MEDIA_AUTO_PLAY,      TRUE,
            PRIM_MEDIA_CONTROLS,       PRIM_MEDIA_CONTROLS_MINI,
            PRIM_MEDIA_WIDTH_PIXELS,   1920,
            PRIM_MEDIA_HEIGHT_PIXELS,  1080,
            PRIM_MEDIA_PERMS_INTERACT, PRIM_MEDIA_PERM_ANYONE,
            PRIM_MEDIA_PERMS_CONTROL,  PRIM_MEDIA_PERM_ANYONE
        ]);
    }
}

default {
    state_entry() {
        SESSION_ID = llGetSubString((string)llGetLinkKey(LINK_ROOT), 0, 7);
        MENU_CH    = (integer)("0x" + llGetSubString((string)llGetLinkKey(LINK_ROOT), 0, 6)) * -1;
        if (MENU_CH > 0) MENU_CH = -MENU_CH;

        listenHandle = llListen(MENU_CH, "", NULL_KEY, "");

        llSetScale(<3.2, 0.05, 1.8>);
        applyMedia();

        // Render 休眠防止タイマー（3分ごとにpingを送る）
        llSetTimerEvent(180.0);

        llSay(0, "[SyncViewer] 起動 — セッション: " + SESSION_ID);
        llSay(0, "[SyncViewer] URL: " + SERVER_URL + "/viewer/" + SESSION_ID);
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
            applyMedia();
        } else if (llSubStringIndex(msg, "http") == 0) {
            sendCmd("load_url", "{\"url\":\"" + msg + "\"}");
            llSay(0, "[SyncViewer] URL: " + msg);
        }
    }

    timer() {
        // サーバーを起こし続けるための定期ping
        llHTTPRequest(SERVER_URL + "/ping", [HTTP_VERIFY_CERT, FALSE], "");
    }

    http_response(key req_id, integer status, list meta, string body) {
        // コマンド送信の結果をチャットで確認（デバッグ用）
        if (status == 200) {
            llSay(0, "[SyncViewer] OK: " + llGetSubString(body, 0, 80));
        } else {
            llSay(0, "[SyncViewer] エラー " + (string)status + ": " + body);
        }
    }

    on_rez(integer param) {
        llResetScript();
    }
}
