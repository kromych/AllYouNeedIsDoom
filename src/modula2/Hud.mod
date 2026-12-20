(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Hud;
FROM SYSTEM IMPORT ADR, ADDRESS;
FROM HudIO IMPORT Bindings, Line, History, Prompt, Text, Slot, Key, GetHud,
  ConsolePlayer, PlayerInGame, PlayerMessage, PlayerChat, IsNetGame, GameVersion, GameMode,
  W_CacheLumpName, S_StartSound, M_StringCopy, HUlib_initTextLine, HUlib_addCharToTextLine,
  HUlib_drawTextLine, HUlib_eraseTextLine, HUlib_initSText, HUlib_addMessageToSText,
  HUlib_drawSText, HUlib_eraseSText, HUlib_initIText, HUlib_resetIText,
  HUlib_keyInIText, HUlib_drawIText, HUlib_eraseIText;

CONST Enter = 15C; Escape = 33C; All = 5C; Timeout = 4 * 35;
VAR h: Bindings;
    title: Line; log: History; chat: Prompt;
    input: ARRAY [0..3] OF Prompt;
    destination: ARRAY [0..3] OF CHAR;
    local: Slot;
    visible, hidden, remaining: INTEGER;
    active, locked, alt: BOOLEAN;
    queue: ARRAY [0..127] OF CHAR;
    head, tail, attempts: INTEGER;
    last: ARRAY [0..80] OF CHAR;
    unsent, unknown, reply: ARRAY [0..31] OF CHAR;

PROCEDURE ["C"] HU_Init;
VAR i: INTEGER; name: ARRAY [0..8] OF CHAR;
BEGIN
  name := "STCFN000";
  FOR i := 0 TO 62 DO
    name[6] := CHR(48+(33+i) DIV 10);
    name[7] := CHR(48+(33+i) MOD 10);
    h.font^[i] := W_CacheLumpName(name,1)
  END
END HU_Init;

PROCEDURE Title(): Text;
VAR m, n: INTEGER;
BEGIN
  m := h.map^-1;
  IF (GameVersion() = 9) AND (m >= 0) AND (m < 45) THEN RETURN h.titles^[m] END;
  IF (m >= 0) AND (m < 32) THEN
    CASE h.mission^ OF
      0, 4: n := (h.episode^-1)*9+m;
            IF (n >= 0) AND (n < 45) THEN RETURN h.titles^[n] END
    | 1, 5: RETURN h.commercial^[m]
    | 2: RETURN h.commercial^[m+64]
    | 3: RETURN h.commercial^[m+32]
    ELSE END
  END;
  RETURN ADR(unknown)
END Title;

PROCEDURE ["C"] HU_Stop;
BEGIN active := FALSE END HU_Stop;

PROCEDURE ["C"] HU_Start;
VAR i, height, used: INTEGER; name: Text;
BEGIN
  IF active THEN HU_Stop END;
  local := PlayerMessage(ConsolePlayer());
  visible := 0; h.urgent^ := 0; locked := FALSE; h.chat^ := 0;
  height := VAL(INTEGER,h.font^[0]^.height);
  HUlib_initSText(log,0,0,1,h.font,33,ADR(visible));
  HUlib_initTextLine(title,0,167-height,h.font,33);
  name := Title(); i := 0;
  WHILE name^[i] # 0C DO
    used := HUlib_addCharToTextLine(title,name^[i]); INC(i)
  END;
  HUlib_initIText(chat,0,height+1,h.font,33,h.chat);
  FOR i := 0 TO 3 DO HUlib_initIText(input[i],0,0,NIL,0,ADR(hidden)) END;
  active := TRUE
END HU_Start;

PROCEDURE ["C"] HU_Drawer;
BEGIN
  HUlib_drawSText(log); HUlib_drawIText(chat);
  IF h.automap^ # 0 THEN HUlib_drawTextLine(title,0) END
END HU_Drawer;

PROCEDURE ["C"] HU_Erase;
BEGIN
  HUlib_eraseSText(log); HUlib_eraseIText(chat); HUlib_eraseTextLine(title)
END HU_Erase;

PROCEDURE Refresh;
BEGIN visible := 1; remaining := Timeout END Refresh;

PROCEDURE Receive(i: INTEGER; ch: CHAR);
BEGIN
  IF ch <= All THEN destination[i] := ch; RETURN END;
  IF HUlib_keyInIText(input[i],ch) = 0 THEN RETURN END;
  IF ch # Enter THEN RETURN END;
  IF (input[i].row.count > 0) AND
     ((destination[i] = All) OR (VAL(INTEGER,ORD(destination[i])) = ConsolePlayer()+1)) THEN
    HUlib_addMessageToSText(log,h.names^[i],ADR(input[i].row.text));
    locked := TRUE; Refresh;
    IF GameMode() = 2 THEN S_StartSound(NIL,108) ELSE S_StartSound(NIL,87) END
  END;
  HUlib_resetIText(input[i])
END Receive;

PROCEDURE ["C"] HU_Ticker;
VAR i: INTEGER; key: Key;
BEGIN
  IF remaining > 0 THEN
    DEC(remaining);
    IF remaining = 0 THEN visible := 0; locked := FALSE END
  END;
  IF (local^ # NIL) AND ((h.urgent^ # 0) OR ((h.visible^ # 0) AND NOT locked)) THEN
    HUlib_addMessageToSText(log,NIL,local^);
    local^ := NIL; Refresh; locked := h.urgent^ # 0; h.urgent^ := 0
  END;
  IF IsNetGame() = 0 THEN RETURN END;
  FOR i := 0 TO 3 DO
    IF (i # ConsolePlayer()) AND (PlayerInGame(i) # 0) THEN
      key := PlayerChat(i);
      IF key^ # 0C THEN Receive(i,key^); key^ := 0C END
    END
  END
END HU_Ticker;

PROCEDURE ["C"] HU_queueChatChar(ch: CHAR);
VAR next: INTEGER;
BEGIN
  next := (head+1) MOD 128;
  IF next = tail THEN local^ := ADR(unsent)
  ELSE queue[head] := ch; head := next END
END HU_queueChatChar;

PROCEDURE ["C"] HU_dequeueChatChar(): CHAR;
VAR ch: CHAR;
BEGIN
  IF head = tail THEN RETURN 0C END;
  ch := queue[tail]; tail := (tail+1) MOD 128;
  RETURN ch
END HU_dequeueChatChar;

PROCEDURE TalkToSelf;
BEGIN
  INC(attempts);
  IF attempts < 3 THEN reply := "You mumble to yourself"
  ELSIF attempts < 6 THEN reply := "Who's there?"
  ELSIF attempts < 9 THEN reply := "You scare yourself"
  ELSIF attempts < 32 THEN reply := "You start to rave"
  ELSE reply := "You've lost it..." END;
  local^ := ADR(reply)
END TalkToSelf;

PROCEDURE BeginChat(dest: CHAR): INTEGER;
BEGIN
  h.chat^ := 1; HUlib_resetIText(chat); HU_queueChatChar(dest); RETURN 1
END BeginChat;

PROCEDURE Finish(s: ADDRESS);
VAR rc: INTEGER;
BEGIN
  h.chat^ := 0; rc := M_StringCopy(ADR(last),s,81); local^ := ADR(last)
END Finish;

PROCEDURE ["C"] HU_Responder(VAR ev: Event): INTEGER;
VAR i, n, used: INTEGER; ch: CHAR; message: Text;
BEGIN
  IF ev.code = 0B6H THEN RETURN 0 END;
  IF ev.code = 0B8H THEN alt := ev.kind = 0; RETURN 0 END;
  IF ev.kind # 0 THEN RETURN 0 END;
  IF h.chat^ = 0 THEN
    IF ev.code = h.refresh^ THEN Refresh; RETURN 1 END;
    IF IsNetGame() = 0 THEN RETURN 0 END;
    IF ev.key = h.broadcast^ THEN RETURN BeginChat(All) END;
    n := 0;
    FOR i := 0 TO 3 DO INC(n,PlayerInGame(i)) END;
    IF n <= 2 THEN RETURN 0 END;
    FOR i := 0 TO 3 DO
      IF ev.key = h.direct^[i] THEN
        IF i = ConsolePlayer() THEN TalkToSelf
        ELSIF PlayerInGame(i) # 0 THEN RETURN BeginChat(CHR(i+1)) END
      END
    END;
    RETURN 0
  END;
  IF alt THEN
    n := (ev.code-48) MOD 256;
    IF (n < 0) OR (n > 9) THEN RETURN 0 END;
    message := h.macros^[n]; i := 0;
    HU_queueChatChar(Enter);
    WHILE message^[i] # 0C DO HU_queueChatChar(message^[i]); INC(i) END;
    HU_queueChatChar(Enter); Finish(message); RETURN 1
  END;
  ch := CHR(ev.key);
  used := HUlib_keyInIText(chat,ch);
  IF used # 0 THEN HU_queueChatChar(ch) END;
  IF (ch = Enter) AND (chat.row.count > 0) THEN Finish(ADR(chat.row.text))
  ELSIF (ch = Escape) OR (ch = Enter) THEN h.chat^ := 0 END;
  RETURN used
END HU_Responder;

BEGIN
  GetHud(h);
  unknown := "Unknown level";
  unsent := "[Message unsent]"
END Hud.
